local Testkit = require("./testkit")
local Onboarding = require("../src/shared/logic/Onboarding")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local config = require("../src/shared/data/config")
local items = require("../src/shared/data/items")

local t = Testkit.new("Onboarding")

local NOW = 1_800_000_000

local function names(reached): string
	local list = {}
	for _, entry in reached do
		table.insert(list, `{entry.step}:{entry.name}`)
	end
	return table.concat(list, ",")
end

local function goalOf(data, view)
	return Onboarding.goal(data, config, items, view or { now = NOW })
end

t:test("a new player reaches step 1 and is told to send the boat, arrow at the pier", function()
	local data = ProfileSchema.template()
	Testkit.expectEqual(names(Onboarding.advance(data, items)), "1:spawned")
	local goal = goalOf(data)
	Testkit.expectEqual(goal.id, "send")
	Testkit.expectEqual(goal.arrow, "Dock1")
	Testkit.expectEqual(goal.action.kind, "send")
end)

t:test("each step is reached once", function()
	local data = ProfileSchema.template()
	Onboarding.advance(data, items)
	Testkit.expectEqual(#Onboarding.advance(data, items), 0)
end)

t:test("steps done out of order are logged in order once the earlier ones happen", function()
	local data = ProfileSchema.template()
	data.stats.merges = 1 -- step 10 early
	data.stats.voyages = 1
	Testkit.expectEqual(names(Onboarding.advance(data, items)), "1:spawned,2:first_voyage_sent")
	data.stats.sales = 1
	data.shipyard.boardsBought = 1
	data.rewards.free_egg = "claimed"
	data.ships.ship_1.equipped.cannon_1 = { id = "cannon_bronze_carved", variant = "normal" }
	data.seaUnlocked = 2
	data.docks = 2
	Testkit.expectEqual(
		names(Onboarding.advance(data, items)),
		"3:first_sale,4:first_purchase,5:free_egg_opened,6:item_equipped,7:gate_2_unlocked,8:second_dock"
	)
	data.bosses.old_crab = "defeated"
	Testkit.expectEqual(names(Onboarding.advance(data, items)), "9:boss1_defeated,10:first_merge")
end)

t:test("the bought board doesn't count as equipping a find", function()
	local data = ProfileSchema.template()
	data.ships.ship_1.equipped.plank_1 = { id = "plank_pine", variant = "normal" }
	Testkit.expectTrue(not Onboarding.STEPS[6].done(data, items))
end)

t:test("goals follow the script: voyage, boards, free egg, equip, gate", function()
	local data = ProfileSchema.template()
	data.flags.onboardingStep = 1
	data.ships.ship_1.voyage = { seaId = 1, departedAt = NOW - 5, duration = 20, cargo = 28, event = "nothing" }
	Testkit.expectEqual(goalOf(data).id, "at_sea")
	Testkit.expectEqual(goalOf(data).secondsLeft, 15)
	Testkit.expectEqual(goalOf(data, { now = NOW + 15 }).id, "claim")

	data.ships.ship_1.voyage = nil
	data.flags.onboardingStep = 3
	data.coins = config.shipyard.goods.plank_pine.price
	local board = goalOf(data)
	Testkit.expectEqual(board.id, "buy_board")
	Testkit.expectEqual(board.arrow, "Shipyard")
	data.coins = 0
	Testkit.expectEqual(goalOf(data).id, "save_for_board")

	data.flags.onboardingStep = 4
	data.shipyard.boardsBought = 1
	data.rewards.free_egg = "ready"
	Testkit.expectEqual(goalOf(data).id, "free_egg")
	data.rewards.free_egg = "claimed"
	data.inventory.cannon_bronze_carved = { normal = 1, gold = 0, rainbow = 0 }
	local equip = goalOf(data)
	Testkit.expectEqual(equip.id, "equip")
	Testkit.expectEqual(equip.action.args[3], "cannon_bronze_carved")

	data.flags.onboardingStep = 6
	data.coins = 999
	local gate = goalOf(data)
	Testkit.expectEqual(gate.id, "gate")
	Testkit.expectEqual(gate.action, nil)
	data.coins = 1000
	Testkit.expectEqual(goalOf(data).action.kind, "gate")
end)

t:test("goals after the gate: dock countdown, crab, merge, then gate / pity", function()
	local data = ProfileSchema.template()
	data.flags.onboardingStep = 7
	data.seaUnlocked = 2
	data.stats.playSeconds = 200
	local dock = goalOf(data, { now = NOW, dockReadyAt = NOW + 40 })
	Testkit.expectEqual(dock.id, "dock_building")
	Testkit.expectEqual(dock.secondsLeft, 40)

	data.flags.onboardingStep = 8
	data.docks = 2
	data.bosses.old_crab = "available"
	local boss = goalOf(data)
	Testkit.expectEqual(boss.id, "boss")
	Testkit.expectEqual(boss.arrow, "BossSpot")

	data.flags.onboardingStep = 9
	data.bosses.old_crab = "defeated"
	data.ships.ship_1.equipped.plank_1 = { id = "plank_pine", variant = "normal" }
	data.inventory.plank_pine = { normal = 2, gold = 0, rainbow = 0 }
	local merge = goalOf(data)
	Testkit.expectEqual(merge.id, "merge")
	Testkit.expectEqual(merge.action.args[1], "plank_pine")

	data.flags.onboardingStep = 10
	data.inventory.plank_pine.normal = 0
	data.coins = 5000
	Testkit.expectEqual(goalOf(data).id, "gate")
	data.pity.egg_s1_basic = 400
	Testkit.expectEqual(goalOf(data).id, "pity", "pity 400/459 beats gate 5K/10K")
end)

return t
