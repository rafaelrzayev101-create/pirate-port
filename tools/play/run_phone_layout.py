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
from mcp_session import Session  # noqa: E402

HERE = os.path.dirname(__file__)
GUI = "LocalPlayer.PlayerGui"


def read(name):
    with open(os.path.join(HERE, name), encoding="utf-8") as f:
        return f.read()


def click(session, path):
    session.call("user_mouse_input", {"datamodel_type": "Client", "actions": [
        {"action": "moveTo", "instance_path": f"{GUI}.{path}"},
        {"action": "mouseButtonClick", "mouse_button": "left"},
    ]})


def main():
    captures = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "..", "reports", "captures")
    session = Session()
    started = False
    try:
        session.wait_studio()
        if not session.playing():
            session.start_play()
            started = True
        time.sleep(4)
        layout, phone = read("ui_layout.lua"), read("phone_layout.lua")
        for window in (None, "Eggs", "Shipyard", "Inventory"):
            if window is not None:
                click(session, f"Hud.Menu.{window}")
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
                click(session, f"Windows.{window}.Close")
                time.sleep(1)
    finally:
        try:
            if started:
                session.stop_play()
        finally:
            session.close()


if __name__ == "__main__":
    main()
