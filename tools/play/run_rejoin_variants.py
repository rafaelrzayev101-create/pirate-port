#!/usr/bin/env python3
"""The rejoin variants of the stage 2 Play checks (plan, «Проверки в Play», Б),
through Studio's built-in MCP, one after another on one new player:

  1. Stop right after the first claim, before the automatic first sale:
     after Play the sale happens once (sales = 1, coins = one sale).
  2. Rejoin between gate 2 and 4:00 of play: the dock build goes on, the
     second boat appears once.
  3. Rejoin after the crab and the scripted chest: the crab does not come
     back, the chest and the free egg are not given again.
  4. Away for 11 minutes with chests on both boats: the "Корабли
     вернулись" window, "Забрать всё" shows both chest cards, one at a time,
     never under an egg ceremony.

The newcomer is tools/play/ftue_driver.lua; this script stops and starts
Play, reads the profile (full sync via the Studio-only Dev_Resync), presses
"Отлично" on egg cards like a player and prints PASS / FAIL lines.

usage: python3 tools/play/run_rejoin_variants.py [--shots DIR] [--only 1,2,3,4]
"""
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from mcp_session import Session  # noqa: E402

DRIVER = open(os.path.join(HERE, "ftue_driver.lua"), encoding="utf-8").read()
RESUME = DRIVER.replace("local RESET = true\n", "local RESET = false\n", 1)
assert RESUME != DRIVER

# Listener for the profile and the events of this Play (after a restart).
LISTEN = """
shared.ppRejoin = shared.ppRejoin or {}
local r = shared.ppRejoin
if r.connection then r.connection:Disconnect() end
r.data, r.full, r.events = nil, false, {}
r.connection = game:GetService("ReplicatedStorage"):WaitForChild("Remotes"):WaitForChild("State_Sync").OnClientEvent:Connect(function(payload)
	if payload.full or r.data == nil then r.data = {} end
	if payload.full then r.full = true end
	for k, v in payload.changed do r.data[k] = v end
	for _, e in payload.events do table.insert(r.events, tostring(e.kind)) end
end)
game:GetService("ReplicatedStorage"):WaitForChild("DevRemotes"):WaitForChild("Dev_Resync"):FireServer()
return "listening"
"""

# The profile copy of this Play: the driver's or the listener's.
DATA = "(shared.ppDriver and shared.ppDriver.data) or (shared.ppRejoin and shared.ppRejoin.full and shared.ppRejoin.data) or nil"

FACTS = """
local d = %s
if not d then return "no data" end
local key = require(game:GetService("ReplicatedStorage").Shared.data.config).ftue.quietEvents.scriptedChest.key
local fish = d.warehouse.fish
local inv = {}
for id, c in d.inventory do table.insert(inv, id .. "=" .. c.normal .. "/" .. c.gold .. "/" .. c.rainbow) end
table.sort(inv)
local ships = {}
for id, ship in d.ships do table.insert(ships, id .. (ship.voyage and ":sea" or ":idle")) end
table.sort(ships)
return table.concat({
	"play=" .. d.stats.playSeconds, "coins=" .. d.coins, "sales=" .. d.stats.sales,
	"fish=" .. (fish and fish.units + fish.goldUnits + fish.rainbowUnits or 0),
	"sea=" .. d.seaUnlocked, "docks=" .. d.docks, "ships=" .. table.concat(ships, ","),
	"crab=" .. tostring(d.bosses.old_crab), "freeEgg=" .. tostring(d.rewards.free_egg),
	"scripted=" .. tostring(d.rewards[key]), "inv=" .. table.concat(inv, ","),
}, "\\n")
""" % DATA

# What one automatic first sale of the current stock pays, by the game's
# own sale function on a copy of the profile.
EXPECTED_FIRST_SALE = """
local RS = game:GetService("ReplicatedStorage")
local config = require(RS.Shared.data.config)
local Warehouse = require(RS.Shared.logic.Warehouse)
local ProfileSchema = require(RS.Shared.logic.ProfileSchema)
local copy = ProfileSchema.deepCopy(%s)
local ok = Warehouse.sellOnMarket(copy, 0, "fish", "all", os.time(), config)
return ok and tostring(copy.coins) or "no sale"
""" % DATA

EGG_CARD = """
local o = game:GetService("Players").LocalPlayer.PlayerGui:FindFirstChild("Overlay")
local card = o and o:FindFirstChild("Card", true)
return tostring(card ~= nil and card.Visible and o.EggWindow.Visible)
"""

BOATS = """
for _, plot in workspace.Port.Plots:GetChildren() do
	if plot:GetAttribute("OwnerUserId") == game:GetService("Players"):GetPlayers()[1].UserId then
		local boats = plot:FindFirstChild("Boats", true)
		local names = {}
		for _, b in boats:GetChildren() do table.insert(names, b.Name) end
		table.sort(names)
		return table.concat(names, ",")
	end
end
return "no plot"
"""

