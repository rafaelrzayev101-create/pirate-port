#!/usr/bin/env python3
"""Play check through Studio's MCP: "Снять" at the dock and none at sea
(tools/play/unequip_check.lua), on the Studio profile past 10:00 with two
ships (after tools/play/run_ftue.py). Restarts Play, waits until ship A is
at its dock with an item and ship B is at sea, opens "Инвентарь", checks
that B's rows have no "Снять", presses "Снять" on A's row and "Надеть" on
the item's hold row through user_mouse_input, and checks the slot and the
hold after each. Only DECISIONS' allowed tools (mcp_session.ALLOWED).

usage: python3 tools/play/run_unequip_check.py
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session  # noqa: E402

HERE = os.path.dirname(__file__)
CONTENT = "LocalPlayer.PlayerGui.Windows.Inventory.Content"
POLL = 'local pp = shared.ppUnequip; return (pp and pp.ready) and "ready" or "-"'
INFO = 'local pp = shared.ppUnequip; return table.concat({pp.a, pp.b, pp.slot, pp.itemId, pp.variant}, "|")'
WINDOW_OPEN = 'return tostring(game:GetService("Players").LocalPlayer.PlayerGui.Windows.Inventory.Visible)'
SCROLL = """
local content = game:GetService("Players").LocalPlayer.PlayerGui.Windows.Inventory.Content
local row = content:FindFirstChild("%s")
if row == nil then return "no row %s" end
local top = row.AbsolutePosition.Y - content.AbsolutePosition.Y + content.CanvasPosition.Y
content.CanvasPosition = Vector2.new(0, math.max(0, top - 4))
return "scrolled"
"""
# B's rows: how many carry an "Unequip" button (must be 0 at sea).
B_BUTTONS = """
local content = game:GetService("Players").LocalPlayer.PlayerGui.Windows.Inventory.Content
local rows, buttons = 0, 0
for _, row in content:GetChildren() do
\tif string.sub(row.Name, 1, %d) == "%s" then
\t\trows += 1
\t\tif row:FindFirstChild("Unequip") then buttons += 1 end
\tend
end
return rows .. "|" .. buttons
"""
# A button's text, whether it fits at 14 px, its size.
BUTTON = """
local row = game:GetService("Players").LocalPlayer.PlayerGui.Windows.Inventory.Content:FindFirstChild("%s")
local b = row and row:FindFirstChild("%s")
if b == nil then return "none|false|0x0" end
local c = b:Clone(); c.TextScaled = false; c.TextSize = 14; c.TextWrapped = true; c.Parent = b.Parent
task.wait(0.1)
local fits = c.TextFits
c:Destroy()
return string.format("%%s|%%s|%%.0fx%%.0f", b.Text, tostring(fits), b.AbsoluteSize.X, b.AbsoluteSize.Y)
"""
STATE = """
local pp = shared.ppUnequip
local d = pp.data
local worn = d.ships[pp.a].equipped[pp.slot]
local entry = d.inventory[pp.itemId]
return string.format("%s|%d|%s", worn and worn.id or "empty", entry and entry[pp.variant] or 0, table.concat(pp.refused, ","))
"""


def restart(s):
    if s.playing():
        s.stop_play()
        # A Play started too soon after a stop once left Studio stuck.
        time.sleep(10)
    try:
        s.start_play()
    except Exception as error:  # Studio sometimes answers late after a long Play
        print("start_play failed once:", error)
        time.sleep(10)
        if not s.playing():
            s.start_play()
    time.sleep(8)


def press(s, row, button):
    print(s.client(SCROLL % (row, row)))
    time.sleep(0.5)
    s.call("user_mouse_input", {"datamodel_type": "Client", "actions": [
        {"action": "moveTo", "instance_path": f"{CONTENT}.{row}.{button}"},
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
        restart(s)
        with open(os.path.join(HERE, "unequip_check.lua"), encoding="utf-8") as f:
            print(s.client(f.read()))
        deadline = time.monotonic() + 10 * 60
        while time.monotonic() < deadline and s.client(POLL).strip() != "ready":
            time.sleep(3)
        info = s.client(INFO).strip()
        print("ready:", info)
        a, b, slot, item, variant = info.split("|")
        if s.client(WINDOW_OPEN).strip() != "true":
            s.call("user_mouse_input", {"datamodel_type": "Client", "actions": [
                {"action": "moveTo", "instance_path": "LocalPlayer.PlayerGui.Hud.Menu.Inventory"},
                {"action": "mouseButtonClick", "mouse_button": "left"},
            ]})
            time.sleep(1.5)
        prefix = f"Ship_{b}_"
        b_rows, b_buttons = s.client(B_BUTTONS % (len(prefix), prefix)).split("|")
        check(f"{b} at sea: no «Снять» on its rows", int(b_buttons) == 0, f"{b_rows} rows, {b_buttons} with «Снять»")
        a_row = f"Ship_{a}_{slot}"
        text, fits, size = s.client(BUTTON % (a_row, "Unequip")).split("|")
        w, h = (float(v) for v in size.split("x"))
        check(f"{a} at the dock: «Снять» on {slot}", text == "Снять" and fits == "true" and w >= 44 and h >= 44,
              f"«{text}», fits at 14 px: {fits}, button {size}")
        worn0, held0, _ = s.client(STATE).split("|")
        press(s, a_row, "Unequip")
        time.sleep(2)
        worn1, held1, refused = s.client(STATE).split("|")
        check(f"«Снять» puts {item} back into the hold", worn1 == "empty" and int(held1) == int(held0) + 1,
              f"slot {worn0} -> {worn1}; hold {held0} -> {held1}; refusals: {refused or 'none'}")
        hold_row = f"Hold_{item}_{variant}"
        press(s, hold_row, "Equip")
        time.sleep(2)
        worn2, held2, refused = s.client(STATE).split("|")
        check(f"«Надеть» puts it back on {a}", worn2 == item and int(held2) == int(held0),
              f"slot {worn1} -> {worn2}; hold {held1} -> {held2}; refusals: {refused or 'none'}")
        s.client("shared.ppUnequip.stop = true; return 'stopped'")
        print("| Check | Detail | OK |")
        print("| --- | --- | --- |")
        print("\n".join(rows))
        print()
        print("PASS" if failures == 0 else f"FAIL ({failures})")
    finally:
        s.close()


if __name__ == "__main__":
    main()
