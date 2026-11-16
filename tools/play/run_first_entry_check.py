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
from mcp_session import Session, script, arg  # noqa: E402

POLL = 'local pp = shared.ppEntry; return (pp and pp.report) and "done" or tostring(pp and pp.claims or "-")'
REPORT = "return shared.ppEntry.report"


def main():
    minutes = float(arg("--minutes", "10"))
    with Session(on_exit="leave") as s:
        # A Play started too soon after a stop once left Studio stuck.
        s.restart(stop_settle=10, start_settle=8, claim_away=False, retry=True)
        print(s.client(script("first_entry_check.lua")))
        deadline = time.monotonic() + minutes * 60
        state = ""
        while time.monotonic() < deadline:
            time.sleep(10)
            state = s.client(POLL).strip()
            if state == "done":
                break
        print("state:", state)
        print(s.client(REPORT))


if __name__ == "__main__":
    main()
