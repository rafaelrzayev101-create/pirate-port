#!/usr/bin/env python3
"""Play check through Studio's MCP, stage 3 commit 5.6: a ship with an
engine leaves again by itself after the claim (tools/play/autosend_check.lua).
Brings the Studio profile to sea 7 with the Studio-only Dev remotes (coins,
gates 4-7, ship 1 rebuilt into a ship of the line), puts three rainbow
mythic sails of sea 7 on it (a voyage of under a minute) and an engine,
sends it by the HUD's «Отправить» (a ship with an engine with no voyage
keeps the button); checks the label over the ship at sea and back («Авто
· в море N с», «Груз! · авто»: one line, 14 px or more), then claims it
by the HUD's «Забрать груз» and checks that it is at sea again at once,
with the cargo event before the departure's. The profile stays at sea 7 (the checks of pets, the tavern
and the forge need seas 3-5+). Only DECISIONS' allowed tools
(mcp_session.ALLOWED).

usage: python3 tools/play/run_autosend_check.py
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
SHIP = """
local pp = shared.ppAuto
local d = pp.data
local Ships = require(game:GetService("ReplicatedStorage").Shared.logic.Ships)
local ship = d and d.ships and d.ships.ship_1
if ship == nil then return "none" end
local now = workspace:GetServerTimeNow() - 0.25
local v = ship.voyage
return string.format("%s|%s|%d|%s|%s|%d", ship.class, Ships.state(ship, now), d.seaUnlocked,
\tv and tostring(v.departedAt) or "-", v and string.format("%.1f", v.duration) or "-", ship.equipped.engine_1 and 1 or 0)
"""
SETUP = """
local RS = game:GetService("ReplicatedStorage")
local remotes, dev = RS.Remotes, RS.DevRemotes
local pp = shared.ppAuto
local Ships = require(RS.Shared.logic.Ships)
local log = {}
dev.Dev_GrantCoins:FireServer(300000000)
task.wait(1)
for sea = (pp.data.seaUnlocked or 1) + 1, 7 do
\tremotes.Gate_Unlock:FireServer(sea)
\ttask.wait(1.2)
end
table.insert(log, "sea " .. tostring(pp.data.seaUnlocked))
-- Ship 1 at its dock for the rebuild: claim it if it is back.
local now = workspace:GetServerTimeNow() - 0.25
if Ships.state(pp.data.ships.ship_1, now) == "Ready" then
\tremotes.Voyage_Claim:FireServer("ship_1")
\ttask.wait(1.5)
end
if pp.data.ships.ship_1.class ~= "ship_of_the_line" then
\tremotes.Shipyard_Buy:FireServer("ship_of_the_line")
\ttask.wait(1.5)
end
table.insert(log, "ship_1 " .. tostring(pp.data.ships.ship_1.class))
for _ = 1, 3 do dev.Dev_GrantItem:FireServer("sail_s7_mythic", "rainbow") end
dev.Dev_GrantItem:FireServer("engine_s7_common", "normal")
task.wait(1.5)
for n = 1, 3 do
\tif pp.data.ships.ship_1.equipped["sail_" .. n] == nil then
\t\tremotes.Ship_Equip:FireServer("ship_1", "sail_" .. n, "sail_s7_mythic", "rainbow")
\t\ttask.wait(0.4)
\tend
end
if pp.data.ships.ship_1.equipped.engine_1 == nil then
\tremotes.Ship_Equip:FireServer("ship_1", "engine_1", "engine_s7_common", "normal")
\ttask.wait(1)
end
return table.concat(log, "; ") .. "; refusals: " .. table.concat(pp.refused, ",")
"""
LABEL = """
local TextService = game:GetService("TextService")
local boats = nil
for _, plot in workspace:WaitForChild("Port"):WaitForChild("Plots"):GetChildren() do
\tif plot:GetAttribute("OwnerUserId") == game:GetService("Players").LocalPlayer.UserId then boats = plot:FindFirstChild("Boats") end
end
local model = boats and boats:FindFirstChild("ship_1")
local fx = workspace:FindFirstChild("LocalVoyageFx")
local label = nil
if model and fx then
\tfor _, gui in fx:GetChildren() do
\t\tif gui:IsA("BillboardGui") and gui.Adornee and gui.Adornee:IsDescendantOf(model) then
\t\t\tlabel = gui:FindFirstChildWhichIsA("TextLabel")
\t\tend
\tend
end
if label == nil then return "none|0|0|0" end
-- A billboard off the screen has no AbsoluteSize: its box from the layout
-- (VoyageView: the BillboardGui's offset size times the label's scale).
local gui = label.Parent :: BillboardGui
local w = gui.Size.X.Offset * label.Size.X.Scale + label.Size.X.Offset
local h = gui.Size.Y.Offset * label.Size.Y.Scale + label.Size.Y.Offset
local size = 1
for s = 100, 1, -1 do
\tlocal b = TextService:GetTextSize(label.Text, s, label.Font, Vector2.new(w, 1e5))
\tif b.Y <= h + 0.5 and b.X <= w + 0.5 then size = s break end
end
local lines = math.floor(TextService:GetTextSize(label.Text, size, label.Font, Vector2.new(w, 1e5)).Y / size + 0.5)
return string.format("%s|%d|%d|%.0fx%.0f", label.Text, size, lines, w, h)
"""


UNEQUIP = 'game:GetService("ReplicatedStorage").Remotes.Ship_Unequip:FireServer("ship_1", "engine_1") return "off"'
EQUIP = ('game:GetService("ReplicatedStorage").Remotes.Ship_Equip:FireServer("ship_1", "engine_1", '
         '"engine_s7_common", "normal") return "on"')
BUTTON = """
local b = game:GetService("Players").LocalPlayer.PlayerGui.Hud.Actions:FindFirstChild("%s")
if b == nil then return "false|0x0" end
return string.format("%%s|%%.0fx%%.0f", tostring(b.Visible), b.AbsoluteSize.X, b.AbsoluteSize.Y)
"""


def click(s, path):
    s.call("user_mouse_input", {"datamodel_type": "Client", "actions": [
        {"action": "moveTo", "instance_path": path},
        {"action": "mouseButtonClick", "mouse_button": "left"},
    ]})


def restart(s):
    if s.playing():
        s.stop_play()
        time.sleep(10)
    s.start_play()
    time.sleep(8)


def main():
    s = Session()
    rows, failures = [], 0

    def check(label, ok, detail):
        nonlocal failures
        if not ok:
            failures += 1
        rows.append(f"| {label} | {detail} | {'PASS' if ok else 'FAIL'} |")

    def ship():
        return s.client(SHIP).strip().split("|")

    try:
        s.wait_studio()
        restart(s)
        time.sleep(3)
        for _ in range(5):
            if s.client(AWAY_OPEN).strip() != "true":
                break
            s.call("user_mouse_input", {"datamodel_type": "Client", "actions": [
                {"action": "moveTo", "instance_path": "LocalPlayer.PlayerGui.Windows.AwayWindow.Content.ClaimAll"},
                {"action": "mouseButtonClick", "mouse_button": "left"}]})
            time.sleep(2)
        with open(os.path.join(HERE, "autosend_check.lua"), encoding="utf-8") as f:
            print(s.client(f.read()))
        time.sleep(2)
        # Ship 1 must be at its dock for the rebuild: wait while it is at sea.
        deadline = time.monotonic() + 15 * 60
        while time.monotonic() < deadline and ship()[1] == "AtSea" and ship()[0] != "ship_of_the_line":
            time.sleep(5)
        print(s.client(SETUP))
        cls, state, sea, _, _, engine = ship()
        check("the profile at sea 7, ship 1 a ship of the line with an engine",
              cls == "ship_of_the_line" and sea == "7" and engine == "1", f"{cls}, sea {sea}, engine {engine}, {state}")
        if state != "Idle":
            # Back from an earlier run's voyage: take the engine off at the
            # dock (commit 5.6a), claim by the HUD button -- it stays -- and
            # put the engine on again: a ship with an engine with no voyage.
            while time.monotonic() < deadline and ship()[1] != "Ready":
                time.sleep(3)
            s.client(UNEQUIP)
            time.sleep(1.5)
            click(s, "LocalPlayer.PlayerGui.Hud.Actions.Claim")
            time.sleep(3)
            s.client(EQUIP)
            time.sleep(1.5)
        cls, state, sea, _, _, engine = ship()
        visible, size = s.client(BUTTON % "Send").strip().split("|")
        w, h = (float(v) for v in size.split("x"))
        check("a ship with an engine with no voyage: «Отправить» on the HUD", state == "Idle" and engine == "1"
              and visible == "true" and w >= 44 and h >= 44, f"state {state}, engine {engine}, visible {visible}, {size}")
        click(s, "LocalPlayer.PlayerGui.Hud.Actions.Send")
        time.sleep(2.5)
        state = ship()[1]
        text, size, lines, box = s.client(LABEL).strip().split("|")
        check("«Отправить» sends it; at sea: «Авто · в море N с» over the ship", state == "AtSea"
              and text.startswith("Авто · в море") and int(size) >= 14 and int(lines) == 1,
              f"state {state}; «{text}», {size} px, {lines} line(s), {box}")
        while time.monotonic() < deadline and ship()[1] != "Ready":
            time.sleep(3)
        time.sleep(1)
        text, size, lines, box = s.client(LABEL).strip().split("|")
        check("back: «Груз! · авто» over the ship", text == "Груз! · авто" and int(size) >= 14 and int(lines) == 1,
              f"«{text}», {size} px, {lines} line(s), {box}")
        visible, size = s.client(BUTTON % "Claim").strip().split("|")
        s.client('shared.ppAuto.events = {} return "ok"')
        before = time.time()
        click(s, "LocalPlayer.PlayerGui.Hud.Actions.Claim")
        time.sleep(3)
        cls, state, sea, departed, duration, engine = ship()
        events = s.client('return table.concat(shared.ppAuto.events, ",")').strip()
        refusals = s.client('return table.concat(shared.ppAuto.refused, ",")').strip()
        ok = visible == "true" and state == "AtSea" and departed != "-" and float(departed) >= before - 5
        cargo_first = "cargo" in events and "voyage_sent" in events and events.index("cargo") < events.index("voyage_sent")
        check("«Забрать груз» on the HUD: the ship with an engine is at sea again, by itself", ok,
              f"button visible {visible} ({size}); state {state}, departed {departed} "
              f"(claimed at about {before:.0f}), voyage {duration} s")
        check("the cargo comes before the departure", cargo_first, f"events of ship 1: {events}; refusals: {refusals or 'none'}")
        print("| Check | Detail | OK |")
        print("| --- | --- | --- |")
        print("\n".join(rows))
        print()
        print("PASS" if failures == 0 else f"FAIL ({failures})")
    finally:
        s.close()


if __name__ == "__main__":
    main()
