#!/usr/bin/env python3
"""Play check through Studio's MCP, stage 3 commit 5.4: the tavern on the
Studio profile at sea 4 or later. Restarts Play, reads the building on the
server (tools/play/tavern_clearance.lua), then on the client
(tools/play/tavern_check.lua) walks to the counter and triggers its
prompt, reads the window, presses the first unbought offer's «Купить» through
user_mouse_input and reads it again. Only DECISIONS' allowed tools
(mcp_session.ALLOWED); coins only through the Studio-only Dev remote.

usage: python3 tools/play/run_tavern_check.py
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session  # noqa: E402

HERE = os.path.dirname(__file__)
AWAY_OPEN = """
local away = game:GetService("Players").LocalPlayer.PlayerGui.Windows:FindFirstChild("AwayWindow")
return tostring(away ~= nil and away.Visible)
"""


def read(name):
    with open(os.path.join(HERE, name), encoding="utf-8") as f:
        return f.read()


def click(s, path):
    s.call("user_mouse_input", {"datamodel_type": "Client", "actions": [
        {"action": "moveTo", "instance_path": path},
        {"action": "mouseButtonClick", "mouse_button": "left"},
    ]})


def main():
    s = Session()
    step = read("tavern_check.lua")
    try:
        s.wait_studio()
        if s.playing():
            s.stop_play()
            time.sleep(5)
        s.start_play()
        time.sleep(11)
        for _ in range(5):
            if s.client(AWAY_OPEN).strip() != "true":
                break
            click(s, "LocalPlayer.PlayerGui.Windows.AwayWindow.Content.ClaimAll")
            time.sleep(2)
        print("## Building (server)\n")
        print(s.call("execute_luau", {"datamodel_type": "Server", "code": read("tavern_clearance.lua")}))
        print(s.client(step.replace("%STEP%", "start")))
        time.sleep(2)
        print("\n## Prompt\n")
        print(s.client(step.replace("%STEP%", "open")))
        time.sleep(1)
        print("\n## Window\n")
        window = s.client(step.replace("%STEP%", "window"))
        report, _, slot = window.rpartition("\nSLOT=")
        print(report)
        if slot.strip() != "0":
            click(s, f"LocalPlayer.PlayerGui.Windows.Tavern.Content.Offer_{slot.strip()}.Buy")
        time.sleep(2)
        print("\n## After «Купить»\n")
        print(s.client(step.replace("%STEP%", "after")))
    finally:
        try:
            s.stop_play()
        finally:
            s.close()


if __name__ == "__main__":
    main()
