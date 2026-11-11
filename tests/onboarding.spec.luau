local Testkit = require("./testkit")
local Onboarding = require("../src/shared/logic/Onboarding")
local Catalog = require("../src/shared/logic/Catalog")
local Items = require("../src/shared/logic/Items")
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

-- The rebuild goals (stage 3 plan, part 1, decision 4).
local function seaThree(coins: number)
	local data = ProfileSchema.template()
	data.flags.onboardingStep = 10
	data.seaUnlocked = 3
	data.docks = 2
	data.ships.ship_2 = { class = "boat", equipped = {}, crew = {} }
	data.coins = coins
	return data
end

t:test("sea 3 with 2 000 coins and the boats docked: rebuild, arrow at the shipyard", function()
	local goal = goalOf(seaThree(2000))
	Testkit.expectEqual(goal.id, "rebuild")
	Testkit.expectEqual(goal.classId, "sloop")
	Testkit.expectEqual(goal.action.kind, "open_shop")
	Testkit.expectEqual(goal.arrow, "Shipyard")
end)

t:test("sea 3 with 500 coins: save for the sloop at 0.25, ahead of gate 4 and the guarantee", function()
	local data = seaThree(500)
	data.pity.egg_s1_basic = 450
	local goal = goalOf(data)
	Testkit.expectEqual(goal.id, "save_for_rebuild")
	Testkit.expectEqual(goal.classId, "sloop")
	Testkit.expectClose(goal.progress, 0.25, 1e-12)
	Testkit.expectEqual(goal.current, 500)
	Testkit.expectEqual(goal.target, 2000)
	Testkit.expectEqual(goal.waiting, false)
end)

t:test("the coins are there but both boats are at sea: save_for_rebuild, full, waiting", function()
	local data = seaThree(3000)
	for _, ship in data.ships do
		ship.voyage = { seaId = 2, departedAt = NOW - 5, duration = 45, cargo = 63, event = "nothing" }
	end
	local goal = goalOf(data)
	Testkit.expectEqual(goal.id, "save_for_rebuild")
	Testkit.expectEqual(goal.progress, 1)
	Testkit.expectEqual(goal.waiting, true)
end)

t:test("a ready merge comes before the rebuild", function()
	local data = seaThree(2000)
	data.ships.ship_1.equipped.plank_1 = { id = "plank_pine", variant = "normal" }
	data.inventory.plank_pine = { normal = 2, gold = 0, rainbow = 0 }
	Testkit.expectEqual(goalOf(data).id, "merge")
end)

t:test("a boat back with its cargo on board stands at its dock: the rebuild, not waiting", function()
	-- Stage 3 plan, commit 5.6a: a ship back (Ready) can be rebuilt.
	local data = seaThree(3000)
	for _, ship in data.ships do
		-- Arrived (Ready), not yet unloaded.
		ship.voyage = { seaId = 2, departedAt = NOW - 100, duration = 45, cargo = 63, event = "nothing" }
	end
	local goal = goalOf(data)
	Testkit.expectEqual(goal.id, "rebuild")
	-- Both boats still at sea: waiting for one to come back.
	for _, ship in data.ships do
		ship.voyage = { seaId = 2, departedAt = NOW - 10, duration = 45, cargo = 63, event = "nothing" }
	end
	local away = goalOf(data)
	Testkit.expectEqual(away.id, "save_for_rebuild")
	Testkit.expectEqual(away.waiting, true)
end)

t:test("no rebuild goal when the new class would earn less than the levelled boat", function()
	local data = seaThree(5000)
	local cfg = table.clone(config)
	cfg.shipClasses = table.clone(config.shipClasses)
	cfg.shipClasses.sloop = table.clone(config.shipClasses.sloop)
	cfg.shipClasses.sloop.cargoFactor = 0.05 -- 84 x 0.05 x 25 = 105 coins a minute
	data.upgrades.boat = { cargo = 50, speed = 0 } -- 84 x 4 x 5 = 1 680
	local goal = Onboarding.goal(data, cfg, items, { now = NOW })
	Testkit.expectEqual(goal.id, "gate")
end)

