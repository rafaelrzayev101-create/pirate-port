#!/usr/bin/env python3
"""Play check through Studio's MCP, stage 4 plan, S1 (server storms;
tools/play/storm_check.lua on the client), on the Studio profile:
  1. outside a storm a departure would roll the table x1 (Dev_PrintChances);
  2. Dev_ForceServerEvent("storm"): the banner shows ("Шторм! ... xM ...
     ещё M:SS", M = config.storms.eventMult) and a departure would roll xM
     ("nothing" 1 - 0.1 M, or 1 - 0.077 M - 0.046 M over the aurora: 0.600
     and 0.508 at x4);
  3. a profile before 10:00 of play (Dev_SetPlaySeconds) gets no banner of
     a new storm, and its departure would roll nothing ("forced nothing");
  4. back past 10:00 in the same storm: the banner comes with the time
     left (less than the storm's length, config.storms.durationMinutes);
  5. Studio's log: no errors.
The profile is put past 10:00 of play first (PAST) and its play seconds
are put back at the end. Only DECISIONS' allowed tools.

usage: python3 tools/play/run_storm_check.py
"""
import os
import re
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session, Checks, TOOLS, script  # noqa: E402

QUIET = 600
PAST = 3600
CONFIG = open(os.path.join(os.path.dirname(__file__), "..", "..", "src", "shared", "data", "config.luau")).read()
STORMS = re.search(r"config\.storms = \{(.*?)\n\}", CONFIG, re.S).group(1)
MULT = int(re.search(r"eventMult = (\d+)", STORMS).group(1))
LENGTH = float(re.search(r"durationMinutes = ([\d.]+)", STORMS).group(1)) * 60
CHANCES = re.search(r"eventChances = \{(.*?)\n\t\}", CONFIG, re.S).group(1)
EVENT = {key: float(value) for key, value in re.findall(r"(\w+) = ([\d.]+)", CHANCES)}
MUTATIONS = EVENT["golden_mutation"] + EVENT["rainbow_mutation"]
OTHERS = 1 - EVENT["nothing"] - MUTATIONS
# "nothing" in a storm, alone and over the aurora (x2 to the mutations).
NOTHING = 1 - MULT * (OTHERS + MUTATIONS)
NOTHING_AURORA = 1 - MULT * OTHERS - 2 * MULT * MUTATIONS


def chances_line(s, before):
    """The newest '[Dev] chances' line after `before` lines of them."""
    for _ in range(10):
        time.sleep(1)
        lines = re.findall(r"\[Dev\] chances of [^\n]*", str(s.call("get_console_output")))
        if len(lines) > before:
            return lines[-1], len(lines)
    return None, before


def nothing_of(line):
    found = re.search(r"nothing=([\d.]+)", line or "")
    return float(found.group(1)) if found else float("nan")


def main():
    with Session(on_exit="leave") as s:
        s.restart(start_settle=11)
        step = s.scenario(script("storm_check.lua"), seconds=0)
        checks = Checks(live=True)
        original = int(float(step("play").strip()))
        step("set", seconds=max(original, PAST))
        time.sleep(1.5)
        play = int(float(step("play").strip()))
        checks.check("the profile is past 10:00 of play", play >= QUIET, f"{play} s (was {original} s)")
        count = len(re.findall(r"\[Dev\] chances of", str(s.call("get_console_output"))))

        # 1. No storm yet (the first is 15-20 min after the server's start).
        step("chances")
        line, count = chances_line(s, count)
        calm = nothing_of(line)
        checks.check("outside a storm: x1", line is not None and "storm x1 " in line and calm >= 0.877, line or "no line")

        # 2. A storm now.
        step("force")
        time.sleep(1.5)
        text, shown = step("toast").strip().rsplit("|", 1)
        checks.check("the storm's banner", shown == "true" and text.startswith("Шторм!") and f"×{MULT}" in text, text)
        step("chances")
        line, count = chances_line(s, count)
        storm = nothing_of(line)
        checks.check(f"in the storm a departure rolls x{MULT}", line is not None and f"storm x{MULT} " in line
                     and (abs(storm - NOTHING) < 1e-4 or abs(storm - NOTHING_AURORA) < 1e-4), line or "no line")

        # 3. Before 10:00 of play: a new storm, no banner.
        time.sleep(5)  # the first banner fades
        step("set", seconds=QUIET - 300)
        time.sleep(1.5)
        step("force")
        time.sleep(2)
        text, shown = step("toast").strip().rsplit("|", 1)
        checks.check("before 10:00 of play: no storm banner", not (shown == "true" and text.startswith("Шторм!")),
                     f"'{text}' shown={shown}")
        step("chances")
        line, count = chances_line(s, count)
        checks.check("before 10:00 of play a departure rolls nothing in the storm",
                     line is not None and line.endswith("forced nothing"), line or "no line")

        # 4. Back past 10:00 in the same storm: the banner with the time left.
        step("set", seconds=play)
        time.sleep(2.5)
        text, shown = step("toast").strip().rsplit("|", 1)
        left = re.search(r"ещё (\d+):(\d\d)", text)
        seconds_left = int(left.group(1)) * 60 + int(left.group(2)) if left else -1
        checks.check("reaching 10:00 in a storm: the banner with the time left",
                     shown == "true" and text.startswith("Шторм!") and 0 < seconds_left < LENGTH, text)
        step("set", seconds=original)
        time.sleep(1.5)
        play_after = int(float(step("play").strip()))
        checks.check("the profile's play seconds put back", original <= play_after <= original + 5,
                     f"{play_after} s (was {original} s)")

        # 5. The log of this Play.
        log = subprocess.run([sys.executable, os.path.join(TOOLS, "studio_log.py")], capture_output=True, text=True).stdout
        summary = re.search(r"== warnings: (\d+), errors: (\d+)", log)
        checks.check("Studio's log: no errors", summary is not None and summary.group(2) == "0",
                     summary.group(0) if summary else "no summary")
        checks.report()


if __name__ == "__main__":
    main()
