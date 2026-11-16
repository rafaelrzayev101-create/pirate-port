#!/usr/bin/env python3
"""Play check through Studio's MCP for the 667x375 device emulator (stage 2
plan, «Проверки в Play», пункт В): runs tools/play/ui_layout.lua and
tools/play/phone_layout.lua on the client with no window open, then with
"Яйца", "Верфь" and "Инвентарь" opened by their menu buttons (clicks, as a
player does), and saves a screen capture of each. Starts Play if Studio is
in Edit and stops it again. Only DECISIONS' allowed tools.

Usage: python3 tools/play/run_phone_layout.py [capture_dir]
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import GUI, Session, script, positional  # noqa: E402

HERE = os.path.dirname(__file__)


def main():
    captures = positional(1, os.path.join(HERE, "..", "..", "reports", "captures"))
    with Session(on_exit="stop_if_started") as session:
        session.wait_studio()
        session.ensure_play(settle=4)
        layout, phone = script("ui_layout.lua"), script("phone_layout.lua")
        for window in (None, "Eggs", "Shipyard", "Inventory"):
            if window is not None:
                session.click(f"{GUI}.Hud.Menu.{window}")
                time.sleep(1.5)
            title = window or "no window"
            print(f"## {title}\n")
            print(session.client(layout))
            print()
            print(session.client(phone))
            print()
            for path in session.capture(captures, f"phone-{title.replace(' ', '-')}"):
                print(f"capture: {path}\n")
            if window is not None:
                session.click(f"{GUI}.Windows.{window}.Close")
                time.sleep(1)


if __name__ == "__main__":
    main()
