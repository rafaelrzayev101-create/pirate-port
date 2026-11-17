#!/usr/bin/env python3
"""Play check through Studio's MCP, stage 4 plan, P1 (every Remote under
garbage; tools/play/remote_fuzz.lua on the client):
  1. 60 rounds, every client -> server Remote once a round (about one call
     a second each): the plan's garbage set and foreign ids. The profile's
     top-level keys hash the same before and after (stats.playSeconds and
     daily.playSeconds zeroed, `market` left out: they change with time;
     `tavern` too if a :00 / :30 UTC window began meanwhile);
  2. 20 strikes on Item_AutoSell within 10 s block it: an honest call is
     dropped; 31 s after the block it goes through again (settings
     .autoSell.common, put back to what it was);
  3. 500 honest Warehouse_Sell(<resource>, 1) in one frame: at most the
     bucket (10) plus its refill (one more) are sold, at least one;
  4. Studio's log of this Play (tools/studio_log.py): no errors, no
     "[Remotes] ... failed" line (a handler that threw).
A fresh Play first, so the log holds this run only. Sells at most 11
units of the warehouse's richest resource (step 3); nothing else changes.
Only DECISIONS' allowed tools; DevRemotes are not fuzzed (Dev_ResetProfile
changes the profile).

usage: python3 tools/play/run_remote_fuzz.py [--rounds 60]
"""
import datetime
import os
import re
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session, Checks, TOOLS, arg, script  # noqa: E402

CHUNK = 10
STRIKES = 20
BLOCK_SECONDS = 30
FLOOD = 500
BUCKET = 10


def snapshot(step):
    step("start")
    time.sleep(3)
    text = step("snapshot").strip()
    return dict(line.split("=", 1) for line in text.splitlines() if "=" in line)


def window(now):
    """The tavern's 30-minute UTC window of a moment."""
    return int(now.timestamp()) // 1800


def wait_autosell(step, expected, seconds=6):
    deadline = time.monotonic() + seconds
    value = step("autosell").strip()
    while value != expected and time.monotonic() < deadline:
        time.sleep(0.5)
        value = step("autosell").strip()
    return value


def main():
    rounds = int(arg("--rounds", "60"))
    with Session(on_exit="leave") as s:
        s.restart(start_settle=11)
        step = s.scenario(script("remote_fuzz.lua"), first=0, last=0, value="false", count=0, resource="")
        checks = Checks(live=True)

        names = step("names").strip().split(",")
        checks.check("the client -> server Remotes", len(names) == 20, f"{len(names)}: {', '.join(names)}")

        # 1. Garbage, about one call a second per Remote.
        started = datetime.datetime.now(datetime.timezone.utc)
        before = snapshot(step)
        fired = 0
        for first in range(0, rounds, CHUNK):
            last = min(rounds, first + CHUNK) - 1
            out = step("rounds", first=first, last=last)
            fired += int(parse_value(out, "fired"))
        time.sleep(3)
        after = snapshot(step)
        ended = datetime.datetime.now(datetime.timezone.utc)
        ignored = {"tavern"} if window(started) != window(ended) else set()
        changed = sorted(k for k in set(before) | set(after) if k not in ignored and before.get(k) != after.get(k))
        checks.check(f"{rounds} rounds of garbage: the profile is the same", not changed and bool(before),
                     f"{fired} calls; changed: {', '.join(changed) or 'none'}"
                     + (f"; ignored {', '.join(sorted(ignored))} (a tavern window began)" if ignored else ""))

        # 2. Strikes block, the block ends.
        time.sleep(11)  # the fuzz's own strikes leave the 10 s window
        original = step("autosell").strip()
        flipped = "false" if original == "true" else "true"
        step("strikes", count=STRIKES)
        step("honest", value=flipped)
        blocked_at = time.monotonic()
        time.sleep(2)
        value = step("autosell").strip()
        checks.check(f"{STRIKES} strikes in 10 s: an honest Item_AutoSell is dropped", value == original,
                     f"autoSell.common {value}, was {original}")
        time.sleep(max(0.0, BLOCK_SECONDS + 1 - (time.monotonic() - blocked_at)))
        step("honest", value=flipped)
        value = wait_autosell(step, flipped)
        checks.check(f"{BLOCK_SECONDS + 1} s later it goes through", value == flipped, f"autoSell.common {value}")
        step("honest", value=original)
        value = wait_autosell(step, original)
        checks.check("autoSell.common put back", value == original, value)

        # 3. A flood of honest calls in one frame.
        resource, units = step("richest").strip().split("=")
        units = int(units)
        if units <= BUCKET + 1:
            checks.check("a resource to flood with", False, f"the warehouse's richest is {resource}={units}")
        else:
            time.sleep(3)  # the bucket refills
            step("flood", count=FLOOD, resource=resource)
            time.sleep(4)
            step("start")
            time.sleep(3)
            left = int(step("units", resource=resource).strip())
            sold = units - left
            checks.check(f"{FLOOD} honest Warehouse_Sell in one frame: at most the bucket plus refill",
                         1 <= sold <= BUCKET + 1, f"{sold} of {resource} sold ({units} -> {left})")

        # 4. The log of this Play.
        log = subprocess.run([sys.executable, os.path.join(TOOLS, "studio_log.py")], capture_output=True, text=True).stdout
        summary = re.search(r"== warnings: (\d+), errors: (\d+)", log)
        errors = int(summary.group(2)) if summary else -1
        failed = [line for line in log.splitlines() if "[Remotes]" in line and " failed:" in line]
        invalid = sum(1 for line in log.splitlines() if "[Remotes]" in line and "invalid arguments" in line)
        refused = sum(1 for line in log.splitlines() if "[Remotes]" in line and "invalid arguments" not in line and " from " in line)
        checks.check("Studio's log: no errors", errors == 0, f"errors {errors}" if summary else "no summary line")
        checks.check('no "[Remotes] ... failed" (a handler that threw)', not failed, "; ".join(failed[:3]) or "none")
        checks.info("logged garbage", f"{invalid} invalid arguments, {refused} refused as foreign (strikes)")
        checks.report()


def parse_value(text, key):
    found = re.search(key + r"=(\d+)", text)
    return found.group(1) if found else "0"


if __name__ == "__main__":
    main()
