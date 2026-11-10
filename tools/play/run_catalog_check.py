#!/usr/bin/env python3
"""Play check through Studio's MCP, stage 3 commit G: the item book on the
Studio profile at sea 7, then after a Studio reset. Restarts Play and, on
the client (tools/play/catalog_check.lua): the menu of four; a sea-1 item
not in the book yet given by the Studio-only Dev remote, «Каталог» pressed
-- its row «NEW» on tab 1, Catalog_Seen clears it, reopened without
«NEW»; the goal bar after sea 7 with coins under the cheapest level
(levels bought down to it) -- «Каталог: <море 7> N%», its button opens the
book on tab 7 -- and with coins for a level -- the level; then Dev_ResetProfile
and the 4 start marks. Restore the sea-7 profile afterwards with
tools/play/run_autosend_check.py. Only DECISIONS' allowed tools.

usage: python3 tools/play/run_catalog_check.py [--no-reset]
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session  # noqa: E402

HERE = os.path.dirname(__file__)
GUI = "LocalPlayer.PlayerGui"
AWAY_OPEN = """
local away = game:GetService("Players").LocalPlayer.PlayerGui.Windows:FindFirstChild("AwayWindow")
return tostring(away ~= nil and away.Visible)
"""
PICK = """
local RS = game:GetService("ReplicatedStorage")
local Catalog = require(RS.Shared.logic.Catalog)
local config = require(RS.Shared.data.config)
local items = require(RS.Shared.data.items)
local data = shared.ppBook.data
for _, row in Catalog.rows(1, items, config) do
\tif row.variant == "normal" and Catalog.counted(items[row.itemId], "normal", config)
\t\tand not Catalog.has(data, row.itemId, "normal") then
\t\treturn row.itemId
\tend
end
return ""
"""


def click(s, path):
    s.call("user_mouse_input", {"datamodel_type": "Client", "actions": [
        {"action": "moveTo", "instance_path": path},
        {"action": "mouseButtonClick", "mouse_button": "left"},
    ]})


BOOK_OPEN = """
local w = game:GetService("Players").LocalPlayer.PlayerGui.Windows:FindFirstChild("Catalog")
return tostring(w ~= nil and w.Visible)
"""
VISIBLE_WINDOWS = """
local names = {}
for _, w in game:GetService("Players").LocalPlayer.PlayerGui.Windows:GetChildren() do
\tif w:IsA("GuiObject") and w.Visible then table.insert(names, w.Name) end
end
return table.concat(names, ", ")
"""
SCRIPT_STATE = """
local RS = game:GetService("ReplicatedStorage")
local Onboarding = require(RS.Shared.logic.Onboarding)
local config = require(RS.Shared.data.config)
local items = require(RS.Shared.data.items)
local d = shared.ppBook.data
local goal = Onboarding.goal(d, config, items, { now = workspace:GetServerTimeNow() })
return string.format("%d|%s|%s", d.flags.onboardingStep, goal and goal.id or "none",
\ttostring(goal and goal.action and goal.action.kind))
"""
SHIP2 = """
local RS = game:GetService("ReplicatedStorage")
local Ships = require(RS.Shared.logic.Ships)
local d = shared.ppBook.data
local ship = d.ships.ship_2
if ship == nil then return "none" end
return ship.class .. "|" .. Ships.state(ship, workspace:GetServerTimeNow() - 0.25)
"""


def main():
    s = Session()
    with open(os.path.join(HERE, "catalog_check.lua"), encoding="utf-8") as f:
        source = f.read()

    def step(name, item="", sea=1):
        return s.client(source.replace("%STEP%", name).replace("%ITEM%", item).replace("%SEA%", str(sea)))

    def fire(code):
        return s.client(f'local r = game:GetService("ReplicatedStorage") {code} return "ok"')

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
            click(s, f"{GUI}.Windows.AwayWindow.Content.ClaimAll")
            time.sleep(2)
        print(step("start"))
        time.sleep(2)
        print("\n## Menu\n")
        print(step("menu"))
        item = s.client(PICK).strip()
        print(f"\nnew item for tab 1: {item or 'none (sea 1 all found)'}")
        if item:
            fire(f'r.DevRemotes.Dev_GrantItem:FireServer("{item}", "normal")')
            time.sleep(2)
        # The away window may come late (the claims of ships back meanwhile);
        # one window at a time, so it goes first.
        for _ in range(5):
            if s.client(AWAY_OPEN).strip() != "true":
                break
            click(s, f"{GUI}.Windows.AwayWindow.Content.ClaimAll")
            time.sleep(2)
        retries = 0
        for _ in range(3):
            click(s, f"{GUI}.Hud.Menu.Catalog")
            time.sleep(2)
            if s.client(BOOK_OPEN).strip() == "true":
                break
            retries += 1
            # Which window shows instead (one window at a time).
            print("not open; visible windows: " + s.client(VISIBLE_WINDOWS).strip())
        print("\n## The book, tab 1\n")
        print(f"(clicks before it opened: {retries + 1})")
        print(step("window", item, 1))
        time.sleep(1.5)
        print(step("seen", item, 1))
        click(s, f"{GUI}.Windows.Catalog.Close")
        time.sleep(1)
        click(s, f"{GUI}.Hud.Menu.Catalog")
        time.sleep(2)
        print(step("again", item, 1))
        click(s, f"{GUI}.Windows.Catalog.Close")
        time.sleep(1)
        # A profile rebuilt after a reset (run_autosend_check.py) has not
        # played the first minutes' script: its goals come first. Each one by
        # its own button (the board at the shipyard), to step 10.
        for _ in range(240):
            onboarding, goal_id, kind = s.client(SCRIPT_STATE).strip().split("|")
            if int(onboarding) >= 10:
                break
            if goal_id in ("buy_board", "save_for_board"):
                fire('r.DevRemotes.Dev_GrantCoins:FireServer(1000) task.wait(0.5) '
                     'r.Remotes.Shipyard_Buy:FireServer("plank_pine")')
            elif kind not in ("nil", "open_shop"):
                click(s, f"{GUI}.Hud.GoalBar.Action")
            elif int(onboarding) == 9:
                # The first merge: three copies of one item to merge.
                fire('for _ = 1, 3 do r.DevRemotes.Dev_GrantItem:FireServer("cannon_bronze", "normal") end')
            time.sleep(3)
        print(f"onboarding: {s.client(SCRIPT_STATE).strip()}")
        # The goals before the catalog's: ready merges (the goal's own
        # button), ship 2 rebuilt into the furthest class.
        for _ in range(40):
            goal_id = step("goal").strip().split("|")[0]
            if goal_id == "boss_sea":
                # Its button may sit in the action row: the fight by its remote.
                fire('local O = require(r.Shared.logic.Onboarding) '
                     'local g = O.goal(shared.ppBook.data, require(r.Shared.data.config), '
                     'require(r.Shared.data.items), { now = workspace:GetServerTimeNow() }) '
                     'if g and g.bossId then r.Remotes.Boss_Fight:FireServer(g.bossId) end')
                time.sleep(7)
                continue
            if goal_id != "merge":
                break
            click(s, f"{GUI}.Hud.GoalBar.Action")
            time.sleep(1.5)
        for _ in range(60):
            state = s.client(SHIP2).strip()
            if state == "none" or state.startswith("ship_of_the_line"):
                break
            if state.endswith("|Ready"):
                fire('r.Remotes.Voyage_Claim:FireServer("ship_2")')
            elif state.endswith("|Idle"):
                fire('r.Remotes.Shipyard_Buy:FireServer("ship_of_the_line")')
            time.sleep(5)
        print(f"ship 2: {s.client(SHIP2).strip()}; goal before the coins: {step('goal').strip()}")
        # Coins under the cheapest level: levels bought down to it.
        for _ in range(120):
            cls, price, speed, coins = s.client(source.replace("%STEP%", "price")).strip().split("|")
            if int(coins) < int(price):
                break
            track = "speed" if speed == "1" else "cargo"
            fire(f'r.Remotes.Ship_Upgrade:FireServer("ship_1", "{track}")')
            time.sleep(0.4)
        time.sleep(1.5)
        goal_id, text, action, kind, coins = step("goal").strip().split("|")
        ok = goal_id == "catalog" and text.startswith("Каталог: Ледяное море") and action == "Каталог"
        print("\n## The goal bar after sea 7\n")
        print("| Check | Detail | OK |\n| --- | --- | --- |")
        print(f"| coins under the cheapest level ({price}): the catalog | «{text}», button «{action}», coins {coins} | {'PASS' if ok else 'FAIL'} |")
        click(s, f"{GUI}.Hud.GoalBar.Action")
        time.sleep(2)
        print(step("again", "", 7))
        click(s, f"{GUI}.Windows.Catalog.Close")
        time.sleep(1)
        fire(f'r.DevRemotes.Dev_GrantCoins:FireServer({int(price) + 1})')
        time.sleep(2)
        goal_id, text, action, kind, coins = step("goal").strip().split("|")
        ok = goal_id == "level" and kind == "open_shop"
        print(f"| coins for a level: the level | «{text}», button «{action}», coins {coins} | {'PASS' if ok else 'FAIL'} |")
        if "--no-reset" in sys.argv:
            return
        print("\n## After Dev_ResetProfile\n")
        fire('r.DevRemotes.Dev_ResetProfile:FireServer()')
        time.sleep(3)
        fire('r.DevRemotes.Dev_Resync:FireServer()')
        time.sleep(2)
        print(step("marks"))
    finally:
        try:
            s.stop_play()
        finally:
            s.close()


if __name__ == "__main__":
    main()
