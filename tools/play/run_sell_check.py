#!/usr/bin/env python3
"""Play check through Studio's MCP: selling an item from the hold
(tools/play/sell_check.lua), on the Studio profile past 10:00 of play
(after tools/play/run_ftue.py). Opens "Инвентарь", presses "Продать" on a
common (one press sells) and on an epic (the first press arms "Точно?",
the second sells), and checks coins, counts, text sizes and the buttons'
size. Only DECISIONS' allowed tools (mcp_session.ALLOWED).

usage: python3 tools/play/run_sell_check.py
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session  # noqa: E402

HERE = os.path.dirname(__file__)
CONTENT = "LocalPlayer.PlayerGui.Windows.Inventory.Content"
WINDOW_OPEN = 'return tostring(game:GetService("Players").LocalPlayer.PlayerGui.Windows.Inventory.Visible)'
SCROLL = """
local content = game:GetService("Players").LocalPlayer.PlayerGui.Windows.Inventory.Content
local row = content:FindFirstChild("%s")
if row == nil then return "no row %s" end
local top = row.AbsolutePosition.Y - content.AbsolutePosition.Y + content.CanvasPosition.Y
content.CanvasPosition = Vector2.new(0, math.max(0, top - 4))
return "scrolled"
"""
# The button's text and whether it fits its box at 14 px: a clone with
# TextScaled off at TextSize 14, wrapping (TextFits) -- the card_lines
# measure, so a wrap is counted too.
BUTTON = """
local row = game:GetService("Players").LocalPlayer.PlayerGui.Windows.Inventory.Content:FindFirstChild("%s")
local sell = row and row:FindFirstChild("Sell")
if sell == nil then return "none|false|0x0" end
local clone = sell:Clone()
clone.TextScaled = false
clone.TextSize = 14
clone.TextWrapped = true
clone.Parent = sell.Parent
task.wait(0.1)
local fits = clone.TextFits
clone:Destroy()
return string.format("%%s|%%s|%%.0fx%%.0f", sell.Text, tostring(fits), sell.AbsoluteSize.X, sell.AbsoluteSize.Y)
"""
STATE = """
local pp = shared.ppSell
local Items = require(game:GetService("ReplicatedStorage").Shared.logic.Items)
local d = pp.data
return string.format("%%.4f|%%d|%%d|%%s", d.coins + d.coinRemainder,
\tItems.count(d, "%s", "normal"), #pp.sold, table.concat(pp.refused, ","))
"""


def press(s, row):
    print(s.client(SCROLL % (row, row)))
    time.sleep(0.5)
    s.call("user_mouse_input", {"datamodel_type": "Client", "actions": [
        {"action": "moveTo", "instance_path": f"{CONTENT}.{row}.Sell"},
        {"action": "mouseButtonClick", "mouse_button": "left"},
    ]})


def main():
    s = Session()
    rows, failures = [], 0

    def check(label, ok, detail):
        nonlocal failures
        if not ok:
            failures += 1
        rows.append(f"| {label} | {detail} | {'PASS' if ok else 'FAIL'} |")

    try:
        s.wait_studio()
        # A fresh Play, so the client runs the latest code.
        if s.playing():
            s.stop_play()
            # A Play started too soon after a stop once left Studio stuck.
            time.sleep(10)
        s.start_play()
        time.sleep(8)
        with open(os.path.join(HERE, "sell_check.lua"), encoding="utf-8") as f:
            ready = s.client(f.read()).strip()
        print(ready)
        if not ready.startswith("ready"):
            return
        _, common, epic = ready.split()
        values = s.client('local pp = shared.ppSell; return string.format("%.4f|%.4f|%.4f", pp.coins, pp.commonValue, pp.epicValue)').split("|")
        coins0, common_value, epic_value = (float(v) for v in values)
        if s.client(WINDOW_OPEN).strip() != "true":
            s.call("user_mouse_input", {"datamodel_type": "Client", "actions": [
                {"action": "moveTo", "instance_path": "LocalPlayer.PlayerGui.Hud.Menu.Inventory"},
                {"action": "mouseButtonClick", "mouse_button": "left"},
            ]})
            time.sleep(1.5)

        # The common: one press sells one copy.
        common_row = f"Hold_{common}_normal"
        text, fits, size = s.client(BUTTON % common_row).split("|")
        w, h = (float(v) for v in size.split("x"))
        check("the common's button", text.startswith("Продать +") and fits == "true" and w >= 44 and h >= 44,
              f"«{text}», fits at 14 px: {fits}, button {size}")
        count_before = int(s.client(STATE % common).split("|")[1])
        press(s, common_row)
        time.sleep(2)
        coins1, count_after, sold, refused = s.client(STATE % common).split("|")
        check(f"one press sells one {common}", int(count_after) == count_before - 1 and abs(float(coins1) - coins0 - common_value) < 1e-6,
              f"copies {count_before} -> {count_after}; coins +{float(coins1) - coins0:.2f} (sellValue {common_value:.2f}); refusals: {refused or 'none'}")

        # The epic: the first press arms, the second sells.
        epic_row = f"Hold_{epic}_normal"
        count_before = int(s.client(STATE % epic).split("|")[1])
        press(s, epic_row)
        time.sleep(0.7)
        armed_text, armed_fits, _ = s.client(BUTTON % epic_row).split("|")
        count_armed = int(s.client(STATE % epic).split("|")[1])
        check(f"the first press on {epic} arms «Точно?» and sells nothing", armed_text.startswith("Точно? +") and armed_fits == "true" and count_armed == count_before,
              f"«{armed_text}», fits at 14 px: {armed_fits}, copies {count_before} -> {count_armed}")
        press(s, epic_row)
        time.sleep(2)
        coins2, count_after, sold, refused = s.client(STATE % epic).split("|")
        check(f"the second press within 3 s sells one {epic}", int(count_after) == count_before - 1 and abs(float(coins2) - float(coins1) - epic_value) < 1e-6,
              f"copies {count_before} -> {count_after}; coins +{float(coins2) - float(coins1):.2f} (sellValue {epic_value:.2f}); sales {sold}; refusals: {refused or 'none'}")
        print("| Check | Detail | OK |")
        print("| --- | --- | --- |")
        print("\n".join(rows))
        print()
        print("PASS" if failures == 0 else f"FAIL ({failures})")
    finally:
        s.close()


if __name__ == "__main__":
    main()
