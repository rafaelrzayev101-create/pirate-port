#!/usr/bin/env python3
"""Play check through Studio's MCP, stage 4 plan, K1: the backdrop keeps
the boats' lanes, the regatta pier's water, the town's flat land and the
routes to the town's buildings clear (tools/play/backdrop_clearance.lua on
the server). Only DECISIONS' allowed tools.

usage: python3 tools/play/run_backdrop_clearance.py
"""
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Checks, Session, script  # noqa: E402


def main():
    checks = Checks(live=True)
    with Session(on_exit="leave") as s:
        s.wait_studio(30)
        s.ensure_play(settle=10)
        out = s.server(script("backdrop_clearance.lua")).strip()
    lines = out.splitlines()
    for line in lines[:-1]:
        print(line)
    checks.check("the backdrop keeps the lanes, the pier's water, the town and its routes clear", lines[-1].startswith("PASS"), lines[-1])
    checks.report()


if __name__ == "__main__":
    main()
