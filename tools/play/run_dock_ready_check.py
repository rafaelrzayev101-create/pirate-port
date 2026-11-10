#!/usr/bin/env python3
"""Play check through Studio's MCP, stage 3 commit 5.6a: a ship back with
its cargo stands at its dock (tools/play/dock_ready_check.lua), on the
Studio profile past 10:00 with two ships. Restarts Play, opens
"Инвентарь" and keeps it open; while ship A is at sea its rows have no
"Снять"; once A is back with its cargo (not claimed) the window shows
"Снять" by itself (State.onDockChanged, no sync), the press puts the item
into the hold, "Надеть" puts it back, and the shipyard's rebuild card is
not blocked by "в рейсе" for A. Only DECISIONS' allowed tools
(mcp_session.ALLOWED).

usage: python3 tools/play/run_dock_ready_check.py
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session  # noqa: E402

HERE = os.path.dirname(__file__)
CONTENT = "LocalPlayer.PlayerGui.Windows.Inventory.Content"
PHASE = 'local pp = shared.ppDock; return pp and pp.phase or "-"'
INFO = ('local pp = shared.ppDock; return table.concat({pp.a, pp.slot, pp.itemId, pp.variant, '
        'tostring(pp.backAt)}, "|")')
WINDOW_OPEN = 'return tostring(game:GetService("Players").LocalPlayer.PlayerGui.Windows.Inventory.Visible)'
AWAY_OPEN = """
local away = game:GetService("Players").LocalPlayer.PlayerGui.Windows:FindFirstChild("AwayWindow")
return tostring(away ~= nil and away.Visible)
"""
SCROLL = """
local content = game:GetService("Players").LocalPlayer.PlayerGui.Windows.Inventory.Content
local row = content:FindFirstChild("%s")
if row == nil then return "no row %s" end
local top = row.AbsolutePosition.Y - content.AbsolutePosition.Y + content.CanvasPosition.Y
content.CanvasPosition = Vector2.new(0, math.max(0, top - 4))
return "scrolled"
"""
HAS_UNEQUIP = """
local row = game:GetService("Players").LocalPlayer.PlayerGui.Windows.Inventory.Content:FindFirstChild("%s")
if row == nil then return "norow" end
return tostring(row:FindFirstChild("Unequip") ~= nil)
"""
STATE = """
local pp = shared.ppDock
local d = pp.data
local ship = d.ships[pp.a]
local worn = ship.equipped[pp.slot]
local entry = d.inventory[pp.itemId]
local now = workspace:GetServerTimeNow() - 0.25
local Ships = require(game:GetService("ReplicatedStorage").Shared.logic.Ships)
return string.format("%s|%d|%s|%s", worn and worn.id or "empty", entry and entry[pp.variant] or 0,
\tShips.state(ship, now), table.concat(pp.refused, ","))
"""
# A stronger copy of the same kind for the replacement check.
STRONGER = {"cannon_s2_rare": "cannon_s2_epic", "cannon_bronze": "cannon_bronze_sturdy",
            "cannon_s2_common": "cannon_s2_rare", "cannon_s3_common": "cannon_s3_rare"}
REPLACE = """
local RS = game:GetService("ReplicatedStorage")
local pp = shared.ppDock
RS.DevRemotes.Dev_GrantItem:FireServer("%(item)s", "normal")
task.wait(1.5)
RS.Remotes.Ship_Equip:FireServer(pp.a, "%(slot)s", "%(item)s", "normal")
return "sent"
"""
SHIPYARD = """
local gui = game:GetService("Players").LocalPlayer.PlayerGui
local window = gui.Windows:FindFirstChild("Shipyard")
local card = window and window:FindFirstChild("Rebuild", true)
if card == nil then return "none" end
local texts = {}
for _, label in card:GetDescendants() do
\tif label:IsA("TextLabel") or label:IsA("TextButton") then table.insert(texts, label.Text) end
end
return table.concat(texts, " / ")
"""


def restart(s):
    if s.playing():
        s.stop_play()
        time.sleep(10)
    try:
        s.start_play()
    except Exception as error:  # Studio sometimes answers late after a long Play
        print("start_play failed once:", error)
        time.sleep(10)
        if not s.playing():
            s.start_play()
    time.sleep(8)


def click(s, path):
    s.call("user_mouse_input", {"datamodel_type": "Client", "actions": [
        {"action": "moveTo", "instance_path": path},
        {"action": "mouseButtonClick", "mouse_button": "left"},
    ]})


def press(s, row, button):
    print(s.client(SCROLL % (row, row)))
    time.sleep(0.5)
    click(s, f"{CONTENT}.{row}.{button}")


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
        # The "Корабли вернулись" window of the rejoin covers the others:
        # "Забрать всё" closes it (the script would claim them anyway).
        time.sleep(3)
        for _ in range(5):
            if s.client(AWAY_OPEN).strip() != "true":
                break
            click(s, "LocalPlayer.PlayerGui.Windows.AwayWindow.Content.ClaimAll")
            time.sleep(2)
        with open(os.path.join(HERE, "dock_ready_check.lua"), encoding="utf-8") as f:
            print(s.client(f.read()))
        if s.client(WINDOW_OPEN).strip() != "true":
            click(s, "LocalPlayer.PlayerGui.Hud.Menu.Inventory")
            time.sleep(1.5)
        deadline = time.monotonic() + 10 * 60
        while time.monotonic() < deadline and s.client(PHASE).strip() == "prep":
            time.sleep(2)
        a, slot, item, variant, back_at = s.client(INFO).strip().split("|")
        print("sent:", a, slot, item, variant, back_at)
        a_row = f"Ship_{a}_{slot}"
        time.sleep(2)
        worn, held, state, _ = s.client(STATE).split("|")
        at_sea = s.client(HAS_UNEQUIP % a_row).strip()
        open_at_sea = s.client(WINDOW_OPEN).strip()
        check(f"{a} at sea: no «Снять» on {slot}", state == "AtSea" and at_sea == "false" and open_at_sea == "true",
              f"state {state}, «Снять»: {at_sea}, window open: {open_at_sea}")
        while time.monotonic() < deadline and s.client(PHASE).strip() != "ready":
            time.sleep(2)
        # The window redraws on the dock change alone (State.onDockChanged,
        # every 0.5 s): no sync comes when a ship is back.
        time.sleep(2)
        worn0, held0, state0, _ = s.client(STATE).split("|")
        back = s.client(HAS_UNEQUIP % a_row).strip()
        open_back = s.client(WINDOW_OPEN).strip()
        check(f"{a} back with its cargo: «Снять» on {slot} without a sync",
              state0 == "Ready" and back == "true" and open_back == "true",
              f"state {state0}, «Снять»: {back}, window open all along: {open_back}")
        press(s, a_row, "Unequip")
        time.sleep(2)
        worn1, held1, state1, refused = s.client(STATE).split("|")
        check(f"«Снять» on {a} back with its cargo", worn1 == "empty" and int(held1) == int(held0) + 1 and state1 == "Ready",
              f"slot {worn0} -> {worn1}; hold {held0} -> {held1}; state {state1}; refusals: {refused or 'none'}")
        press(s, f"Hold_{item}_{variant}", "Equip")
        time.sleep(2)
        worn2, held2, state2, refused = s.client(STATE).split("|")
        check(f"«Надеть» puts it back on {a}", worn2 == item and int(held2) == int(held0),
              f"slot {worn1} -> {worn2}; hold {held1} -> {held2}; state {state2}; refusals: {refused or 'none'}")
        # A replacement of the occupied slot while A is back with its cargo:
        # a stronger copy of the same kind (Studio-only Dev_GrantItem), sent
        # as the client's «Надеть» would send it.
        # Sent directly, not by the hold row's «Надеть»: that one may pick an
        # empty slot elsewhere; the offer itself is unequip.spec's test.
        if item not in STRONGER:
            rows.append(f"| a replacement on {a} back with its cargo | no stronger copy listed for {item} | info |")
        else:
            print(s.client(REPLACE % {"item": STRONGER[item], "slot": slot}))
            time.sleep(2.5)
            worn3, held3, state3, refused = s.client(STATE).split("|")
            check(f"a replacement on {a} back with its cargo", worn3 == STRONGER[item]
                  and int(held3) == int(held0) + 1 and state3 == "Ready" and not refused,
                  f"slot {worn2} -> {worn3}; {item} in the hold {held2} -> {held3}; state {state3}; "
                  f"refusals: {refused or 'none'}")
        click(s, "LocalPlayer.PlayerGui.Hud.Menu.Inventory")
        time.sleep(1)
        click(s, "LocalPlayer.PlayerGui.Hud.Menu.Shipyard")
        time.sleep(1.5)
        card = s.client(SHIPYARD).strip()
        if card == "none":
            rows.append(f"| the shipyard's rebuild card | no rebuild on sale on this profile | info |")
        else:
            check("the rebuild card isn't blocked by «в рейсе» while a ship is back", "в рейсе" not in card, card)
        s.client("shared.ppDock.stop = true; return 'stopped'")
        print("| Check | Detail | OK |")
        print("| --- | --- | --- |")
        print("\n".join(rows))
        print()
        print("PASS" if failures == 0 else f"FAIL ({failures})")
    finally:
        s.close()


if __name__ == "__main__":
    main()
