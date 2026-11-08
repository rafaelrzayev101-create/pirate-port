#!/usr/bin/env python3
"""Play check through Studio's MCP: two presses of the rebuild button send
one request (tools/play/rebuild_button.lua), on a profile past gate 3 with a
boat left (after tools/play/run_ftue.py). Runs the check in the background
until the boat is docked with the coins there, opens "Верфь" by its menu
button, presses its rebuild button twice in a row, and reads the server's
answers. Only DECISIONS' allowed tools (mcp_session.ALLOWED).

usage: python3 tools/play/run_rebuild_button.py [--minutes 8] [--resume]
  --resume: the check already runs in this Play (shared.ppButton); only press.
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session  # noqa: E402

HERE = os.path.dirname(__file__)
BUY = "LocalPlayer.PlayerGui.Windows.Shipyard.Content.Rebuild.Buy"
READY = 'local pp = shared.ppButton; return (pp and pp.ready) and "ready" or "-"'
CARD_OPEN = 'return tostring(game:GetService("Players").LocalPlayer.PlayerGui.Overlay.EggWindow.Visible)'
WINDOW_OPEN = 'return tostring(game:GetService("Players").LocalPlayer.PlayerGui.Windows.Shipyard.Visible)'
SCROLL = """
local content = game:GetService("Players").LocalPlayer.PlayerGui.Windows.Shipyard.Content
local row = content:FindFirstChild("Rebuild")
if row == nil then return "no rebuild row" end
local top = row.AbsolutePosition.Y - content.AbsolutePosition.Y + content.CanvasPosition.Y
content.CanvasPosition = Vector2.new(0, math.max(0, top - 4))
return "scrolled to the rebuild row"
"""
REPORT = """
local pp = shared.ppButton
pp.stop = true
local ok = pp.purchases == 1 and #pp.refused == 0
local lines = {
\t"| Check | Detail | OK |",
\t"| --- | --- | --- |",
\tstring.format("| two presses of the rebuild button in a row: one rebuild, the second press sends nothing | %d class purchase(s), refusals: %s | %s |",
\t\tpp.purchases, (#pp.refused > 0) and table.concat(pp.refused, ",") or "none", ok and "PASS" or "FAIL"),
\t"",
\t"Log:",
}
for _, line in pp.log do table.insert(lines, line) end
return table.concat(lines, "\\n")
"""


def arg(name, default):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default


def main():
    minutes = float(arg("--minutes", "8"))
    s = Session()
    try:
        s.wait_studio()
        if not s.playing():
            s.start_play()
            time.sleep(5)
        if "--resume" not in sys.argv:
            with open(os.path.join(HERE, "rebuild_button.lua"), encoding="utf-8") as f:
                print(s.client(f.read()))
        deadline = time.monotonic() + minutes * 60
        while time.monotonic() < deadline and s.client(READY).strip() != "ready":
            time.sleep(5)
        # A find card left open (an egg from the last chest) is modal: press
        # its "Отлично" first, as a player would.
        for _ in range(5):
            if s.client(CARD_OPEN).strip() != "true":
                break
            s.call("user_mouse_input", {"datamodel_type": "Client", "actions": [
                {"action": "moveTo", "instance_path": "LocalPlayer.PlayerGui.Overlay.EggWindow.Content.Card.Ok"},
                {"action": "mouseButtonClick", "mouse_button": "left"},
            ]})
            time.sleep(1.5)
        # The menu button toggles the window: press it only when it is shut.
        if s.client(WINDOW_OPEN).strip() != "true":
            s.call("user_mouse_input", {"datamodel_type": "Client", "actions": [
                {"action": "moveTo", "instance_path": "LocalPlayer.PlayerGui.Hud.Menu.Shipyard"},
                {"action": "mouseButtonClick", "mouse_button": "left"},
            ]})
            time.sleep(1.5)
        # The list is short in a small Studio window: scroll the rebuild row
        # into view first, as a player would, or the press lands off it.
        print(s.client(SCROLL))
        time.sleep(0.5)
        s.call("user_mouse_input", {"datamodel_type": "Client", "actions": [
            {"action": "moveTo", "instance_path": BUY},
            {"action": "mouseButtonClick", "mouse_button": "left"},
            {"action": "mouseButtonClick", "mouse_button": "left"},
        ]})
        time.sleep(4)
        print(s.client(REPORT))
    finally:
        s.close()


if __name__ == "__main__":
    main()
