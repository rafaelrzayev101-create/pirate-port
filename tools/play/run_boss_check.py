#!/usr/bin/env python3
"""Play check through Studio's MCP: the boss of sea 2 (tools/play/boss_check.lua)
on the Studio profile with sea 2 or further open. Restarts Play, waits up to
--minutes of play for the boss to open (T(2) after gate 2, a migrated profile
counts from its first load), reads the bar, gives the fleet power with the
Studio-only Dev_GrantItem and Ship_Equip if it is short, presses «В бой»
through user_mouse_input, checks the chest, the profile and the texts at
14 px by the layout (on screen in 3D: the owner's batch), then sends a second fight the same day and expects boss_rested.
A beaten boss rests until the next UTC day, so a second run the same day
stops at "the sea-2 boss opens". Only DECISIONS' allowed tools
(mcp_session.ALLOWED).

usage: python3 tools/play/run_boss_check.py [--minutes 9]
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session  # noqa: E402

HERE = os.path.dirname(__file__)
STATE = """
local pp = shared.ppBoss
local d = pp.data or {}
local stats = d.stats or {}
return string.format("%s|%s|%s|%s|%d|%d", tostring(d.seaUnlocked), tostring((d.bosses or {}).monkey_king),
	tostring((d.rewards or {}).boss_monkey_king), tostring(stats.playSeconds), #pp.fights, d.coins or -1)
"""
POWER = """
local RS = game:GetService("ReplicatedStorage")
local Items = require(RS.Shared.logic.Items)
local Boss = require(RS.Shared.logic.Boss)
local config = require(RS.Shared.data.config)
local items = require(RS.Shared.data.items)
local d = shared.ppBoss.data
return Items.fleetPower(d, items, config) .. "|" .. Boss.requiredPower(config.bosses.monkey_king, config, items)
"""
# The boss's bar and name over its body with each label's height by the
# layout (the billboard's pixel size times the scales down to the label):
# a billboard off camera has no TextBounds, and how it reads in the 3D
# world goes to the owner's batch.
BAR = """
local boss = workspace:FindFirstChild("Boss")
local gui = boss and boss:FindFirstChild("Bar", true)
if gui == nil then return "none" end
local out = {}
for _, label in gui:GetDescendants() do
	if label:IsA("TextLabel") then
		local height, node = 1, label
		while node ~= gui do
			height *= node.Size.Y.Scale
			node = node.Parent
		end
		table.insert(out, string.format("%s=%.0f", label.Text, height * gui.Size.Y.Offset))
	end
end
return table.concat(out, ";")
"""
GIVE = """
local RS = game:GetService("ReplicatedStorage")
local Items = require(RS.Shared.logic.Items)
local config = require(RS.Shared.data.config)
local items = require(RS.Shared.data.items)
local remotes = RS.Remotes
for _ = 1, 3 do RS.DevRemotes.Dev_GrantItem:FireServer("cannon_s3_common", "normal") end
task.wait(1.5)
RS.DevRemotes.Dev_Resync:FireServer()
task.wait(1)
local d = shared.ppBoss.data
local put = 0
for _ = 1, 3 do
	local ship, slot = Items.bestSlotAtDock(d, "cannon_s3_common", "normal", config, items, workspace:GetServerTimeNow() - 0.25)
	if ship then remotes.Ship_Equip:FireServer(ship, slot, "cannon_s3_common", "normal"); put += 1; task.wait(0.6) end
	RS.DevRemotes.Dev_Resync:FireServer()
	task.wait(0.8)
	d = shared.ppBoss.data
end
return "equipped " .. put
"""
FIGHT_EVENT = """
local f = shared.ppBoss.fights[#shared.ppBoss.fights]
if f == nil then return "none" end
local parts = {}
for _, part in f.parts or {} do table.insert(parts, part.kind .. ":" .. tostring(part.amount or part.itemId)) end
return string.format("%s|%s|%s|%s", f.bossId, f.chest, tostring(f.repeatWin), table.concat(parts, ","))
"""
AGAIN = """
local pp = shared.ppBoss
local before = #pp.refused
game:GetService("ReplicatedStorage").Remotes.Boss_Fight:FireServer("monkey_king")
local t = os.clock()
while #pp.refused == before and os.clock() - t < 5 do task.wait(0.2) end
return pp.refused[#pp.refused] or "none"
"""
GOAL = """
local bar = game:GetService("Players").LocalPlayer.PlayerGui:FindFirstChild("GoalBar", true)
local text = bar and bar:FindFirstChild("Text", true)
return text and string.format("%s=%.0f", text.Text, text.TextBounds.Y) or "none"
"""


def arg(name, default):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default


def main():
    minutes = float(arg("--minutes", "9"))
    s = Session()
    rows, failures = [], 0

    def check(label, ok, detail):
        nonlocal failures
        if not ok:
            failures += 1
        rows.append(f"| {label} | {detail} | {'PASS' if ok else 'FAIL'} |")

    try:
        s.wait_studio()
        if s.playing():
            s.stop_play()
            time.sleep(10)
        s.start_play()
        time.sleep(8)
        with open(os.path.join(HERE, "boss_check.lua"), encoding="utf-8") as f:
            print(s.client(f.read()))
        time.sleep(2)
        print("state:", s.client(STATE))
        deadline = time.monotonic() + minutes * 60
        while time.monotonic() < deadline:
            state = s.client(STATE).strip().split("|")
            if state[1] in ("available", "defeated"):
                break
            time.sleep(10)
        state = s.client(STATE).strip().split("|")
        check("the sea-2 boss opens", state[1] == "available", f"monkey_king {state[1]}, play {state[3]} s")
        if state[1] != "available":
            return
        time.sleep(2)
        power, need = (float(v) for v in s.client(POWER).strip().split("|"))
        bar = s.client(BAR).strip()
        check("the boss's bar and name: texts, layout height >= 14 px",
              "Король обезьян" in bar and f"Сила флота {power:.0f} / {need:.0f}" in bar
              and all(float(p.rsplit("=", 1)[1]) >= 14 for p in bar.split(";")),
              f"{bar}; power {power:.0f}, needs {need:.0f}")
        goal = s.client(GOAL).strip()
        rows.append(f"| goal bar | {goal} | info |")
        if power < need:
            print(s.client(GIVE))
            time.sleep(2)
            power, need = (float(v) for v in s.client(POWER).strip().split("|"))
        check("the fleet is strong enough", power >= need, f"power {power:.0f} >= {need:.0f}")
        coins0 = int(s.client(STATE).strip().split("|")[5])
        s.call("user_mouse_input", {"datamodel_type": "Client", "actions": [
            {"action": "moveTo", "instance_path": "LocalPlayer.PlayerGui.Hud.Actions.Fight"},
            {"action": "mouseButtonClick", "mouse_button": "left"},
        ]})
        time.sleep(8)
        event = s.client(FIGHT_EVENT).strip()
        state = s.client(STATE).strip().split("|")
        coins1 = int(state[5])
        check("«В бой» wins: the first chest, the boss beaten once",
              event.startswith("monkey_king|monkey_king_chest|false") and "coins:16665" in event and "item:" in event
              and state[1] == "defeated" and state[2] == "claimed",
              f"{event}; boss {state[1]}, chest key {state[2]}, coins +{coins1 - coins0}")
        again = s.client(AGAIN).strip()
        check("a second fight the same day rests (no strike)", again == "boss_rested", f"refused: {again}")
        print("| Check | Detail | OK |")
        print("| --- | --- | --- |")
        print("\n".join(rows))
        print()
        print("PASS" if failures == 0 else f"FAIL ({failures})")
    finally:
        try:
            if s.playing():
                s.stop_play()
        finally:
            s.close()


if __name__ == "__main__":
    main()
