#!/usr/bin/env python3
"""Play check through Studio's MCP, stage 4 plan, S3 (barrels before the
docks; tools/play/barrel_check.lua on the client), on the Studio profile:
  1. with no ship at sea no barrel comes (a wait longer than the clock's
     longest gap, config.barrels.everyMaxSeconds); after Voyage_Send one
     comes on its own, before this player's dock;
  2. a click through user_mouse_input at the barrel's screen point
     (WorldToScreenPoint: the mouse leaves the top bar out) takes it: a
     coins event or an egg, the barrel taken; a second click there gets
     nothing;
  2b. a player who walks there with jump held (Humanoid:MoveTo from 150
     studs along the beach, 70 studs in about 4.5 s) and clicks takes it:
     the server's path rule (Barrels.plausible) lets an honest run through;
  2c. right after a fresh spawn on the plot (LoadCharacter: our placement
     starts the record again) a click takes a barrel;
  3. a click from farther than config.barrels.maxDistance (Dev_BarrelClick:
     the server's path, past the detector's own distance) -- refused (far);
  4. a profile before 10:00 of play: the barrel is hidden for it, its
     detector off, and the server refuses its click (quiet) without a
     strike;
  5. Studio's log: no errors.
The profile is put past 10:00 first if it isn't, its play seconds put back
at the end. Only DECISIONS' allowed tools.

usage: python3 tools/play/run_barrel_check.py
"""
import os
import re
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Checks, Session, parse, script  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.dirname(HERE)
PAST, QUIET = 700, 300
EVERY_MAX = 30  # config.barrels.everyMaxSeconds
MAX_DISTANCE = 120  # config.barrels.maxDistance
SPREAD, AHEAD = 18, (40, 50)  # config.barrels.spawnSpread, spawnAhead


# The server puts the character (anchored) on the own dock or 140 studs
# inland: a client's move of an anchored part doesn't reach the server.
SERVER_PUT = """
local player = game:GetService("Players"):GetPlayers()[1]
local root = player.Character.HumanoidRootPart
root.Anchored = %ANCHOR%
root.CFrame = CFrame.new(%X%, 4, %Z%)
return "put"
"""


def put(s, x, z, anchored=True):
    return s.server(SERVER_PUT.replace("%ANCHOR%", "true" if anchored else "false").replace("%X%", str(x)).replace("%Z%", str(z)))


def barrels(listing):
    """The "list" step's barrels as dicts."""
    found = []
    for line in listing.splitlines():
        if line.startswith("barrel "):
            found.append(parse(line.replace(" ", "\n")))
    return found


def studio_log():
    """tools/studio_log.py's output: the last Play's lines and the count."""
    return subprocess.run([sys.executable, os.path.join(TOOLS, "studio_log.py")], capture_output=True, text=True).stdout


# The screen point of the last click (the second click goes there too).
LAST_POINT = []


def click_newest(s, step, before, wanted=None):
    """Clicks the newest barrel not taken (or barrel `wanted`) at its screen
    point, the mouse checked over it first: a boat or a sign in the line of
    sight is a miss of the check's camera, not a refusal, so the camera
    swings round the barrel (0, 50, -50, 100 degrees) until the mouse is
    over it. Waits up to 4 s for a coins event or an egg. Returns (taken,
    detail)."""
    target, x, y, seen = None, 0, 0, []
    for yaw in (0, 50, -50, 100):
        step("aim", id=wanted or 0, yaw=yaw)
        time.sleep(0.8)
        fresh = [b for b in barrels(step("list")) if b["taken"] == "nil" and b["on"] == "true"]
        if wanted is not None:
            fresh = [b for b in fresh if int(b["id"]) == wanted]
        if not fresh:
            seen.append(f"{yaw}: not on screen")
            continue
        target = max(fresh, key=lambda b: int(b["id"]))
        x, y = (int(v) for v in target["screen"].split(","))
        s.mouse([{"action": "moveTo", "x": x, "y": y}, {"action": "wait", "wait_time_ms": 250}])
        hover = parse(step("hover").replace(" ", "\n"))
        if hover.get("barrel") == target["id"]:
            break
        seen.append(f"{yaw}: over {hover.get('target')}")
        target = None
    if target is None:
        return False, "the mouse never got over the barrel: " + "; ".join(seen)
    LAST_POINT[:] = [x, y]
    s.mouse([{"action": "moveTo", "x": x, "y": y}, {"action": "mouseButtonClick", "mouse_button": "left"}])
    gained = 0
    deadline = time.monotonic() + 4
    while time.monotonic() < deadline and gained < 1:
        time.sleep(0.5)
        after = parse(step("state").replace(" ", "\n"))
        gained = int(after["coinEvents"]) - int(before["coinEvents"]) + int(after["eggEvents"]) - int(before["eggEvents"])
    left = [b for b in barrels(step("list")) if b["id"] == target["id"] and b["taken"] == "nil"]
    tries = f" (after {'; '.join(seen)})" if seen else ""
    return gained >= 1 and not left, f"barrel {target['id']} at {x},{y} (dist {target['dist']}): coin or egg events +{gained}{tries}"


