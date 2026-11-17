#!/usr/bin/env python3
"""Play check through Studio's MCP, stage 3 commit M (the owner's audit:
before stage 6): the cost of one profile flush (PlayerData) on the Studio
profile at sea 7 with the whole book found (tools/play/flush_cost.lua on
the client; rows given by the Studio-only Dev_GrantItem).
  1. every shown row of seas 1-7 found;
  2. Dev_MeasureFlush with garbage ("x", 0, 1.5, 1e9, NaN): no measure;
  3. Dev_MeasureFlush(COUNT): a full sync, a delta of a small change, a
     delta of the book -- median, p90 and max in ms; the book's delta at
     1 ms or less by median and p90 (8 players x 1 ms is about half of the
     server's 16.7 ms frame; DECISIONS).
The whole book stays in the profile: Dev_ResetProfile, then
run_autosend_check.py takes it back to sea 7. Only DECISIONS' allowed tools.

usage: python3 tools/play/run_flush_cost.py [--count N]
"""
import os
import re
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session, Checks, arg, script  # noqa: E402

LIMIT_MS = 1.0


def main():
    count = int(arg("--count", "500"))
    with Session(on_exit="leave") as s:
        s.wait_studio()
        s.ensure_play(settle=6)
        step = s.scenario(script("flush_cost.lua"), count=0)
        checks = Checks()
        step("start")
        time.sleep(3)
        sea = step("sea").strip()
        checks.check("the Studio profile is at sea 7", sea == "7", f"sea {sea} (run_autosend_check.py first)")

        # 1. The whole book.
        found, total = 0, 0
        for _ in range(40):
            found, total, listed = step("missing", count=80).strip().split("|")
            found, total = int(found), int(total)
            ids = [x for x in listed.split(",") if x]
            if not ids:
                break
            s.fire(" ".join(
                f'r.DevRemotes.Dev_GrantItem:FireServer("{x.split(".")[0]}", "{x.split(".")[1]}") task.wait(0.03)'
                for x in ids))
            time.sleep(3)
        checks.check("every shown row of seas 1-7 found", found == total, f"{found} of {total}")

        # 2. Garbage: no measure.
        # The console keeps the session's lines: count the measure's lines.
        before = str(s.call("get_console_output")).count("[Dev] flush x")
        for bad in ('"x"', "0", "1.5", "1e9", "0/0"):
            s.fire(f"r.DevRemotes.Dev_MeasureFlush:FireServer({bad})")
        time.sleep(3)
        after = str(s.call("get_console_output")).count("[Dev] flush x")
        checks.check('garbage ("x", 0, 1.5, 1e9, NaN): no measure', after == before,
                     f"{after - before} new [Dev] flush line(s)")

        # 3. The measure.
        s.fire(f"r.DevRemotes.Dev_MeasureFlush:FireServer({count})")
        line = None
        for _ in range(30):
            time.sleep(2)
            console = str(s.call("get_console_output"))
            matches = re.findall(r"\[Dev\] flush x\d+: [^\n\"\\]*", console)
            if len(matches) > after:
                line = matches[-1]
                break
        checks.check("the measure ran", line is not None, line or "no [Dev] flush line in 60 s")
        if line is not None:
            def case(name):
                found = re.search(name + r" median ([\d.]+) p90 ([\d.]+) max ([\d.]+) ms", line)
                return tuple(float(v) for v in found.groups()) if found else (float("nan"),) * 3
            book = case("catalog")
            checks.check(f"the book's delta: median and p90 at {LIMIT_MS} ms or less",
                         book[0] <= LIMIT_MS and book[1] <= LIMIT_MS,
                         f"median {book[0]:.3f}, p90 {book[1]:.3f}, max {book[2]:.3f} ms")
            for name in ("full", "delta"):
                values = case(name)
                checks.info(f"{name}: median / p90 / max, ms", f"{values[0]:.3f} / {values[1]:.3f} / {values[2]:.3f}")
        checks.report()


if __name__ == "__main__":
    main()
