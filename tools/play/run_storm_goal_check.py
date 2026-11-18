#!/usr/bin/env python3
"""Play check through Studio's MCP, stage 4 plan, S2 (the storm's shared
goal; tools/play/storm_goal_check.lua on the client), on the Studio
profile (it sells the warehouse's richest resource, a few units a time):
  1. a storm (Dev_ForceServerEvent): the boost bar shows the storm and
     "цель 0%"; ReplicatedStorage.Storm is Active; the widest storm line
     fits one line at 14 px or more;
  2. a sale fills the bar (GoalProgress > 0) and makes the player a
     participant;
  3. a share from "another player" (Dev_StormGoalFill) reaches the goal:
     one storm egg ("[StormService] storm egg" in Output), the bar says
     the goal is reached;
  4. more sales and fills: no second egg;
  5. a new storm at once (sooner than 15 min after the last egg's storm),
     a sale and a fill reaching its goal: no egg (the guard for changing
     servers mid-storm);
  6. Studio's log: no errors.
The profile is put past 10:00 of play first and its last storm egg
forgotten (Dev_ResetStormEgg); its play seconds are put back; it keeps the silver egg's find and sells a few units. Only
DECISIONS' allowed tools.

usage: python3 tools/play/run_storm_goal_check.py
"""
import os
import re
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session, Checks, TOOLS, script  # noqa: E402

CONFIG = open(os.path.join(os.path.dirname(__file__), "..", "..", "src", "shared", "data", "config.luau")).read()
MULT = int(re.search(r"eventMult = (\d+)", re.search(r"config\.storms = \{(.*?)\n\}", CONFIG, re.S).group(1)).group(1))

PAST = 3600
EGG = "[StormService] storm egg for"


def eggs(s):
    return str(s.call("get_console_output")).count(EGG)


def main():
    with Session(on_exit="leave") as s:
        s.restart(start_settle=11)
        fuzz = s.scenario(script("remote_fuzz.lua"), first=0, last=0, value="false", count=0, resource="")
        fuzz("start")
        time.sleep(3)
        resource, units = fuzz("richest").strip().split("=")
        sale = max(1, int(units) // 4)
        step = s.scenario(script("storm_goal_check.lua"), coins=0, resource=resource, units=sale, seconds=0)
        play_step = s.scenario(script("storm_check.lua"), seconds=0)
        checks = Checks(live=True)
        checks.info("sells", f"{sale} {resource} a time of {units}")
        original = int(float(play_step("play").strip()))
        step("set", seconds=max(original, PAST))
        step("forget")  # a check run within 15 min of the last one
        time.sleep(1.5)
        before_eggs = eggs(s)

        # 1. A storm.
        step("force")
        time.sleep(2)
        active, left, progress = step("goal").strip().split("|")
        bar = step("boosts").strip()
        checks.check("a storm: Storm.Active, the boost bar shows it and the goal at 0%",
                     active == "true" and f"Шторм ×{MULT}" in bar and "цель 0%" in bar, f"{active} {left}s; '{bar}'")
        size, fits = step("measure").strip().split("|")
        checks.check("the widest storm line fits one line of the boost bar at 14 px or more",
                     fits == "true" and int(size) >= 14, f"{size} px")

        # 2. A sale fills the bar.
        step("sell")
        time.sleep(2)
        progress = float(step("goal").strip().split("|")[2])
        checks.check("a sale fills the goal", 0 < progress < 1, f"GoalProgress {progress:.4f}")

        # 3. Another player's share reaches it: one egg.
        step("fill", coins=1e13)
        time.sleep(3)
        s.pass_egg_cards(4)
        got = eggs(s) - before_eggs
        bar = step("boosts").strip()
        progress = float(step("goal").strip().split("|")[2])
        checks.check("the goal reached: one storm egg, the bar says so",
                     got == 1 and progress == 1 and "цель 100%" in bar, f"{got} egg(s); '{bar}'")

        # 4. No second egg in this storm.
        step("sell")
        step("fill", coins=1e13)
        time.sleep(3)
        checks.check("more sales and fills: no second egg", eggs(s) - before_eggs == 1, f"{eggs(s) - before_eggs} egg(s)")

        # 5. A new storm sooner than the interval: no egg.
        step("force")
        time.sleep(2)
        step("sell")
        time.sleep(1.5)
        step("fill", coins=1e13)
        time.sleep(3)
        bar = step("boosts").strip()
        checks.check("a storm sooner than 15 min after the egg's: reached, but no egg",
                     eggs(s) - before_eggs == 1 and "цель 100%" in bar, f"{eggs(s) - before_eggs} egg(s); '{bar}'")

        step("set", seconds=original)
        time.sleep(1.5)

        # 6. The log of this Play.
        log = subprocess.run([sys.executable, os.path.join(TOOLS, "studio_log.py")], capture_output=True, text=True).stdout
        summary = re.search(r"== warnings: (\d+), errors: (\d+)", log)
        checks.check("Studio's log: no errors", summary is not None and summary.group(2) == "0",
                     summary.group(0) if summary else "no summary")
        checks.report()


if __name__ == "__main__":
    main()
