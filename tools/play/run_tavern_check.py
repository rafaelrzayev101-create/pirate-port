#!/usr/bin/env python3
"""Play check through Studio's MCP, stage 3 commit 5.4: the tavern on the
Studio profile at sea 4 or later. Restarts Play, reads the building on the
server (tools/play/tavern_clearance.lua), then on the client
(tools/play/tavern_check.lua) walks to the counter and triggers its
prompt, reads the window, presses the first unbought offer's «Купить» through
the mouse (Session.click) and reads it again. Only DECISIONS' allowed tools
(mcp_session.ALLOWED); coins only through the Studio-only Dev remote.

usage: python3 tools/play/run_tavern_check.py
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session, script  # noqa: E402


def main():
    with Session() as s:
        step = s.scenario(script("tavern_check.lua"))
        s.restart(stop_settle=5, start_settle=11)
        print("## Building (server)\n")
        print(s.server(script("tavern_clearance.lua")))
        print(step("start"))
        time.sleep(2)
        print("\n## Prompt\n")
        print(step("open"))
        time.sleep(1)
        print("\n## Window\n")
        window = step("window")
        report, _, slot = window.rpartition("\nSLOT=")
        print(report)
        if slot.strip() != "0":
            s.click(f"LocalPlayer.PlayerGui.Windows.Tavern.Content.Offer_{slot.strip()}.Buy")
        time.sleep(2)
        print("\n## After «Купить»\n")
        print(step("after"))


if __name__ == "__main__":
    main()
