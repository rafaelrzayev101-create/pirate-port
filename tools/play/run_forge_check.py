#!/usr/bin/env python3
"""Play check through Studio's MCP, stage 3 commit 5.5: the forge on the
Studio profile at sea 5 or later. Restarts Play, reads the building on the
server (tools/play/forge_clearance.lua), then on the client
(tools/play/forge_check.lua) gives the hold a board and three rare cannons
of the furthest sea (Studio-only Dev remotes), walks to the anvil and
triggers its prompt, reads the «Редкость» tab, presses the board's button,
reads the hold; opens «Вид», the cannons' group and a target and presses it
-- the buttons through user_mouse_input. Only DECISIONS' allowed tools
(mcp_session.ALLOWED).

usage: python3 tools/play/run_forge_check.py
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session  # noqa: E402

HERE = os.path.dirname(__file__)
WINDOW = "LocalPlayer.PlayerGui.Windows.Forge.Content"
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


def row_of(report):
    text, _, row = report.rpartition("\nROW=")
    return text, row.strip()


def main():
    s = Session()
    step = read("forge_check.lua")

    def run(name):
        return s.client(step.replace("%STEP%", name))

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
        print(s.call("execute_luau", {"datamodel_type": "Server", "code": read("forge_clearance.lua")}))
        print(run("start"))
        time.sleep(2)
        print("\n## Prompt\n")
        print(run("open"))
        time.sleep(1)
        print("\n## «Редкость»\n")
        report, row = row_of(run("rarity"))
        print(report)
        click(s, f"{WINDOW}.{row}.Action")
        time.sleep(2)
        print("\n## After the board's button\n")
        print(run("upped"))
        click(s, f"{WINDOW}.Tabs.Tab_kind")
        time.sleep(1)
        print("\n## «Вид»\n")
        report, row = row_of(run("kind"))
        print(report)
        click(s, f"{WINDOW}.{row}.Action")
        time.sleep(1)
        print("\n## The group open\n")
        report, row = row_of(run("targets"))
        print(report)
        click(s, f"{WINDOW}.{row}.Action")
        time.sleep(2)
        print("\n## After the target's button\n")
        print(run("changed"))
    finally:
        try:
            s.stop_play()
        finally:
            s.close()


if __name__ == "__main__":
    main()
