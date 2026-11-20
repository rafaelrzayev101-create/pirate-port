"""One MCP session with Studio's built-in server for the Play checks in
tools/play (Studio joins once per session). Calls only tools that
docs/DECISIONS.md allows.

Everything the runners share lives here (stage 3 plan, commit L): a
runner is only its scenario -- `with Session(on_exit=...) as s:`, then
s.restart / s.ensure_play, s.click / s.mouse, s.client / s.server / s.fire,
s.step on a .lua scenario, s.dismiss_away / s.pass_egg_cards, and Checks
for the PASS / FAIL table."""
import base64
import json
import os
import queue
import subprocess
import sys
import threading
import time

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.dirname(HERE)
# Only tools DECISIONS allows (a subset of tools/mcp_call.py's ALLOWED).
ALLOWED = {"list_roblox_studios", "get_studio_state", "start_stop_play", "execute_luau", "user_mouse_input", "get_console_output", "screen_capture"}
GUI = "LocalPlayer.PlayerGui"
AWAY_OPEN = """
local away = game:GetService("Players").LocalPlayer.PlayerGui.Windows:FindFirstChild("AwayWindow")
return tostring(away ~= nil and away.Visible)
"""
# The egg card counts as open only with its window shown: EggWindow's
# finish() hides the window and leaves the card's own Visible on.
EGG_CARD = """
local overlay = game:GetService("Players").LocalPlayer.PlayerGui:FindFirstChild("Overlay")
local window = overlay and overlay:FindFirstChild("EggWindow", true)
local card = window and window:FindFirstChild("Card", true)
return tostring(card ~= nil and card.Visible and window.Visible)
"""
ON_EXIT = ("stop", "stop_if_started", "leave")


def script(name):
    """A .lua scenario next to the runners."""
    with open(os.path.join(HERE, name), encoding="utf-8") as f:
        return f.read()


def arg(name, default=None):
    """A command-line option's value (`--minutes 9`), or the default."""
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default


def positional(index, default=None):
    """The command line's positional argument `index` (1 = the first)."""
    return sys.argv[index] if len(sys.argv) > index else default


def flag(name):
    """Whether a command-line flag (`--restart`) is given."""
    return name in sys.argv


def shots_dir():
    """Where screen captures go: --shots DIR, default ./play-shots."""
    return arg("--shots", os.path.join(os.getcwd(), "play-shots"))


def parse(text):
    """`key=value` pairs, one a line, from a scenario's report (as written)."""
    return dict(line.split("=", 1) for line in text.splitlines() if "=" in line)


class Checks:
    """The PASS / FAIL table a runner prints; report() exits 1 on a FAIL."""

    def __init__(self, header=("Check", "Detail", "OK"), live=False):
        """live: print each check at once too (long runs keep what they
        found if a later step fails)."""
        self.header = header
        self.live = live
        self.rows = []
        self.failures = 0

    def check(self, label, ok, detail):
        if not ok:
            self.failures += 1
        self.rows.append(f"| {label} | {detail} | {'PASS' if ok else 'FAIL'} |")
        if self.live:
            print(("PASS " if ok else "FAIL ") + label + (f" ({detail})" if detail else ""), flush=True)
        return ok

    def info(self, label, detail):
        self.rows.append(f"| {label} | {detail} | info |")

    def report(self, exit_on_fail=True):
        print("| " + " | ".join(self.header) + " |")
        print("| " + " | ".join("---" for _ in self.header) + " |")
        print("\n".join(self.rows))
        print()
        print("PASS" if self.failures == 0 else f"FAIL ({self.failures})")
        if exit_on_fail and self.failures:
            sys.exit(1)


