#!/usr/bin/env python3
"""Play check through Studio's MCP, stage 3 commits H and I: the book's
section rewards on the Studio profile at sea 7 (tools/play/catalog_rewards_check.lua
on the client; rows given by the Studio-only Dev_GrantItem). A section
counts its normal rows common .. legendary (commit I):
  1. sea 1's section to 6 of 21 -- nothing; one row more -- 30%, 50 coins,
     the card «Каталог: Тихая бухта · 30%»;
  2. sea 7's section one row short of 30% (14 of 50), then a voyage with a
     forced gold chest until it brings an egg whose find is a new row: the
     chest card, the egg's ceremony, then the book's card; the coins are the
     cap's (14 500 978, half the expected eggs' cost), and the time from the
     find's event to the reward's;
  3. sea 4's section one row short of 30%, then the first win over its
     boss (it opens 24 min of play after gate 4; the runner waits): the
     fight, the boss's chest, then the book's card;
  4. seas 1 and 2 to 100%: the flag (50%), title (75%) and figurehead (100%)
     of each; worn from the furthest -- sea 2's flag and figurehead, the
     title «Знаток Банановых островов» over the head;
  5. Play again: nothing paid twice, the flag and figurehead still on;
     the goal bar to the next threshold (coins under the cheapest level).
Only DECISIONS' allowed tools.

usage: python3 tools/play/run_catalog_rewards_check.py
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import GUI, Session, Checks, script  # noqa: E402

SHIP1 = """
local Ships = require(game:GetService("ReplicatedStorage").Shared.logic.Ships)
local d = shared.ppRewards.data
return Ships.state(d.ships.ship_1, workspace:GetServerTimeNow() - 0.25)
"""
PRICE = """
local RS = game:GetService("ReplicatedStorage")
local Shipyard = require(RS.Shared.logic.Shipyard)
local config = require(RS.Shared.data.config)
local d = shared.ppRewards.data
local class = d.ships.ship_1.class
local cargo = Shipyard.upgradePrice(d, class, "cargo", config)
local speed = Shipyard.upgradePrice(d, class, "speed", config)
return string.format("%d|%d|%d", math.min(cargo, speed), if speed < cargo then 1 else 0, d.coins)
"""
GOAL = """
local bar = game:GetService("Players").LocalPlayer.PlayerGui.Hud:FindFirstChild("GoalBar")
local text = bar and bar:FindFirstChild("Text", true)
local value = bar and bar:FindFirstChild("Value", true)
return (text and text.Text or "") .. "|" .. (value and value.Text or "")
"""
SCRIPT_STATE = """
local RS = game:GetService("ReplicatedStorage")
local Onboarding = require(RS.Shared.logic.Onboarding)
local config = require(RS.Shared.data.config)
local items = require(RS.Shared.data.items)
local d = shared.ppRewards.data
local goal = Onboarding.goal(d, config, items, { now = workspace:GetServerTimeNow() })
return string.format("%d|%s|%s", d.flags.onboardingStep, goal and goal.id or "none",
\ttostring(goal and goal.action and goal.action.kind))
"""
BOSS = """
local d = shared.ppRewards.data
return tostring(d.bosses.trading_flagship) .. "|" .. math.floor(d.stats.playSeconds)
"""


def main():
    with Session() as s:
        step = s.scenario(script("catalog_rewards_check.lua"), sea=1, since=0, count=0, variants="normal")
        checks = Checks()

        def give(sea, count, variants):
            found, total, listed = step("rows", sea=sea, count=count, variants=variants).strip().split("|")
            ids = [x for x in listed.split(",") if x]
            if ids:
                calls = " ".join(
                    f'r.DevRemotes.Dev_GrantItem:FireServer("{x.split(".")[0]}", "{x.split(".")[1]}") task.wait(0.05)'
                    for x in ids)
                s.fire(calls)
                time.sleep(2)
            return int(found), int(total)

        def state():
            coins, keys, rewards, cosmetics = step("state").strip().split("|")
            return int(coins), keys, rewards, cosmetics

        s.restart(stop_settle=5, start_settle=11)
        step("start")
        time.sleep(2)
        # 1. Sea 1 to 6 of 21, then 7.
        found, total = give(1, 0, "normal")
        need = 6 - found
        if need > 0:
            give(1, need, "normal")
        found, total = give(1, 0, "normal")
        _, keys, _, _ = state()
        checks.check("sea 1 at 6 of 21: nothing yet", found == 6 and "catalog_s1_30" not in keys, f"{found} of {total}; keys {keys or 'none'}")
        since = float(step("start").strip())
        time.sleep(1.5)
        coins0, _, _, _ = state()
        give(1, 1, "normal")
        time.sleep(3)
        coins1, keys, rewards, _ = state()
        timeline = step("timeline", since=since)
        checks.check("one more row: 30%, 50 coins, the key", "catalog_s1_30" in keys and "s1 30% 50" in rewards,
              f"keys {keys}; rewards {rewards}; coins {coins1 - coins0:+d}")
        checks.check("the card «Каталог: Тихая бухта · 30%»", "card=Каталог: Тихая бухта · 30%" in timeline,
              timeline.replace("\n", "; ")[:200])

        # 2. Sea 7 one short of 30%, then a chest with an egg.
        found, total = give(7, 0, "normal")
        target = -(-30 * total // 100) - 1
        if target - found > 0:
            give(7, target - found, "normal")
        found, _ = give(7, 0, "normal")
        coins_7, delay_7 = "", "--"
        order_ok, order_text, tries = False, "no egg in a chest", 0
        for tries in range(1, 8):
            since = float(step("start").strip())
            s.fire('r.DevRemotes.Dev_ForceEvent:FireServer("gold_chest")')
            deadline = time.monotonic() + 150
            while time.monotonic() < deadline:
                state_now = s.client(SHIP1).strip()
                if state_now == "Idle":
                    s.fire('r.Remotes.Voyage_Send:FireServer("ship_1")')
                elif state_now == "Ready":
                    s.fire('r.Remotes.Voyage_Claim:FireServer("ship_1")')
                    break
                time.sleep(3)
            s.pass_egg_cards(25)
            timeline = step("timeline", since=since)
            if "event egg" in timeline:
                _, keys, _, _ = state()
                lines = timeline.split("\n")
                def first(text):
                    return next((i for i, x in enumerate(lines) if text in x), None)
                chest = next((i for i, x in enumerate(lines) if "card=" in x and "card=-" not in x and "Каталог" not in x), None)
                egg_on, egg_off = first("egg=true"), None
                if egg_on is not None:
                    egg_off = next((i for i in range(egg_on, len(lines)) if "egg=false" in lines[i]), None)
                book = first("card=Каталог: Ледяное море · 30%")
                order_text = timeline.replace("\n", "; ")[:300]
                if book is not None:
                    # The book's card may open in the very sample the egg's
                    # window closes (the queue waits for the ceremony).
                    order_ok = chest is not None and egg_on is not None and egg_off is not None and chest < egg_on < egg_off <= book
                    # The time from the find's event to the reward's.
                    egg_at = next((float(x.split()[0]) for x in lines if x.endswith("event egg")), None)
                    reward_at = next((float(x.split()[0]) for x in lines if x.endswith("event catalog_reward")), None)
                    if egg_at is not None and reward_at is not None:
                        delay_7 = f"{reward_at - egg_at:.1f} s"
                    _, _, rewards_7, _ = state()
                    coins_7 = next((r for r in rewards_7.split(";") if r.startswith("s7 30% ")), "")
                    break
        checks.check("a gold chest's egg brings sea 7's 30%: chest card -> ceremony -> the book's card", order_ok,
              f"tries {tries}; {order_text}")
        checks.check("sea 7's 30% pays the cap: 14 500 978 (half the expected eggs' cost, not 5% of gate 8)",
              coins_7 == "s7 30% 14500978", f"«{coins_7}»; from the find's event to the reward's: {delay_7}")

        # 3. Sea 4 one short of 30%, then the first win over its boss.
        found, total = give(4, 0, "normal")
        target = -(-30 * total // 100) - 1
        if target - found > 0:
            give(4, target - found, "normal")
        waited = 0
        while waited < 900:
            status, play = s.client(BOSS).strip().split("|")
            if status == "available":
                break
            time.sleep(10)
            waited += 10
        since = float(step("start").strip())
        s.fire('r.Remotes.Boss_Fight:FireServer("trading_flagship")')
        s.pass_egg_cards(25)
        time.sleep(5)
        timeline = step("timeline", since=since)
        lines = timeline.split("\n")
        fight = next((i for i, x in enumerate(lines) if "event boss_fight" in x), None)
        chest = next((i for i, x in enumerate(lines) if "card=" in x and "card=-" not in x and "Каталог" not in x), None)
        book = next((i for i, x in enumerate(lines) if "card=Каталог: Острова пряностей · 30%" in x), None)
        checks.check("the first win over sea 4's boss brings its 30%: fight -> the boss's chest -> the book's card",
              fight is not None and chest is not None and book is not None and fight < chest < book,
              f"boss {status} after {waited} s; {timeline.replace(chr(10), '; ')[:300]}")

        # 4. Seas 1 and 2 to 100%.
        for sea in (1, 2):
            found, total = give(sea, 0, "normal")
            if total - found > 0:
                give(sea, total - found, "normal")
        time.sleep(4)
        _, keys, rewards, cosmetics = state()
        world = step("world")
        checks.check("seas 1-2 at 100%: every threshold paid, the cosmetics",
              all(f"catalog_s{n}_{p}" in keys for n in (1, 2) for p in (30, 50, 75, 100))
              and all(f"{kind}:{n}" in cosmetics for kind in ("flags", "titles", "figureheads") for n in (1, 2)),
              f"cosmetics {cosmetics}")
        checks.check("on the ships: the flag and figurehead of sea 2 (the furthest); the title", "flag sea 2" in world
              and "figurehead sea 2, visible true" in world and "title «Знаток Банановых островов» 18 px" in world,
              world.replace("\n", "; "))
        coins_end, keys_end, _, _ = state()
        # 5. Play again: a fresh Play on the same profile.
        s.restart(stop_settle=5, start_settle=11, wait=False)
        step("start")
        time.sleep(4)
        _, keys2, rewards2, _ = state()
        world = step("world")
        checks.check("Play again: nothing paid twice; the flag and figurehead still on",
              rewards2 == "" and keys2 == keys_end and "flag sea 2" in world and "figurehead sea 2" in world,
              f"rewards this session: {rewards2 or 'none'}; {world.replace(chr(10), '; ')[:200]}")
        # A profile rebuilt after a reset (run_autosend_check.py) has not
        # played the first minutes' script: its goals come first. Each one
        # by its own button (the board at the shipyard), to step 10.
        for _ in range(240):
            onboarding, goal_id, kind = s.client(SCRIPT_STATE).strip().split("|")
            if int(onboarding) >= 10:
                break
            if goal_id in ("buy_board", "save_for_board"):
                s.fire('r.DevRemotes.Dev_GrantCoins:FireServer(1000) task.wait(0.5) '
                       'r.Remotes.Shipyard_Buy:FireServer("plank_pine")')
            elif kind not in ("nil", "open_shop"):
                s.click(f"{GUI}.Hud.GoalBar.Action")
            elif int(onboarding) == 9:
                s.fire('for _ = 1, 3 do r.DevRemotes.Dev_GrantItem:FireServer("cannon_bronze", "normal") end')
            time.sleep(3)
        print(f"onboarding: {s.client(SCRIPT_STATE).strip()}")
        # The goal bar to the next threshold of sea 7 (30% paid): coins under
        # the cheapest level, levels bought down to it.
        for _ in range(150):
            price, speed, coins = s.client(PRICE).strip().split("|")
            if int(coins) < int(price):
                break
            s.fire(f'r.Remotes.Ship_Upgrade:FireServer("ship_1", "{"speed" if speed == "1" else "cargo"}")')
            time.sleep(0.4)
        time.sleep(2)
        text, value = s.client(GOAL).strip().split("|")
        checks.check("the goal bar after sea 7: «Каталог: Ледяное море N%», the bar to the next threshold (50%: 25 rows)",
              text.startswith("Каталог: Ледяное море") and value.endswith("/ 25"), f"«{text}» «{value}»")
        checks.report()


if __name__ == "__main__":
    main()