# Before leaving for 11 minutes: sell, unload, then both boats out with a
# silver chest each (the Studio panel's "След. рейс", one departure each).
TWO_CHESTS = """
local RS = game:GetService("ReplicatedStorage")
local Remotes, Dev = RS:WaitForChild("Remotes"), RS:WaitForChild("DevRemotes")
local config = require(RS.Shared.data.config)
local Ships = require(RS.Shared.logic.Ships)
local function data() return %s end
if shared.ppDriver then shared.ppDriver.stop = true end
for _ = 1, 10 do
	local d = data()
	for _, sea in config.seas do
		local e = d.warehouse[sea.resourceId]
		if e and e.units + e.goldUnits + e.rainbowUnits > 0 then Remotes.Warehouse_Sell:FireServer(sea.resourceId, "all") end
	end
	task.wait(1.2)
	local now, busy = workspace:GetServerTimeNow() - 0.25, false
	for id, ship in data().ships do
		local state = Ships.state(ship, now)
		if state == "Ready" then Remotes.Voyage_Claim:FireServer(id) end
		if state ~= "Idle" then busy = true end
	end
	task.wait(1.2)
	if not busy then break end
end
local sent = {}
for _, id in { "ship_1", "ship_2" } do
	local ship = data().ships[id]
	if ship and ship.voyage == nil then
		Dev.Dev_ForceEvent:FireServer("silver_chest")
		task.wait(0.5)
		Remotes.Voyage_Send:FireServer(id)
		task.wait(1)
		table.insert(sent, id)
	end
end
return "sent with a silver chest: " .. table.concat(sent, ",")
""" % DATA

TIMELINE_STEP = """
local gui = game:GetService("Players").LocalPlayer.PlayerGui
local o = gui.Overlay
local chest = o:FindFirstChild("ChestReveal", true)
local egg = o.EggWindow
local away = gui.Windows:FindFirstChild("AwayWindow")
return (chest.Visible and "C" or "-") .. (egg.Visible and "E" or "-") .. (away.Visible and "A" or "-") .. (o.EggWindow.Content.Card.Visible and "K" or "-")
"""


def parse(text):
    return dict(line.split("=", 1) for line in text.splitlines() if "=" in line)


class Run:
    def __init__(self, s, shots):
        self.s, self.shots, self.results = s, shots, []

    def check(self, name, ok, detail=""):
        self.results.append((name, ok))
        print(("PASS " if ok else "FAIL ") + name + (f" ({detail})" if detail else ""), flush=True)

    def facts(self):
        for _ in range(60):
            text = self.s.client(FACTS)
            if text != "no data":
                return parse(text)
            time.sleep(0.5)
        raise SystemExit("no profile copy in this Play")

    def press_ok(self):
        if self.s.client(EGG_CARD) == "true":
            self.s.call("user_mouse_input", {"datamodel_type": "Client", "actions": [
                {"action": "moveTo", "instance_path": "LocalPlayer.PlayerGui.Overlay.EggWindow.Content.Card.Ok"},
                {"action": "mouseButtonClick", "mouse_button": "left"},
            ]})

    def wait_for(self, condition, seconds, label):
        deadline = time.monotonic() + seconds
        while time.monotonic() < deadline:
            self.press_ok()
            f = self.facts()
            if condition(f):
                return f
            time.sleep(1)
        raise SystemExit(f"timed out waiting for {label}")

    def wait_profile(self):
        """After Play: listen and ask for full syncs until the profile is
        loaded (a reset or a resync before that is ignored by the server)."""
        print(self.s.client(LISTEN), flush=True)
        for _ in range(40):
            time.sleep(1)
            if self.s.client("return tostring(shared.ppRejoin.full)") == "true":
                return
            self.s.client("game:GetService('ReplicatedStorage').DevRemotes.Dev_Resync:FireServer() return ''")
        raise SystemExit("the profile did not load")

    def rejoin(self, away=0.0):
        self.s.stop_play()
        if away:
            time.sleep(away)
        self.s.start_play()
        self.wait_profile()


