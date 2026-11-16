#!/usr/bin/env python3
"""Play check through Studio's MCP: the closed gate past the launch's last
sea against every class's ship at every dock's SeaExit and on its lane
(tools/play/gate_clearance.lua, on the Server). The port is built once
per Play, so this always restarts Play (a Play left running would show the
old port) and stops it again. Only DECISIONS' allowed tools
(mcp_session.ALLOWED).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session, script  # noqa: E402


def main():
    with Session() as session:
        # A Play started too soon after a stop once left Studio stuck.
        session.restart(stop_settle=10, start_settle=6, claim_away=False)
        print(session.server(script("gate_clearance.lua")))


if __name__ == "__main__":
    main()