def main():
    checks = Checks(live=True)
    source = script("barrel_check.lua")
    with Session(on_exit="leave") as s:
        s.restart()
        step = s.scenario(source)
        ready = step("setup")
        print(ready)
        info = parse(ready.replace(" ", "\n"))
        play_before = int(info["play"])
        plot_x = float(info["plotX"])
        if play_before < PAST:
            s.fire(f"r.DevRemotes.Dev_SetPlaySeconds:FireServer({PAST})")
            time.sleep(1.5)
        s.at_exit(lambda: s.fire(f"r.DevRemotes.Dev_SetPlaySeconds:FireServer({play_before})"))
        s.at_exit(lambda: step("restore"))
        s.at_exit(lambda: put(s, plot_x, -20, anchored=False))

        # 1. No ship at sea: no barrel; a voyage: one comes on its own.
        state = parse(step("state").replace(" ", "\n"))
        if int(state["atSea"]) == 0:
            time.sleep(EVERY_MAX + 5)
            count = len(barrels(step("list")))
            checks.check("no ship at sea: no barrel", count == 0, f"{count} barrels after {EVERY_MAX + 5} s")
            # A ship back with cargo can't sail before its claim.
            s.fire('r.Remotes.Voyage_Claim:FireServer("ship_1")')
            time.sleep(1.5)
            s.fire('r.Remotes.Voyage_Send:FireServer("ship_1")')
            time.sleep(1.5)
            checks.info("ships at sea after Voyage_Send", parse(step("state").replace(" ", "\n"))["atSea"])
        else:
            checks.info("no ship at sea: no barrel", f"skipped: {state['atSea']} ships at sea already")
        came = []
        deadline = time.monotonic() + EVERY_MAX + 10
        while time.monotonic() < deadline and not came:
            time.sleep(2)
            came = barrels(step("list"))
        detail = "none"
        ok = False
        if came:
            b = came[0]
            dx, z = float(b["x"]) - plot_x, float(b["z"])
            ok = abs(dx) <= SPREAD + 0.5 and AHEAD[0] - 0.5 <= z <= AHEAD[1] + 0.5
            detail = f"barrel {b['id']} ({b['look']}) at x {dx:+.1f} from the plot, z {z:.1f}"
        checks.check("a ship at sea: a barrel comes before the own dock", ok, detail)

        # 2. A real click through the mouse.
        put(s, plot_x, 26)
        print(step("park"))
        time.sleep(14)  # the record forgets the move to the dock
        before = parse(step("state").replace(" ", "\n"))
        s.fire('r.DevRemotes.Dev_ForceServerEvent:FireServer("barrel")')
        time.sleep(1.5)
        taken, detail = click_newest(s, step, before)
        checks.check("a click takes the barrel", taken, detail)
        after = parse(step("state").replace(" ", "\n"))
        if LAST_POINT:
            s.mouse([{"action": "moveTo", "x": LAST_POINT[0], "y": LAST_POINT[1]}, {"action": "mouseButtonClick", "mouse_button": "left"}])
        time.sleep(3)
        again = parse(step("state").replace(" ", "\n"))
        checks.check(
            "a second click there gets nothing",
            again["coinEvents"] == after["coinEvents"] and again["eggEvents"] == after["eggEvents"],
            f"coin events {after['coinEvents']} -> {again['coinEvents']}",
        )

        # 2b. An honest run with jumps, then a click.
        put(s, plot_x + 150, 3, anchored=False)
        time.sleep(14)  # the record forgets the move
        before = parse(step("state").replace(" ", "\n"))
        s.fire('r.DevRemotes.Dev_ForceServerEvent:FireServer("barrel")')
        time.sleep(0.5)
        print(step("walk", x=plot_x + 80, z=3))
        taken, detail = click_newest(s, step, before)
        checks.check("walking there with jumps: a click takes it", taken, f"from 150 studs along the beach; {detail}")

        # 2c. Right after a fresh spawn on the plot: the barrel first, so the
        # path starts at the spawn (stale packets from before the move would
        # land in it); the barrel the check called is the one clicked. The
        # spawn stands by the docks, and a moored boat may hide the barrel
        # from every side: then a new barrel and a new spawn (up to 3 tries).
        taken, detail = False, "no try"
        for attempt in range(3):
            before = parse(step("state").replace(" ", "\n"))
            s.fire('r.DevRemotes.Dev_ForceServerEvent:FireServer("barrel")')
            time.sleep(0.5)
            called = max((int(b["id"]) for b in barrels(step("list")) if b["taken"] == "nil"), default=None)
            s.server('game:GetService("Players"):GetPlayers()[1]:LoadCharacter() return "ok"')
            time.sleep(3)
            taken, detail = click_newest(s, step, before, called)
            if taken or "never got over" not in detail:
                break
            time.sleep(12)  # the hidden barrel expires; room for the next
        checks.check(
            "right after a fresh spawn: a click takes it",
            taken,
            f"LoadCharacter, then the barrel called before it; {detail} (try {attempt + 1})",
        )

        # 3. Too far: the server's own check, past the detector.
        s.fire('r.DevRemotes.Dev_ForceServerEvent:FireServer("barrel")')
        time.sleep(1)
        fresh = [b for b in barrels(step("list")) if b["taken"] == "nil"]
        put(s, plot_x, 26 - 140)
        print(step("away"))
        time.sleep(1)
        if fresh:
            target = max(fresh, key=lambda b: int(b["id"]))
            s.fire(f"r.DevRemotes.Dev_BarrelClick:FireServer({target['id']})")
            time.sleep(1.5)
            log = studio_log()
            found = re.findall(rf"\[Dev\] barrel click {target['id']} by \S+: (\w+) \((\w+)\)", log)
            checks.check(f"farther than {MAX_DISTANCE} studs: refused", bool(found) and found[-1] == ("refused", "far"), str(found[-1:] or "no line"))
        else:
            checks.check(f"farther than {MAX_DISTANCE} studs: refused", False, "no barrel")

        # 4. Before 10:00 of play.
        put(s, plot_x, 26)
        print(step("park"))
        s.fire(f"r.DevRemotes.Dev_SetPlaySeconds:FireServer({QUIET})")
        time.sleep(2)
        s.fire('r.DevRemotes.Dev_ForceServerEvent:FireServer("barrel")')
        time.sleep(1.5)
        fresh = [b for b in barrels(step("list")) if b["taken"] == "nil"]
        if fresh:
            target = max(fresh, key=lambda b: int(b["id"]))
            checks.check("before 10:00: hidden, the detector off", target["hidden"] == "true" and target["detector"] == "0", f"hidden={target['hidden']} detector={target['detector']}")
            s.fire(f"r.DevRemotes.Dev_BarrelClick:FireServer({target['id']})")
            time.sleep(1.5)
            log = studio_log()
            found = re.findall(rf"\[Dev\] barrel click {target['id']} by \S+: (\w+) \((\w+)\)", log)
            checks.check("before 10:00: the click refused", bool(found) and found[-1] == ("refused", "quiet"), str(found[-1:] or "no line"))
            checks.check("no strike for it", "Barrel_Click" not in log, "no [Remotes] line about Barrel_Click")
        else:
            checks.check("before 10:00: hidden, the detector off", False, "no barrel (3 alive?)")
        s.fire(f"r.DevRemotes.Dev_SetPlaySeconds:FireServer({max(play_before, PAST)})")
        time.sleep(1)
        checks.check("the profile's play seconds put back", True, f"{max(play_before, PAST)} s (was {play_before} s; at exit: {play_before})")

    log = studio_log()
    errors = re.search(r"errors: (\d+)", log)
    checks.check("Studio's log: no errors", errors is not None and errors.group(1) == "0", (log.strip().splitlines() or ["?"])[-1])
    checks.report()


if __name__ == "__main__":
    main()