def main():
    shots = sys.argv[sys.argv.index("--shots") + 1] if "--shots" in sys.argv else os.path.join(os.getcwd(), "play-shots")
    s = Session()
    run = Run(s, shots)
    try:
        s.wait_studio()
        s.stop_play()
        s.start_play()
        run.wait_profile()
        # 1. Stop right after the first claim, before the automatic sale.
        print(s.client(DRIVER), flush=True)
        run.wait_for(lambda f: f["sales"] == "0" and f["coins"] == "0" and int(f["play"]) < 30, 30, "the new player")
        for _ in range(240):
            if s.client("return tostring((shared.ppDriver.lastUnloadAt or 0) > 0)") == "true":
                break
            time.sleep(0.25)
        before = run.facts()
        expected = s.client(EXPECTED_FIRST_SALE)
        run.rejoin()
        print(f"1. before: coins {before['coins']}, sales {before['sales']}, fish {before['fish']}; one sale pays {expected}", flush=True)
        after = run.wait_for(lambda f: f["sales"] != "0", 20, "the owed first sale")
        time.sleep(3)
        after = run.facts()
        run.check("1. first sale owed at Stop happens once on join", after["sales"] == "1" and after["fish"] == "0", f"sales {after['sales']}, fish {after['fish']}")
        run.check("1. coins are one sale, not two", before["sales"] == "0" and after["coins"] == expected, f"coins {after['coins']} vs {expected}")

        # 2. Rejoin between gate 2 and 4:00.
        print(s.client(RESUME), flush=True)
        f = run.wait_for(lambda f: f["sea"] == "2", 300, "gate 2")
        if int(f["play"]) >= 235:
            print(f"2. gate 2 came at play {f['play']}: too late to leave before 4:00", flush=True)
        run.rejoin()
        print(s.client(RESUME), flush=True)
        f = run.wait_for(lambda f: int(f["play"]) >= 250, 200, "4:10 of play")
        boats = s.call("execute_luau", {"datamodel_type": "Server", "code": BOATS})
        run.check("2. after a rejoin before 4:00 the second dock is built", f["docks"] == "2", f"docks {f['docks']}")
        run.check("2. the second boat appears once", f["ships"].count("ship_2") == 1 and boats == "ship_1,ship_2", f"ships {f['ships']}; boats {boats}")

        # 3. Rejoin after the crab and the scripted chest.
        f = run.wait_for(lambda f: f["scripted"] == "claimed" and f["crab"] == "defeated", 420, "the scripted chest")
        time.sleep(12)  # the chest card and an egg from it, if any
        run.press_ok()
        s.client("shared.ppDriver.stop = true return 'driver stopped'")
        before = run.facts()
        run.rejoin()
        time.sleep(20)
        run.press_ok()
        after = run.facts()
        events = s.client("return table.concat(shared.ppRejoin.events, ',')")
        run.check("3. the crab stays beaten", after["crab"] == "defeated", after["crab"])
        run.check("3. the free egg and the scripted chest stay claimed", after["freeEgg"] == "claimed" and after["scripted"] == "claimed", f"{after['freeEgg']}, {after['scripted']}")
        run.check("3. nothing is given again (coins, inventory, no boss/chest/egg events)",
                  after["coins"] == before["coins"] and after["inv"] == before["inv"]
                  and not any(e in events.split(",") for e in ("boss_available", "chest", "egg")),
                  f"coins {before['coins']} -> {after['coins']}; events [{events}]")

        # 4. Away for 11 minutes with a chest on each boat.
        print(s.client(TWO_CHESTS), flush=True)
        run.rejoin(away=11 * 60 + 70)
        for _ in range(80):
            if "A" in s.client(TIMELINE_STEP):
                break
            time.sleep(0.25)
        state = s.client(TIMELINE_STEP)
        run.check("4. the 'Корабли вернулись' window opens after 11 minutes away", "A" in state, state)
        print("capture:", s.capture(shots, "away-window"), flush=True)
        s.call("user_mouse_input", {"datamodel_type": "Client", "actions": [
            {"action": "moveTo", "instance_path": "LocalPlayer.PlayerGui.Windows.AwayWindow.Content.ClaimAll"},
            {"action": "mouseButtonClick", "mouse_button": "left"},
        ]})
        timeline, shown, overlap, last = [], 0, False, "-"
        deadline = time.monotonic() + 60
        while time.monotonic() < deadline:
            step = s.client(TIMELINE_STEP)
            chest_on, egg_on = step[0] == "C", step[1] == "E"
            if chest_on and last != "C":
                shown += 1
                if shown == 1:
                    print("capture:", s.capture(shots, "away-chest-1"), flush=True)
            overlap = overlap or (chest_on and egg_on)
            last = step[0]
            timeline.append(step)
            if step[3] == "K":
                run.press_ok()
            time.sleep(0.25)
        run.check("4. 'Забрать всё' shows both chest cards, one after the other", shown == 2, f"{shown} card(s)")
        run.check("4. a chest card is never on screen together with an egg ceremony", not overlap, "")
        print("timeline (chest/egg/away/card):", " ".join(timeline[::4]), flush=True)
        print("== console", flush=True)
        print(s.call("get_console_output"), flush=True)
    finally:
        s.close()
    failed = [r for r in run.results if not r[1]]
    print(f"{len(run.results) - len(failed)} passed, {len(failed)} failed")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
