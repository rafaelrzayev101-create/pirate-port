#!/usr/bin/env python3
"""Play check through Studio's MCP: item card lines (tools/play/card_lines.lua).
Starts Play if Studio is in Edit, opens "Инвентарь" by its menu button,
runs the check on the client and stops Play again if it started it. Only
DECISIONS' allowed tools (mcp_session.ALLOWED).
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
        session.call("user_mouse_input", {"datamodel_type": "Client", "actions": [
            {"action": "moveTo", "instance_path": "LocalPlayer.PlayerGui.Hud.Menu.Inventory"},
            {"action": "mouseButtonClick", "mouse_button": "left"},
        ]})
        time.sleep(1.5)
        with open(os.path.join(HERE, "card_lines.lua"), encoding="utf-8") as f:
            print(session.client(f.read()))
    finally:
        try:
            if started:
                session.stop_play()
        finally:
            session.close()


if __name__ == "__main__":
    main()