-- Past the launch's last sea (owner's answer 5): sea 7 open, both ships
-- ships of the line, so no rebuild is on sale.
local function seaSeven(coins: number)
	local data = seaThree(coins)
	data.seaUnlocked = config.launchLastSea
	data.ships.ship_1.class = "ship_of_the_line"
	data.ships.ship_2.class = "ship_of_the_line"
	data.upgrades.ship_of_the_line = { cargo = 3, speed = 1 }
	data.pity.egg_s7_basic = 400
	return data
end

-- Sea 7's section of the book all found (commit G): then the level's saving
-- shows, not the catalog.
local function fullBook(data)
	for _, row in Catalog.rows(7, items, config) do
		Catalog.mark(data, row.itemId, row.variant)
	end
	-- Its rewards paid (commit H): no threshold left for the goal.
	for _, pct in config.catalog.rewards.thresholds do
		data.rewards[`catalog_s7_{pct}`] = "claimed"
	end
	return data
end

t:test("after sea 7: no gate, no guarantee; the cheapest level of the furthest class", function()
	local data = fullBook(seaSeven(10))
	local goal = goalOf(data)
	Testkit.expectEqual(goal.id, "level")
	Testkit.expectEqual(goal.classId, "ship_of_the_line")
	-- Speed is at level 1, cargo at 3: speed is cheaper. 10 x 1.15 x 10^6.
	Testkit.expectEqual(goal.track, "speed")
	Testkit.expectClose(goal.target, 10 * 1.15 * 1e6, 1e-6)
	Testkit.expectEqual(goal.current, 10)
	Testkit.expectEqual(goal.action, nil)
	data.coins = goal.target
	goal = goalOf(data)
	Testkit.expectEqual(goal.action.kind, "open_shop")
	Testkit.expectEqual(goal.arrow, "Shipyard")
	Testkit.expectEqual(goal.progress, 1)
end)

t:test("after sea 7: a tie goes to cargo; a mixed fleet levels its furthest class", function()
	local data = fullBook(seaSeven(0))
	data.upgrades.ship_of_the_line = { cargo = 2, speed = 2 }
	local goal = goalOf(data)
	Testkit.expectEqual(goal.track, "cargo")
	Testkit.expectClose(goal.target, 10 * 1.15 ^ 2 * 1e6, 1e-6)
	-- A galleon with no rebuild worth it (a cheap class on a copy of the
	-- config): the level goal is the ship of the line's.
	-- The galleon is ship 1, so the first ship in order isn't the answer.
	data = fullBook(seaSeven(0))
	data.ships.ship_1.class = "galleon"
	data.upgrades.galleon = { cargo = 0, speed = 0 }
	local cfg = table.clone(config)
	cfg.shipClasses = table.clone(config.shipClasses)
	cfg.shipClasses.ship_of_the_line = table.clone(config.shipClasses.ship_of_the_line)
	cfg.shipClasses.ship_of_the_line.cargoFactor = 0.01
	goal = Onboarding.goal(data, cfg, items, { now = NOW })
	Testkit.expectEqual(goal.id, "level")
	Testkit.expectEqual(goal.classId, "ship_of_the_line")
end)

