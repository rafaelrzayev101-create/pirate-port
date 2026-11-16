#!/usr/bin/env python3
"""Play check through Studio's MCP, stage 3 commit 5.5: the forge on the
Studio profile at sea 5 or later. Restarts Play, reads the building on the
server (tools/play/forge_clearance.lua), then on the client
(tools/play/forge_check.lua) gives the hold a board and three rare cannons
of the furthest sea (Studio-only Dev remotes), walks to the anvil and
triggers its prompt, reads the «Редкость» tab, presses the board's button,
reads the hold; opens «Вид», the cannons' group and a target and presses it
-- the buttons by the mouse (Session.click). Only DECISIONS' allowed tools
(mcp_session.ALLOWED).

usage: python3 tools/play/run_forge_check.py
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session, script  # noqa: E402

WINDOW = "LocalPlayer.PlayerGui.Windows.Forge.Content"


def row_of(report):
    text, _, row = report.rpartition("\nROW=")
    return text, row.strip()


def main():
    with Session() as s:
        run = s.scenario(script("forge_check.lua"))

        s.restart(stop_settle=5, start_settle=11)
        print("## Building (server)\n")
        print(s.server(script("forge_clearance.lua")))
        print(run("start"))
        time.sleep(2)
        print("\n## Prompt\n")
        print(run("open"))
        time.sleep(1)
        print("\n## «Редкость»\n")
        report, row = row_of(run("rarity"))
        print(report)
        s.click(f"{WINDOW}.{row}.Action")
        time.sleep(2)
        print("\n## After the board's button\n")
        print(run("upped"))
        s.click(f"{WINDOW}.Tabs.Tab_kind")
        time.sleep(1)
        print("\n## «Вид»\n")
        report, row = row_of(run("kind"))
        print(report)
        s.click(f"{WINDOW}.{row}.Action")
        time.sleep(1)
        print("\n## The group open\n")
        report, row = row_of(run("targets"))
        print(report)
        s.click(f"{WINDOW}.{row}.Action")
        time.sleep(2)
        print("\n## After the target's button\n")
        print(run("changed"))


if __name__ == "__main__":
    main()
