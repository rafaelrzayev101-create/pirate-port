#!/usr/bin/env python3
"""Play check through Studio's MCP: the texts of stage 3 part 5 -- the live
seas 2+ egg row line and the sea boss's bar -- at 14 px or more
(tools/play/part5_texts.lua). Starts Play if Studio is in
Edit, runs the check on the client and stops Play again if it started it.
Only DECISIONS' allowed tools (mcp_session.ALLOWED).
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
        # The egg panel builds its rows when it opens: open it for the check.
        session.click("LocalPlayer.PlayerGui.Hud.Menu.Eggs")
        time.sleep(1.5)
        print(session.client(script("part5_texts.lua")))


if __name__ == "__main__":
    main()