t:test("after sea 7: a level the coins reach, else the catalog of sea 7 while short of 100%, else the level", function()
	local data = seaSeven(10)
	Catalog.startMarks(data, config)
	Items.add(data, "sail_s7_common", "normal")
	local goal = goalOf(data)
	Testkit.expectEqual(goal.id, "catalog")
	Testkit.expectEqual(goal.seaId, 7)
	local found, total = Catalog.progress(data, 7, items, config)
	Testkit.expectEqual(found, 1)
	Testkit.expectEqual(total, 180)
	Testkit.expectEqual(goal.current, found)
	-- To the nearest threshold not granted: 25% of 180 rows = 45 (commit H).
	Testkit.expectEqual(goal.target, 45)
	Testkit.expectClose(goal.progress, 1 / 45, 1e-12)
	-- 40 rows found: still to 45.
	for _, row in Catalog.rows(7, items, config) do
		if
			Catalog.counted(items[row.itemId], row.variant, config)
			and (Catalog.progress(data, 7, items, config)) < 40
		then
			Catalog.mark(data, row.itemId, row.variant)
		end
	end
	Testkit.expectEqual(goalOf(data).current, 40)
	Testkit.expectEqual(goalOf(data).target, 45)
	-- 25% granted: to 50%, 90 rows.
	data.rewards.catalog_s7_25 = "claimed"
	Testkit.expectEqual(goalOf(data).target, 90)
	data.rewards.catalog_s7_25 = nil
	Testkit.expectEqual(goal.action.kind, "open_catalog")
	Testkit.expectEqual(goal.action.args[1], 7)
	-- Coins for the cheapest level: the level, with «Верфь».
	data.coins = 10 * 1.15 * 1e6
	goal = goalOf(data)
	Testkit.expectEqual(goal.id, "level")
	Testkit.expectEqual(goal.action.kind, "open_shop")
	-- The section full: the level's saving again.
	data.coins = 10
	fullBook(data)
	goal = goalOf(data)
	Testkit.expectEqual(goal.id, "level")
	Testkit.expectEqual(goal.action, nil)
	-- A ready merge comes before everything.
	local merging = seaSeven(10)
	merging.ships.ship_1.equipped.plank_1 = { id = "plank_pine", variant = "normal" }
	merging.inventory.plank_pine = { normal = 2, gold = 0, rainbow = 0 }
	Testkit.expectEqual(goalOf(merging).id, "merge")
end)

t:test("after sea 7 a ready merge and the rebuild still come first", function()
	local data = seaSeven(0)
	data.ships.ship_1.equipped.plank_1 = { id = "plank_pine", variant = "normal" }
	data.inventory.plank_pine = { normal = 2, gold = 0, rainbow = 0 }
	Testkit.expectEqual(goalOf(data).id, "merge")
	data = seaSeven(2e7)
	data.ships.ship_2.class = "galleon"
	Testkit.expectEqual(goalOf(data).id, "rebuild")
end)

t:test("before sea 7 the chain still ends with the gate or the guarantee", function()
	local data = seaSeven(10)
	data.seaUnlocked = config.launchLastSea - 1
	data.ships.ship_1.class = "galleon"
	data.ships.ship_2.class = "galleon"
	-- 10 coins: the guarantee (400 of 459) is nearer than gate 7.
	Testkit.expectEqual(goalOf(data).id, "pity")
	data.coins = 9.5e7
	Testkit.expectEqual(goalOf(data).id, "gate")
end)

-- Commit E: a sea's open boss is the goal once the fleet can beat it; out
-- of reach, the gate stays the goal (the boss's bar shows the shortfall).
t:test("a sea's open boss: the goal only once the fleet is strong enough", function()
	local data = seaThree(10)
	data.ships.ship_1.class = "sloop"
	data.ships.ship_2.class = "sloop"
	data.bosses.old_crab = "defeated"
	data.bosses.monkey_king = "available"
	local short = goalOf(data)
	Testkit.expectTrue(short.id ~= "boss_sea", `short of power: {short.id}`)
	data.ships.ship_1.equipped.cannon_1 = { id = "cannon_s3_common", variant = "normal" } -- 100 >= 80
	local goal = goalOf(data)
	Testkit.expectEqual(goal.id, "boss_sea")
	Testkit.expectEqual(goal.bossId, "monkey_king")
	Testkit.expectEqual(goal.action.kind, "fight")
	Testkit.expectEqual(goal.action.args[1], "monkey_king")
	Testkit.expectEqual(goal.arrow, "BossSpot")
	-- Beaten: back to the gate or the guarantee.
	data.bosses.monkey_king = "defeated"
	Testkit.expectEqual(goalOf(data).id, short.id)
end)

return t
