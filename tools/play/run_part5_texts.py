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
from mcp_session import Session  # noqa: E402

HERE = os.path.dirname(__file__)


def main():
    session = Session()
    started = False
    try:
        session.wait_studio()
        if not session.playing():
            session.start_play()
            started = True
        time.sleep(4)
        # The egg panel builds its rows when it opens: open it for the check.
        session.call("user_mouse_input", {"datamodel_type": "Client", "actions": [
            {"action": "moveTo", "instance_path": "LocalPlayer.PlayerGui.Hud.Menu.Eggs"},
            {"action": "mouseButtonClick", "mouse_button": "left"},
        ]})
        time.sleep(1.5)
        with open(os.path.join(HERE, "part5_texts.lua"), encoding="utf-8") as f:
            print(session.client(f.read()))
    finally:
        try:
            if started:
                session.stop_play()
        finally:
            session.close()


if __name__ == "__main__":
    main()
