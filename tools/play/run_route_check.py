#!/usr/bin/env python3
"""Play check through Studio's MCP: on a profile past gate 3 the boats still
sail to sea 2 -- the shipyard hints and the warehouse lines
(tools/play/route_check.lua). Starts Play if Studio is in Edit, opens
"Верфь" by its menu button, runs the check on the client and stops Play
again if it started it. Only DECISIONS' allowed tools (mcp_session.ALLOWED).
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session, script  # noqa: E402


def main():
    with Session(on_exit="stop_if_started") as session:
        session.wait_studio()
        session.ensure_play(settle=4)
        session.click("LocalPlayer.PlayerGui.Hud.Menu.Shipyard")
        time.sleep(1.5)
        print(session.client(script("route_check.lua")))


if __name__ == "__main__":
    main()
