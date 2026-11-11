#!/usr/bin/env python3
"""Play check through Studio's MCP, stage 3 commit H: the book's section
rewards on the Studio profile at sea 7 (tools/play/catalog_rewards_check.lua
on the client; rows given by the Studio-only Dev_GrantItem):
  1. sea 1's section to 18 of 74 -- nothing; one row more -- 25%, 50 coins,
     the card «Каталог: Тихая бухта · 25%»;
  2. sea 7's section one row short of 25% (gold and rainbow rows), then a
     voyage with a forced gold chest until it brings an egg whose find is a
     new row: the chest card, the egg's ceremony, then the book's card;
  3. sea 4's section one row short (gold and rainbow rows), then the first
     win over its boss (it opens 24 min of play after gate 4; the runner
     waits): the fight, the boss's chest, then the book's card;
  4. seas 1 and 2 to 100%: the flag of sea 1 and the figurehead of sea 2 on
     the ships, the title «Знаток Банановых островов» over the head;
  5. Play again: nothing paid twice, the flag and figurehead still on;
     the goal bar to the next threshold (coins under the cheapest level).
Only DECISIONS' allowed tools.

usage: python3 tools/play/run_catalog_rewards_check.py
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
EGG_CARD = """
local overlay = game:GetService("Players").LocalPlayer.PlayerGui:FindFirstChild("Overlay")
local card = overlay and overlay:FindFirstChild("EggWindow", true) and overlay.EggWindow:FindFirstChild("Card", true)
return tostring(card ~= nil and card.Visible)
"""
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
BOSS = """
local d = shared.ppRewards.data
return tostring(d.bosses.trading_flagship) .. "|" .. math.floor(d.stats.playSeconds)
"""


def main():
    s = Session()
    with open(os.path.join(HERE, "catalog_rewards_check.lua"), encoding="utf-8") as f:
        source = f.read()
    rows = []

    def step(name, sea=1, since=0, count=0, variants="normal"):
        code = (source.replace("%STEP%", name).replace("%SEA%", str(sea)).replace("%SINCE%", str(since))
                .replace("%COUNT%", str(count)).replace("%VARIANTS%", variants))
        return s.client(code)

    def fire(code):
        return s.client(f'local r = game:GetService("ReplicatedStorage") {code} return "ok"')

    def click(path):
        s.call("user_mouse_input", {"datamodel_type": "Client", "actions": [
            {"action": "moveTo", "instance_path": path},
            {"action": "mouseButtonClick", "mouse_button": "left"},
        ]})

    def check(label, ok, detail):
        rows.append(f"| {label} | {detail} | {'PASS' if ok else 'FAIL'} |")

    def give(sea, count, variants):
        found, total, listed = step("rows", sea=sea, count=count, variants=variants).strip().split("|")
        ids = [x for x in listed.split(",") if x]
        if ids:
            calls = " ".join(
                f'r.DevRemotes.Dev_GrantItem:FireServer("{x.split(".")[0]}", "{x.split(".")[1]}") task.wait(0.05)'
                for x in ids)
            fire(calls)
            time.sleep(2)
        return int(found), int(total)

    def state():
        coins, keys, rewards, cosmetics = step("state").strip().split("|")
        return int(coins), keys, rewards, cosmetics

    def dismiss_away():
        for _ in range(5):
            if s.client(AWAY_OPEN).strip() != "true":
                break
            click(f"{GUI}.Windows.AwayWindow.Content.ClaimAll")
            time.sleep(2)

    def pass_egg_cards(seconds):
        end = time.monotonic() + seconds
        while time.monotonic() < end:
            if s.client(EGG_CARD).strip() == "true":
                time.sleep(1.5)
                click(f"{GUI}.Overlay.EggWindow.Content.Card.Ok")
            time.sleep(0.5)

    try:
        s.wait_studio()
        if s.playing():
            s.stop_play()
            time.sleep(5)
        s.start_play()
        time.sleep(11)
        dismiss_away()
        step("start")
        time.sleep(2)
        # 1. Sea 1 to 18 of 74, then 19.
        found, total = give(1, 0, "normal")
        need = 18 - found
        if need > 0:
            give(1, need, "normal")
        found, total = give(1, 0, "normal")
        _, keys, _, _ = state()
        check("sea 1 at 18 of 74: nothing yet", found == 18 and "catalog_s1_25" not in keys, f"{found} of {total}; keys {keys or 'none'}")
        since = float(step("start").strip())
        time.sleep(1.5)
        coins0, _, _, _ = state()
        give(1, 1, "normal")
        time.sleep(3)
        coins1, keys, rewards, _ = state()
        timeline = step("timeline", since=since)
        check("one more row: 25%, 50 coins, the key", "catalog_s1_25" in keys and "s1 25% 50" in rewards,
              f"keys {keys}; rewards {rewards}; coins {coins1 - coins0:+d}")
        check("the card «Каталог: Тихая бухта · 25%»", "card=Каталог: Тихая бухта · 25%" in timeline,
              timeline.replace("\n", "; ")[:200])

        # 2. Sea 7 one short of 25%, then a chest with an egg.
        found, total = give(7, 0, "gold rainbow")
        target = -(-25 * total // 100) - 1
        if target - found > 0:
            give(7, target - found, "gold rainbow")
        found, _ = give(7, 0, "gold rainbow")
        order_ok, order_text, tries = False, "no egg in a chest", 0
        for tries in range(1, 8):
            since = float(step("start").strip())
            fire('r.DevRemotes.Dev_ForceEvent:FireServer("gold_chest")')
            deadline = time.monotonic() + 150
            while time.monotonic() < deadline:
                state_now = s.client(SHIP1).strip()
                if state_now == "Idle":
                    fire('r.Remotes.Voyage_Send:FireServer("ship_1")')
                elif state_now == "Ready":
                    fire('r.Remotes.Voyage_Claim:FireServer("ship_1")')
                    break
                time.sleep(3)
            pass_egg_cards(25)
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
                book = first("card=Каталог: Ледяное море · 25%")
                order_text = timeline.replace("\n", "; ")[:300]
                if book is not None:
                    order_ok = chest is not None and egg_on is not None and egg_off is not None and chest < egg_on < egg_off < book
                    break
        check("a gold chest's egg brings sea 7's 25%: chest card -> ceremony -> the book's card", order_ok,
              f"tries {tries}; {order_text}")

        # 3. Sea 4 one short, then the first win over its boss.
        found, total = give(4, 0, "gold rainbow")
        target = -(-25 * total // 100) - 1
        if target - found > 0:
            give(4, target - found, "gold rainbow")
        waited = 0
        while waited < 900:
            status, play = s.client(BOSS).strip().split("|")
            if status == "available":
                break
            time.sleep(10)
            waited += 10
        since = float(step("start").strip())
        fire('r.Remotes.Boss_Fight:FireServer("trading_flagship")')
        pass_egg_cards(25)
        time.sleep(5)
        timeline = step("timeline", since=since)
        lines = timeline.split("\n")
        fight = next((i for i, x in enumerate(lines) if "event boss_fight" in x), None)
        chest = next((i for i, x in enumerate(lines) if "card=" in x and "card=-" not in x and "Каталог" not in x), None)
        book = next((i for i, x in enumerate(lines) if "card=Каталог: Острова пряностей · 25%" in x), None)
        check("the first win over sea 4's boss brings its 25%: fight -> the boss's chest -> the book's card",
              fight is not None and chest is not None and book is not None and fight < chest < book,
              f"boss {status} after {waited} s; {timeline.replace(chr(10), '; ')[:300]}")

        # 4. Seas 1 and 2 to 100%.
        for sea in (1, 2):
            found, total = give(sea, 0, "normal gold rainbow")
            if total - found > 0:
                give(sea, total - found, "normal gold rainbow")
        time.sleep(4)
        _, keys, rewards, cosmetics = state()
        world = step("world")
        check("seas 1-2 at 100%: every threshold paid, the cosmetics",
              all(f"catalog_s{n}_{p}" in keys for n in (1, 2) for p in (25, 50, 75, 100))
              and "flags:1" in cosmetics and "figureheads:2" in cosmetics and "titles:2" in cosmetics,
              f"cosmetics {cosmetics}")
        check("on the ships: the flag of sea 1, the figurehead of sea 2; the title", "flag sea 1" in world
              and "figurehead sea 2, visible true" in world and "title «Знаток Банановых островов» 18 px" in world,
              world.replace("\n", "; "))
        coins_end, keys_end, _, _ = state()
    finally:
        try:
            s.stop_play()
        except Exception:
            pass
    try:
        time.sleep(5)
        s.start_play()
        time.sleep(11)
        dismiss_away()
        step("start")
        time.sleep(4)
        _, keys2, rewards2, _ = state()
        world = step("world")
        check("Play again: nothing paid twice; the flag and figurehead still on",
              rewards2 == "" and keys2 == keys_end and "flag sea 1" in world and "figurehead sea 2" in world,
              f"rewards this session: {rewards2 or 'none'}; {world.replace(chr(10), '; ')[:200]}")
        # The goal bar to the next threshold of sea 7 (25% paid): coins under
        # the cheapest level, levels bought down to it.
        for _ in range(150):
            price, speed, coins = s.client(PRICE).strip().split("|")
            if int(coins) < int(price):
                break
            fire(f'r.Remotes.Ship_Upgrade:FireServer("ship_1", "{"speed" if speed == "1" else "cargo"}")')
            time.sleep(0.4)
        time.sleep(2)
        text, value = s.client(GOAL).strip().split("|")
        check("the goal bar after sea 7: «Каталог: Ледяное море N%», the bar to the next threshold (50%: 90 rows)",
              text.startswith("Каталог: Ледяное море") and value.endswith("/ 90"), f"«{text}» «{value}»")
    finally:
        try:
            s.stop_play()
        finally:
            s.close()
    print("| Check | Detail | OK |")
    print("| --- | --- | --- |")
    for row in rows:
        print(row)


if __name__ == "__main__":
    main()
