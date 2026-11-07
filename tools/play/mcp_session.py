"""One MCP session with Studio's built-in server for the Play checks in
tools/play (Studio joins once per session). Calls only tools that
docs/DECISIONS.md allows."""
import base64
import json
import os
import queue
import subprocess
import threading
import time

TOOLS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# Only tools DECISIONS allows (a subset of tools/mcp_call.py's ALLOWED).
ALLOWED = {"list_roblox_studios", "get_studio_state", "start_stop_play", "execute_luau", "user_mouse_input", "get_console_output", "screen_capture"}


class Session:
    def __init__(self):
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