class Session:
    def __init__(self, on_exit="stop"):
        """on_exit: "stop" (stop Play at the end), "stop_if_started" (only a
        Play this session started), "leave" (the next runner goes on)."""
        assert on_exit in ON_EXIT, f"on_exit: one of {ON_EXIT}"
        self.on_exit = on_exit
        self.started = False
        self.cleanups = []
        self.proc = subprocess.Popen([os.path.join(TOOLS, "studio_mcp.sh"), "--stdio"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
        self.out = queue.Queue()
        threading.Thread(target=self._pump, daemon=True).start()
        self.next_id = 0
        self._request("initialize", {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "pp-play", "version": "0.1"}})
        self._send({"jsonrpc": "2.0", "method": "notifications/initialized"})

    def _pump(self):
        for line in self.proc.stdout:
            self.out.put(line)

    def _send(self, msg):
        self.proc.stdin.write(json.dumps(msg) + "\n")
        self.proc.stdin.flush()

    def _request(self, method, params, timeout=120):
        self.next_id += 1
        self._send({"jsonrpc": "2.0", "id": self.next_id, "method": method, "params": params})
        deadline = time.monotonic() + timeout
        while True:
            line = self.out.get(timeout=max(0.1, deadline - time.monotonic()))
            try:
                msg = json.loads(line)
            except json.JSONDecodeError:
                continue
            if msg.get("id") == self.next_id and "method" not in msg:
                return msg

    def call(self, name, args=None, raw=False):
        assert name in ALLOWED, f"{name} is not allowed (docs/DECISIONS.md)"
        res = self._request("tools/call", {"name": name, "arguments": args or {}})
        result = res.get("result") or {}
        text = "".join(c.get("text", "") for c in result.get("content", []) if c.get("type") == "text")
        if result.get("isError") or res.get("error"):
            raise RuntimeError(f"{name}: {text or res.get('error')}")
        return result if raw else text

    def capture(self, directory, label):
        """Saves a screen capture (the interface; Studio draws no 3D world in it)."""
        result = self.call("screen_capture", {"capture_id": label}, raw=True)
        os.makedirs(directory, exist_ok=True)
        paths = []
        for n, c in enumerate(c for c in result.get("content", []) if c.get("type") == "image"):
            path = os.path.join(directory, f"{time.strftime('%H%M%S')}-{label}-{n}.jpg")
            with open(path, "wb") as f:
                f.write(base64.b64decode(c.get("data", "")))
            paths.append(path)
        return paths

    def state(self):
        return self.call("get_studio_state")

    def playing(self):
        return "Current Studio Mode: Play" in self.state()

    def _wait_mode(self, play, seconds):
        deadline = time.monotonic() + seconds
        while time.monotonic() < deadline:
            if self.playing() == play:
                return
            time.sleep(1)
        raise RuntimeError(f"Studio did not reach {'Play' if play else 'Edit'} in {seconds} s")

    def stop_play(self):
        """Stops Play and waits until Studio is back in Edit (a Play started
        while the stop is still running is ignored)."""
        if self.playing():
            self.call("start_stop_play", {"is_start": False})
        self._wait_mode(False, 60)
        time.sleep(3)

    def start_play(self):
        """Starts Play and waits until the client is there."""
        self.call("start_stop_play", {"is_start": True})
        self._wait_mode(True, 60)
        for _ in range(60):
            try:
                if self.client("return game:GetService('Players').LocalPlayer ~= nil") == "true":
                    return
            except RuntimeError:
                pass
            time.sleep(0.5)
        raise RuntimeError("the client did not come up")

    def wait_studio(self, seconds=30):
        deadline = time.monotonic() + seconds
        while time.monotonic() < deadline:
            if json.loads(self.call("list_roblox_studios")).get("studios"):
                return
            time.sleep(1)
        raise SystemExit("no Studio joined")

    def client(self, code):
        return self.call("execute_luau", {"datamodel_type": "Client", "code": code})

    def close(self):
        try:
            self.proc.stdin.close()
        except OSError:
            pass
        self.proc.terminate()

    def __enter__(self):
        return self

    def __exit__(self, *_exc):
        try:
            for cleanup in reversed(self.cleanups):
                try:
                    cleanup()
                except Exception as error:  # the next cleanup and on_exit still run
                    print("cleanup failed:", error)
            if self.on_exit == "stop" or (self.on_exit == "stop_if_started" and self.started):
                self.stop_play()
        finally:
            self.close()
        return False

    def at_exit(self, cleanup):
        """A scenario's own cleanup (a reset profile), before on_exit."""
        self.cleanups.append(cleanup)

    # Play.

    def start_play_retry(self, pause=10):
        """start_play, once more if Studio answers late after a long Play."""
        try:
            self.start_play()
        except Exception as error:  # Studio sometimes answers late after a long Play
            print("start_play failed once:", error)
            time.sleep(pause)
            if not self.playing():
                self.start_play()

    def ensure_play(self, settle=0):
        """Play if Studio is in Edit; remembers it for on_exit="stop_if_started"."""
        if not self.playing():
            self.start_play()
            self.started = True
        time.sleep(settle)

    def restart(self, stop_settle=5, start_settle=11, claim_away=True, retry=False, wait=True):
        """A fresh Play: wait for Studio, stop a Play that runs, start one,
        let it settle and (claim_away) close «Пока тебя не было»."""
        if wait:
            self.wait_studio()
        if self.playing():
            self.stop_play()
            time.sleep(stop_settle)
        if retry:
            self.start_play_retry()
        else:
            self.start_play()
        self.started = True
        time.sleep(start_settle)
        if claim_away:
            self.dismiss_away()

    # Windows.

    def away_open(self):
        return self.client(AWAY_OPEN).strip() == "true"

    def dismiss_away(self, tries=5, pause=2):
        """Presses «Забрать всё» while «Пока тебя не было» is open."""
        for _ in range(tries):
            if not self.away_open():
                break
            self.click(f"{GUI}.Windows.AwayWindow.Content.ClaimAll")
            time.sleep(pause)

    def egg_card_open(self):
        return self.client(EGG_CARD).strip() == "true"

    def press_egg_ok(self):
        self.click(f"{GUI}.Overlay.EggWindow.Content.Card.Ok")

    def pass_egg_card(self):
        """Presses «Отлично» if an egg card is open now (once)."""
        if self.egg_card_open():
            self.press_egg_ok()

    def pass_egg_cards(self, seconds, settle=1.5, pause=0.5):
        """Presses «Отлично» on every egg card for `seconds`."""
        end = time.monotonic() + seconds
        while time.monotonic() < end:
            if self.egg_card_open():
                time.sleep(settle)
                self.press_egg_ok()
            time.sleep(pause)

    # Input and code.

    def mouse(self, actions):
        """user_mouse_input on the client (any actions)."""
        return self.call("user_mouse_input", {"datamodel_type": "Client", "actions": actions})

    def click(self, path):
        """Moves to an instance and presses the left button."""
        return self.mouse([
            {"action": "moveTo", "instance_path": path},
            {"action": "mouseButtonClick", "mouse_button": "left"},
        ])

    def server(self, code):
        return self.call("execute_luau", {"datamodel_type": "Server", "code": code})

    def fire(self, code):
        """Client code with ReplicatedStorage as `r` (remotes, Dev remotes)."""
        return self.client(f'local r = game:GetService("ReplicatedStorage") {code} return "ok"')

    def client_retry(self, code, tries, pause):
        """Client code, again on RuntimeError (a client still coming up)."""
        for attempt in range(tries):
            try:
                return self.client(code)
            except RuntimeError:
                if attempt == tries - 1:
                    raise
                time.sleep(pause)

    def step(self, source, name, **subs):
        """A scenario's step: %STEP% and every %KEY% of `subs` filled in."""
        code = source.replace("%STEP%", name)
        for key, value in subs.items():
            code = code.replace(f"%{key.upper()}%", str(value))
        return self.client(code)

    def scenario(self, source, **defaults):
        """A .lua scenario's steps as one call: scene(name, **subs) runs
        the step with %KEY% from `subs`, else from `defaults`."""
        def run(name, **subs):
            return self.step(source, name, **{**defaults, **subs})
        return run

    # The world without the interface, from a fixed camera (stage 4 plan,
    # part 12, B1: tools/build, the builder's loop).

    def world_view(self):
        """Hides the interface and the character until restore_view (also at
        exit): ScreenGuis and BillboardGuis off, the character drawn fully
        transparent every frame. The world's own SurfaceGuis stay."""
        print(self.client(WORLD_VIEW_HIDE))
        self.at_exit(self.restore_view)

    def restore_view(self):
        return self.client(WORLD_VIEW_SHOW)

    def capture_at(self, directory, label, position, look_at, method="capture"):
        """A capture from `position` looking at `look_at` (lists of three
        numbers). method "capture": screen_capture's own camera_position and
        look_at_position; "follow": the camera module's CFrame and zoom with
        the character parked at `look_at`. Returns (path, camera) where
        camera is (position, look_at) as drawn; raises WhiteFrame on a white
        capture (Studio draws no 3D while its window is minimised)."""
        os.makedirs(directory, exist_ok=True)
        if method == "capture":
            result = self.call("screen_capture", {"capture_id": label, "camera_position": list(position), "look_at_position": list(look_at)}, raw=True)
            camera = (list(position), list(look_at))
        else:
            assert method == "follow", "method: capture or follow"
            code = FOLLOW_CAMERA
            for key, value in {"%POS%": position, "%AT%": look_at}.items():
                code = code.replace(key, ", ".join(str(v) for v in value))
            self.client(code)
            time.sleep(2)
            drawn = json.loads(self.client(CAMERA_NOW))
            result = self.call("screen_capture", {"capture_id": label}, raw=True)
            camera = (drawn["pos"], drawn["at"])
        images = [c for c in result.get("content", []) if c.get("type") == "image"]
        assert images, "screen_capture returned no image"
        path = os.path.join(directory, f"{label}.jpg")
        with open(path, "wb") as f:
            f.write(base64.b64decode(images[0].get("data", "")))
        if white_frame(path):
            raise WhiteFrame(path)
        return path, camera


class WhiteFrame(RuntimeError):
    """A white capture: Studio's window is minimised and draws no 3D."""

    def __init__(self, path):
        super().__init__(f"{path}: a white frame -- Studio's window is minimised (it draws no 3D then); open it and run again")


def white_frame(path):
    """Whether a capture is a blank white viewport: the middle of the frame
    (Roblox's own buttons and player list sit in the corners and stay
    drawn) is over 245 with almost no spread."""
    from PIL import Image, ImageStat
    image = Image.open(path).convert("L")
    width, height = image.size
    stat = ImageStat.Stat(image.crop((width // 5, height // 4, width * 4 // 5, height * 9 // 10)))
    return stat.mean[0] > 245 and stat.stddev[0] < 6


WORLD_VIEW_HIDE = """
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
if _G.__worldView then return "hidden already" end
local off = {}
for _, gui in player.PlayerGui:GetDescendants() do
	if (gui:IsA("ScreenGui") or gui:IsA("BillboardGui")) and gui.Enabled then gui.Enabled = false; table.insert(off, gui) end
end
for _, gui in workspace:GetDescendants() do
	if gui:IsA("BillboardGui") and gui.Enabled then gui.Enabled = false; table.insert(off, gui) end
end
local function hideCharacter()
	local character = player.Character
	if character == nil then return end
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then d.LocalTransparencyModifier = 1 end
	end
end
local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
_G.__worldView = {
	off = off,
	conn = RunService.RenderStepped:Connect(hideCharacter),
	zoom = { player.CameraMinZoomDistance, player.CameraMaxZoomDistance },
	root = root and { cf = root.CFrame, anchored = root.Anchored },
}
return "hidden " .. #off
"""

WORLD_VIEW_SHOW = """
local player = game:GetService("Players").LocalPlayer
local view = _G.__worldView
if view == nil then return "nothing hidden" end
view.conn:Disconnect()
for _, gui in view.off do if gui.Parent then gui.Enabled = true end end
player.CameraMinZoomDistance, player.CameraMaxZoomDistance = view.zoom[1], view.zoom[2]
local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
if root and view.root then root.CFrame = view.root.cf; root.Anchored = view.root.anchored end
if player.Character then
	for _, d in player.Character:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then d.LocalTransparencyModifier = 0 end
	end
end
_G.__worldView = nil
return "restored"
"""

# The camera module keeps the look vector the camera has: park the
# character (its head is the camera's subject) at the point to look at, pin
# the zoom to the distance and turn the camera once.
FOLLOW_CAMERA = """
local player = game:GetService("Players").LocalPlayer
local camera = workspace.CurrentCamera
local root = player.Character:FindFirstChild("HumanoidRootPart")
local position, at = Vector3.new(%POS%), Vector3.new(%AT%)
local head = player.Character:FindFirstChild("Head")
local lift = if head then head.Position.Y - root.Position.Y else 1.5
root.Anchored = true
root.CFrame = CFrame.new(at - Vector3.new(0, lift, 0))
local distance = (position - at).Magnitude
player.CameraMaxZoomDistance = distance
player.CameraMinZoomDistance = distance
camera.CameraType = Enum.CameraType.Custom
camera.CFrame = CFrame.lookAt(position, at)
return "ok"
"""

CAMERA_NOW = """
local camera = workspace.CurrentCamera
local p, at = camera.CFrame.Position, camera.CFrame.Position + camera.CFrame.LookVector * 10
return string.format('{"pos": [%.3f, %.3f, %.3f], "at": [%.3f, %.3f, %.3f]}', p.X, p.Y, p.Z, at.X, at.Y, at.Z)
"""
