#!/usr/bin/env python3
"""Play check through Studio's MCP: the seas' first-entry events after
Stop and Play (tools/play/first_entry_check.lua), on the Studio profile
left by tools/play/run_ftue.py (both events of seas 2 and 3 given). Stops
and starts Play (a rejoin: the profile is saved and loaded again), runs the
check on the client and waits for its report. Only DECISIONS' allowed tools
(mcp_session.ALLOWED).

usage: python3 tools/play/run_first_entry_check.py [--minutes 10]
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session  # noqa: E402

HERE = os.path.dirname(__file__)
POLL = 'local pp = shared.ppEntry; return (pp and pp.report) and "done" or tostring(pp and pp.claims or "-")'
REPORT = "return shared.ppEntry.report"


def arg(name, default):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default


def main():
    minutes = float(arg("--minutes", "10"))
    s = Session()
    try:
        s.wait_studio()
        if s.playing():
            s.stop_play()
            # A Play started too soon after a stop once left Studio stuck.
            time.sleep(10)
        try:
            s.start_play()
        except Exception as error:  # Studio sometimes answers late after a long Play
            print("start_play failed once:", error)
            time.sleep(10)
            if not s.playing():
                s.start_play()
        time.sleep(8)
        with open(os.path.join(HERE, "first_entry_check.lua"), encoding="utf-8") as f:
            print(s.client(f.read()))
        deadline = time.monotonic() + minutes * 60
        state = ""
        while time.monotonic() < deadline:
            time.sleep(10)
            state = s.client(POLL).strip()
            if state == "done":
                break
        print("state:", state)
        print(s.client(REPORT))
    finally:
        s.close()


if __name__ == "__main__":
    main()
