local Testkit = require("./testkit")
local Validate = require("../tools/validate/Validate")

local t = Testkit.new("Content")

t:test("tools/validate finds no problems in src/shared/data", function()
	local problems = Validate.run()
	Testkit.expectEqual(#problems, 0, table.concat(problems, "; "))
end)

t:test("the validator catches a fractional fleet power at a merge tier", function()
	local items = require("../src/shared/data/items")
	local original = items.mast_spruce.power
	items.mast_spruce.power = 0.5
	local problems = Validate.run()
	items.mast_spruce.power = original
	local found = false
	for _, message in problems do
		found = found or string.find(message, "mast_spruce", 1, true) ~= nil
	end
	Testkit.expectTrue(found)
end)

t:test("the validator requires a market scope on every sea", function()
	local config = require("../src/shared/data/config")
	local original = config.seas[3].marketScope
	-- A table with nil in it would skip that case, so the cases are packed.
	local cases = table.pack(nil, "shared", 1)
	local checked = 0
	local ok, err = pcall(function()
		for index = 1, cases.n do
			local bad = cases[index]
			config.seas[3].marketScope = bad
			local found = false
			for _, message in Validate.run() do
				found = found or string.find(message, "seas[3]: marketScope", 1, true) ~= nil
			end
			Testkit.expectTrue(found, `marketScope {tostring(bad)}`)
			checked += 1
		end
	end)
	config.seas[3].marketScope = original
	Testkit.expectTrue(ok, tostring(err))
	Testkit.expectEqual(checked, 3)
	Testkit.expectEqual(#Validate.run(), 0)
end)

t:test("the validator catches broken ship classes", function()
	local config = require("../src/shared/data/config")
	local strings = require("../src/shared/data/strings")
	local classes = config.shipClasses
	local saved = {} -- values a case changes, put back by its undo
	-- Each case breaks one rule, expects a message containing `needle`,
	-- and is undone before the next.
	local cases = {
		{
			"a slot ladder that shrinks",
			"fewer crew slots",
			function()
				classes.brig.slots.crew = 2
			end,
			function()
				classes.brig.slots.crew = 4
			end,
		},
		{
			"a price off the gate rule",
			"shipClasses.sloop: price",
			function()
				classes.sloop.price = 2500
			end,
			function()
				classes.sloop.price = 2e3
			end,
		},
		{
			"a class below the boat's sea",
			"below the boat's sea 2",
			function()
				classes.sloop.seaId = 1
			end,
			function()
				classes.sloop.seaId = 3
			end,
		},
		{
			"two classes for one sea",
			"already has class",
			function()
				classes.brig.seaId = 3
			end,
			function()
				classes.brig.seaId = 4
			end,
		},
		{
			"a future class with a name",
			"a future class has no name",
			function()
				strings.shipClasses.future_9 = "Корабль"
			end,
			function()
				strings.shipClasses.future_9 = nil
			end,
		},
		{
			"the last sea's k apart from the one before",
			"the last sea's k",
			function()
				classes.future_10.cargoFactor = classes.future_9.cargoFactor + 0.5
			end,
			function()
				classes.future_10.cargoFactor = classes.future_9.cargoFactor
			end,
		},
		{
			"a class that earns less than the one before",
			"earns no more in sea 4 than sloop",
			function()
				saved.brigK = classes.brig.cargoFactor
				classes.brig.cargoFactor = classes.sloop.cargoFactor / 5
			end,
			function()
				classes.brig.cargoFactor = saved.brigK
			end,
		},
		{
			"a ship sent past its own sea out-earning it",
			"would out-earn its own sea",
			function()
				saved.older = config.economy.olderClassFactor
				config.economy.olderClassFactor = 0.3
			end,
			function()
				config.economy.olderClassFactor = saved.older
			end,
		},
		{
			"the boat's k other than 1",
			"shipClasses.boat: the first class",
			function()
				classes.boat.cargoFactor = 1.1
			end,
			function()
				classes.boat.cargoFactor = 1
			end,
		},
		{
			"a class id equal to a shipyard good",
			"the same id as a shipyard good",
			function()
				classes.plank_pine = classes.flagship
			end,
			function()
				classes.plank_pine = nil
			end,
		},
		{
			"a class on sale with no in-sentence name",
			"no in-sentence name in strings.shipClassesLower",
			function()
				strings.shipClassesLower.brig = nil
			end,
			function()
				strings.shipClassesLower.brig = "бриг"
			end,
		},
		{
			"a class on sale with no «into» form",
			"no in-sentence name in strings.shipClassesInto",
			function()
				strings.shipClassesInto.flagship = nil
			end,
			function()
				strings.shipClassesInto.flagship = "во флагман"
			end,
		},
		{
			"an in-sentence name for the boat",
			"no strings.shipClassesLower",
			function()
				strings.shipClassesLower.boat = "лодку"
			end,
			function()
				strings.shipClassesLower.boat = nil
			end,
		},
		{
			"a name with no class",
			"strings.shipClasses.dinghy",
			function()
				strings.shipClasses.dinghy = "Шлюпка"
			end,
			function()
				strings.shipClasses.dinghy = nil
			end,
		},
		{
			"the launch's last sea past the configured seas",
			"launchLastSea must be",
			function()
				config.launchLastSea = #config.seas + 1
			end,
			function()
				config.launchLastSea = 7
			end,
		},
		{
			"the launch's last sea over future content",
			"is within launchLastSea",
			function()
				config.launchLastSea = 8
			end,
			function()
				config.launchLastSea = 7
			end,
		},
		{
			"a fractional launch's last sea",
			"launchLastSea must be",
			function()
				config.launchLastSea = 6.5
			end,
			function()
				config.launchLastSea = 7
			end,
		},
		{
			"sails apart from masts",
			"a sail per mast",
			function()
				classes.galleon.slots.sail = 2
			end,
			function()
				classes.galleon.slots.sail = 3
			end,
		},
	}
	for _, case in cases do
		local label, needle, break_, undo = case[1], case[2], case[3], case[4]
		local ok, err = pcall(function()
			break_()
			local found = false
			for _, message in Validate.run() do
				found = found or string.find(message, needle, 1, true) ~= nil
			end
			Testkit.expectTrue(found, `{label}: no "{needle}"`)
		end)
		undo()
		Testkit.expectTrue(ok, `{label}: {tostring(err)}`)
	end
	Testkit.expectEqual(#Validate.run(), 0, "every case undone")
end)

t:test("the validator catches broken items: power, effect, value, role", function()
	local items = require("../src/shared/data/items")
	local eggs = require("../src/shared/data/eggs")
	local function with(id: string, def, needle: string)
		local before = items[id]
		items[id] = def
		local ok, err = pcall(function()
			local found = false
			for _, message in Validate.run() do
				found = found or string.find(message, needle, 1, true) ~= nil
			end
			Testkit.expectTrue(found, `{id}: no "{needle}"`)
		end)
		items[id] = before
		Testkit.expectTrue(ok, tostring(err))
	end
	local base = { kind = "cannon", name = "Проба", rarity = "common", seaId = 2 }
	local function item(id: string, extra)
		local def = table.clone(base)
		def.id = id
		for key, value in extra do
			def[key] = value
		end
		return def
	end
	with("probe_a", item("probe_a", { power = 1.5 }), "not a whole number")
	with("probe_b", item("probe_b", { power = -1 }), "power must be a finite number >= 0")
	with("probe_c", item("probe_c", { power = 0 }), "does nothing")
	with("probe_d", item("probe_d", { power = 1, effect = "luck" }), "an effect needs a finite value")
	with("probe_e", item("probe_e", { power = 1, value = 0.1 }), "an effect needs a finite value")
	with("probe_f", item("probe_f", { kind = "sail", power = 1, effect = "cargo", value = 0.1 }), "cannot have")
	with("probe_g", item("probe_g", { power = 1, effect = "speed", value = 0.1 }), "cannot have")
	with("probe_h", item("probe_h", { power = 1, role = "cook" }), "only crew have a role")
	with("probe_i", item("probe_i", { kind = "crew", power = 1 }), "crew role")
	with(
		"probe_j",
		item("probe_j", { kind = "crew", role = "gunner", power = 1, effect = "cargo", value = 0.1 }),
		"cannot have"
	)
	-- An effect on an item of sea 1's egg pool.
	local mast = items.mast_spruce
	local saved = { effect = mast.effect, value = mast.value }
	mast.effect, mast.value = "sailBoost", 0.1
	local found = false
	for _, message in Validate.run() do
		found = found or string.find(message, "sea 1's egg items give fleet power only", 1, true) ~= nil
	end
	mast.effect, mast.value = saved.effect, saved.value
	Testkit.expectTrue(found, "an effect in sea 1's egg pool")
	Testkit.expectTrue(eggs.egg_s1_basic ~= nil)
	Testkit.expectEqual(#Validate.run(), 0, "every case undone")
end)

-- The budget of egg items (stage 3 plan, part 2, decision 6) and the
-- owner's check (answers 3 and 4: the best first level).
t:test("the validator catches broken budgets: off the rule, falling, rainbow, the owner's check", function()
	local items = require("../src/shared/data/items")
	local budget = require("../src/shared/data/config").budget
	local function expectCaught(label: string, needle: string, break_: () -> (), undo: () -> ())
		local ok, err = pcall(function()
			break_()
			local found = false
			for _, message in Validate.run() do
				found = found or string.find(message, needle, 1, true) ~= nil
			end
			Testkit.expectTrue(found, `{label}: no "{needle}"`)
		end)
		undo()
		Testkit.expectTrue(ok, `{label}: {tostring(err)}`)
	end
	local saved = {}
	expectCaught("an item off the rule", "is off the budget rule", function()
		saved.value = items.sail_s3_rare.value
		items.sail_s3_rare.value *= 1.1
	end, function()
		items.sail_s3_rare.value = saved.value
	end)
	expectCaught("power off the rule", "power 1 is off the budget rule", function()
		saved.power = items.cannon_s4_common.power
		items.cannon_s4_common.power = 1
	end, function()
		items.cannon_s4_common.power = saved.power
	end)
	expectCaught("a sea weaker than the one before", "of the sea before", function()
		saved.value = items.sail_s5_epic.value
		items.sail_s5_epic.value = items.sail_s4_epic.value / 2
	end, function()
		items.sail_s5_epic.value = saved.value
	end)
	expectCaught("a rarity step below the cube root of 20", "(x20) beats a plain", function()
		saved.epic = budget.valueBase.epic
		budget.valueBase.epic = budget.valueBase.common * 19
	end, function()
		budget.valueBase.epic = saved.epic
	end)
	expectCaught("an egg over the owner's bound", "owner's check", function()
		saved.ships = budget.checkShips
		budget.checkShips = 0.5
	end, function()
		budget.checkShips = saved.ships
	end)
	Testkit.expectEqual(#Validate.run(), 0, "every case undone")
end)

t:test("the validator catches a broken ladder of fleet power and growing percents (owner's answer 4)", function()
	local config = require("../src/shared/data/config")
	local budget = config.budget
	local cases = {
		{
			"a mythic above x10 the common one",
			"above x10 the common one",
			function()
				budget.powerBase.mythic = 25
			end,
			function()
				budget.powerBase.mythic = 20
			end,
		},
		{
			"a sea-1 item off the power rule",
			"power 1 is off the budget rule",
			function()
				require("../src/shared/data/items").mast_spruce.power = 1
			end,
			function()
				require("../src/shared/data/items").mast_spruce.power = 2
			end,
		},
		{
			"power growing x4 a sea",
			"powerGrowth must be 5",
			function()
				budget.powerGrowth = 4
			end,
			function()
				budget.powerGrowth = 5
			end,
		},
		{
			"percents growing with the sea",
			"valueGrowth must be 1",
			function()
				budget.valueGrowth = 1.1
			end,
			function()
				budget.valueGrowth = 1
			end,
		},
		{
			"an epic below the rare",
			"below the rarity before it",
			function()
				budget.powerBase.epic = 4
			end,
			function()
				budget.powerBase.epic = 8
			end,
		},
	}
	for _, case in cases do
		local label, needle, breakIt, undo = case[1], case[2], case[3], case[4]
		local ok, err = pcall(function()
			breakIt()
			local found = false
			for _, message in Validate.run() do
				found = found or string.find(message, needle, 1, true) ~= nil
			end
			Testkit.expectTrue(found, `{label}: no "{needle}"`)
		end)
		undo()
		Testkit.expectTrue(ok, tostring(err))
	end
	Testkit.expectEqual(#Validate.run(), 0)
end)

t:test("the validator catches broken first-entry events", function()
	local config = require("../src/shared/data/config")
	local strings = require("../src/shared/data/strings")
	local events = config.seaEvents
	-- Each case breaks one rule, expects `needle`, and is undone.
	local cases = {
		{
			"an event in sea 1",
			"sea 1 has no first-entry event",
			function()
				config.seas[1].firstEntryEvent = "giant_oyster"
			end,
			function()
				config.seas[1].firstEntryEvent = nil
			end,
		},
		{
			"a sea 2-5 without one",
			"seas[4]: no firstEntryEvent",
			function()
				config.seas[4].firstEntryEvent = nil
			end,
			function()
				config.seas[4].firstEntryEvent = "caravan"
			end,
		},
		{
			"an unknown event",
			"is not in config.seaEvents",
			function()
				config.seas[5].firstEntryEvent = "no_such_event"
				strings.chests.names.no_such_event = "?"
			end,
			function()
				config.seas[5].firstEntryEvent = "cave_chest"
				strings.chests.names.no_such_event = nil
			end,
		},
		{
			"no card title",
			"no card title",
			function()
				strings.chests.names.giant_oyster = nil
			end,
			function()
				strings.chests.names.giant_oyster = "Жемчужина устрицы!"
			end,
		},
		{
			"coins without a share",
			"coins need exactly one of",
			function()
				events.cave_chest.reward.nextGateShare = 0
			end,
			function()
				events.cave_chest.reward.nextGateShare = 0.05
			end,
		},
		{
			"a sea 6-7 without one",
			"seas[6]: no firstEntryEvent",
			function()
				config.seas[6].firstEntryEvent = nil
			end,
			function()
				config.seas[6].firstEntryEvent = "golden_galleon"
			end,
		},
		{
			"coins with both a share and a chest's V",
			"coins need exactly one of",
			function()
				events.golden_galleon.reward.nextGateShare = 0.05
			end,
			function()
				events.golden_galleon.reward.nextGateShare = nil
			end,
		},
		{
			"a chest's V flag that isn't true",
			"offVoyageChest must be true or absent",
			function()
				events.golden_galleon.reward.offVoyageChest = "yes"
			end,
			function()
				events.golden_galleon.reward.offVoyageChest = true
			end,
		},
		{
			"an aurora by minutes",
			"a departures boost needs",
			function()
				events.northern_lights.reward.departures = nil
				events.northern_lights.reward.durationMinutes = 30
			end,
			function()
				events.northern_lights.reward.departures = 3
				events.northern_lights.reward.durationMinutes = nil
			end,
		},
		{
			"an aurora over a fraction of a departure",
			"a departures boost needs",
			function()
				events.northern_lights.reward.departures = 2.5
			end,
			function()
				events.northern_lights.reward.departures = 3
			end,
		},
		{
			"a boost with no profile field",
			"has no profile field",
			function()
				events.caravan.reward.boost = "parade"
			end,
			function()
				events.caravan.reward.boost = "caravan"
			end,
		},
		{
			"a fractional boost multiplier",
			"whole number above 1",
			function()
				events.caravan.reward.mult = 2.5
			end,
			function()
				events.caravan.reward.mult = 3
			end,
		},
		{
			"an aurora too big for the event table",
			"leaves no chance for nothing",
			function()
				events.caravan.reward.boost = "aurora"
				events.caravan.reward.mult = 50
			end,
			function()
				events.caravan.reward.boost = "caravan"
				events.caravan.reward.mult = 3
			end,
		},
		{
			"a reward kind the game doesn't grant",
			"is not one the game grants",
			function()
				events.monkey_find.reward.kind = "pet"
			end,
			function()
				events.monkey_find.reward.kind = "randomItem"
			end,
		},
	}
	for _, case in cases do
		local label, needle, breakIt, undo = case[1], case[2], case[3], case[4]
		local ok, err = pcall(function()
			breakIt()
			local found = false
			for _, message in Validate.run() do
				found = found or string.find(message, needle, 1, true) ~= nil
			end
			Testkit.expectTrue(found, `{label}: no "{needle}"`)
		end)
		undo()
		Testkit.expectTrue(ok, tostring(err))
	end
	Testkit.expectEqual(#Validate.run(), 0)
end)

t:test("the validator catches a broken gift table", function()
	local config = require("../src/shared/data/config")
	local gifts = config.timeGifts
	local cases = {
		{
			"minutes that don't grow",
			"minutes must grow strictly",
			function()
				gifts[3].minutes = 5
			end,
			function()
				gifts[3].minutes = 9
			end,
		},
		{
			"an unknown kind",
			"unknown kind",
			function()
				gifts[1].kind = "pet"
			end,
			function()
				gifts[1].kind = "coins"
			end,
		},
		{
			"an unknown chest",
			"unknown chest",
			function()
				gifts[12].chestId = "ruby_chest"
			end,
			function()
				gifts[12].chestId = "gold_chest"
			end,
		},
		{
			"a fractional egg count",
			"egg count must be a whole number",
			function()
				gifts[7].count = 2.5
			end,
			function()
				gifts[7].count = 3
			end,
		},
	}
	for _, case in cases do
		local label, needle, breakIt, undo = case[1], case[2], case[3], case[4]
		local ok, err = pcall(function()
			breakIt()
			local found = false
			for _, message in Validate.run() do
				found = found or string.find(message, needle, 1, true) ~= nil
			end
			Testkit.expectTrue(found, `{label}: no "{needle}"`)
		end)
		undo()
		Testkit.expectTrue(ok, tostring(err))
	end
	Testkit.expectEqual(#Validate.run(), 0)
end)

t:test("the validator catches a goal bar's short name for no boss (commit E)", function()
	local strings = require("../src/shared/data/strings")
	local names = strings.bosses.goalNames
	names.kraken = "Кракен"
	local problems = Validate.run()
	names.kraken = nil
	local found = false
	for _, message in problems do
		if string.find(message, "goalNames.kraken", 1, true) then
			found = true
		end
	end
	Testkit.expectTrue(found, "no problem for strings.bosses.goalNames.kraken")
	Testkit.expectEqual(#Validate.run(), 0)
end)

t:test("the validator catches a warehouse table that shrinks, is short or leaves sea 10 apart (commit F)", function()
	local config = require("../src/shared/data/config")
	local bySea = config.warehouse.capacityBySea
	local saved = table.clone(bySea)
	local cases = {
		{
			"a gate that shrinks it",
			"smaller than sea 3",
			function()
				bySea[4] = bySea[3] - 1
			end,
		},
		{
			"a fractional capacity",
			"capacityBySea[2] must be a whole number",
			function()
				bySea[2] = 540.5
			end,
		},
		{
			"under the base",
			"capacityBySea[1] must be a whole number",
			function()
				bySea[1] = 100
			end,
		},
		{
			"sea 10 apart from sea 9",
			"sea 10 takes sea 9's",
			function()
				bySea[10] = bySea[9] + 1000
			end,
		},
		{
			"a missing sea",
			"each of the 10 seas",
			function()
				bySea[10] = nil
			end,
		},
	}
	for _, case in cases do
		case[3]()
		local found = false
		for _, message in Validate.run() do
			if string.find(message, case[2], 1, true) then
				found = true
			end
		end
		for seaId = 1, #saved do
			bySea[seaId] = saved[seaId]
		end
		Testkit.expectTrue(found, `{case[1]}: no problem containing «{case[2]}»`)
	end
	Testkit.expectEqual(#Validate.run(), 0)
end)

t:test("the validator catches an engine of a sea with no engine slot up to it (commit 5.1)", function()
	local items = require("../src/shared/data/items")
	items.engine_s5_test = {
		id = "engine_s5_test",
		kind = "engine",
		name = "Тест",
		rarity = "common",
		seaId = 5,
		effect = "speed",
		value = 0.0081,
		power = 1250,
	}
	local problems = Validate.run()
	items.engine_s5_test = nil
	local found = false
	for _, message in problems do
		if string.find(message, "engine_s5_test: an engine of sea 5", 1, true) then
			found = true
		end
	end
	Testkit.expectTrue(found, "no problem for an engine of sea 5")
	Testkit.expectEqual(#Validate.run(), 0)
end)

t:test("the validator catches two engine slots on a class (commit 5.1)", function()
	local config = require("../src/shared/data/config")
	local slots = config.shipClasses.flagship.slots
	slots.engine = 2
	local problems = Validate.run()
	slots.engine = 1
	local found = false
	for _, message in problems do
		if string.find(message, "shipClasses.flagship: engine slots 2", 1, true) then
			found = true
		end
	end
	Testkit.expectTrue(found, "no problem for two engine slots")
	Testkit.expectEqual(#Validate.run(), 0)
end)

t:test("the validator catches a boarder whose rainbow copy makes the effective power x5 (commit 5.2)", function()
	local items = require("../src/shared/data/items")
	local def = items.crew_boarder_s5_mythic
	local saved = def.value
	def.value = 0.2 -- x20 rainbow: +400%, x5
	local ok, problems = pcall(Validate.run)
	def.value = saved
	assert(ok, problems)
	local found = false
	for _, message in problems do
		if string.find(message, "crew_boarder_s5_mythic: its rainbow copy makes the effective power x5", 1, true) then
			found = true
		end
	end
	Testkit.expectTrue(found, "no problem for a x5 boarder")
	Testkit.expectEqual(#Validate.run(), 0)
end)

-- Commit 5.4: the tavern's prices and the captains' battle skills.
t:test("the validator catches a tavern captain sold above its price, a cheap one, battle skills to x5", function()
	local config = require("../src/shared/data/config")
	local items = require("../src/shared/data/items")
	local function found(text: string): boolean
		local ok, problems = pcall(Validate.run)
		assert(ok, problems)
		for _, message in problems do
			if string.find(message, text, 1, true) then
				return true
			end
		end
		return false
	end
	local minutes = config.tavern.priceMinutes
	local saved = minutes.common
	-- 0.001 minutes: 338 508 -> 5 208 for a common of sea 7, under its sale.
	minutes.common = 0.001
	Testkit.expectTrue(found("tavern: captain_s7_common sells for"), "no problem for a sale above the price")
	Testkit.expectTrue(found("tavern: a common captain of sea 4 is a better buy a coin than the basic egg"))
	minutes.common = saved
	-- Zheng Shi at x3 beside Anne Bonny's x2: x6, on two captains.
	local perks = items.captain_s4_legendary.perks
	local fleet = perks.fleetPowerMult
	perks.fleetPowerMult = 3
	Testkit.expectTrue(found("captains: the strongest battle skills together make the effective power x6"))
	perks.fleetPowerMult = fleet
	Testkit.expectEqual(#Validate.run(), 0)
end)

-- Commit 5.6b: the shipyard's goods -- one of price and priceEggs, boards
-- and engines only, a price in eggs never a better buy than the egg or the
-- best first level.
t:test("the validator catches broken shipyard goods", function()
	local config = require("../src/shared/data/config")
	local goods = config.shipyard.goods
	local engine = goods.engine_s7_common
	local cases = {
		{
			"an engine at a fifth of an egg",
			{ "a better buy a coin than the basic egg", "a better buy a coin than the best first level" },
			function()
				engine.priceEggs = 0.2
			end,
			function()
				engine.priceEggs = 1
			end,
		},
		{
			"both prices",
			{ "exactly one of price and priceEggs" },
			function()
				engine.price = 1000
			end,
			function()
				engine.price = nil
			end,
		},
		{
			"a good from eggs that no pool holds",
			{ "inEggs, but not in its sea's egg pool" },
			function()
				goods.pine_eggs = { itemId = "plank_pine", price = 105, inEggs = true }
			end,
			function()
				goods.pine_eggs = nil
			end,
		},
		{
			"a mast at the shipyard",
			{ "the shipyard sells boards and engines" },
			function()
				goods.mast_test = { itemId = "mast_spruce", price = 10 }
			end,
			function()
				goods.mast_test = nil
			end,
		},
	}
	for _, case in cases do
		local label, needles, break_, undo = case[1], case[2], case[3], case[4]
		local ok, err = pcall(function()
			break_()
			local messages = Validate.run()
			for _, needle in needles do
				local found = false
				for _, message in messages do
					found = found or string.find(message, needle, 1, true) ~= nil
				end
				Testkit.expectTrue(found, `{label}: no "{needle}"`)
			end
		end)
		undo()
		Testkit.expectTrue(ok, `{label}: {tostring(err)}`)
	end
	Testkit.expectEqual(#Validate.run(), 0, "every case undone")
end)

t:test("the owner's check on pairs: an old egg at the furthest sea's price; the tavern against the egg", function()
	local config = require("../src/shared/data/config")
	local items = require("../src/shared/data/items")
	local function messages(): { string }
		local ok, problems = pcall(Validate.run)
		Testkit.expectTrue(ok, tostring(problems))
		return if ok then problems else {}
	end
	local function has(list: { string }, ...: string): boolean
		local texts = { ... }
		for _, message in list do
			local all = true
			for _, text in texts do
				all = all and string.find(message, text, 1, true) ~= nil
			end
			if all then
				return true
			end
		end
		return false
	end
	-- The masts before «5.5 по ответу 19» (weight 1): sea 2's basic egg
	-- passes in its own sea and fails with sea 7 the furthest (1.006).
	local weights = config.budget.valueWeight
	local weight = weights.mast
	local values = {}
	for itemId, def in items do
		if def.kind == "mast" and def.value ~= nil then
			values[itemId] = def.value
			def.value = def.value / weight
		end
	end
	weights.mast = 1
	local before = messages()
	weights.mast = weight
	for itemId, value in values do
		items[itemId].value = value
	end
	Testkit.expectTrue(has(before, "eggs.egg_s2_basic:", "with sea 7 the furthest"), "the pair not reported")
	Testkit.expectTrue(not has(before, "eggs.egg_s2_basic:", "with sea 2 the furthest"), "its own sea reported")
	-- The tavern's prices before it: a captain beats the weaker egg.
	local minutes = config.tavern.priceMinutes
	local prices = table.clone(minutes)
	minutes.common, minutes.uncommon, minutes.rare, minutes.epic = 0.06, 0.15, 0.4, 1.1
	local tavern = messages()
	for rarity, value in prices do
		minutes[rarity] = value
	end
	Testkit.expectTrue(
		has(tavern, "captain of sea 5 is a better buy a coin than the basic egg"),
		"the old tavern prices not reported"
	)
	Testkit.expectEqual(#Validate.run(), 0, "every case undone")
end)

t:test(
	"the validator catches broken section rewards: a cosmetic off the thresholds, a cap missing or falling",
	function()
		local config = require("../src/shared/data/config")
		local rewards = config.catalog.rewards
		local function found(text: string): boolean
			local ok, problems = pcall(Validate.run)
			Testkit.expectTrue(ok, tostring(problems))
			for _, message in (if ok then problems else {}) :: { string } do
				if string.find(message, text, 1, true) then
					return true
				end
			end
			return false
		end
		local cosmetics = rewards.cosmetics
		rewards.cosmetics = table.clone(cosmetics)
		rewards.cosmetics[40] = "flags"
		Testkit.expectTrue(found("catalog.rewards.cosmetics[40]: not a threshold"))
		rewards.cosmetics[40] = nil
		rewards.cosmetics[50] = "hats"
		Testkit.expectTrue(found("is not flags, titles or figureheads"))
		rewards.cosmetics = cosmetics
		local caps = rewards.eggCapCoins
		rewards.eggCapCoins = table.clone(caps)
		rewards.eggCapCoins[3] = nil
		Testkit.expectTrue(found("catalog.rewards.eggCapCoins[3][1]: a whole number above 0"))
		rewards.eggCapCoins[3] = { 25851, 10, 456085, 6432504 }
		Testkit.expectTrue(found("sea 3's threshold 2 pays 10, less than the one before"))
		rewards.eggCapCoins = caps
		local share = rewards.eggCostShare
		rewards.eggCostShare = 1.5
		Testkit.expectTrue(found("catalog.rewards.eggCostShare: in (0, 1]"))
		rewards.eggCostShare = share
		Testkit.expectEqual(#Validate.run(), 0, "every case undone")
	end
)

t:test("the validator catches a broken master's track: an empty threshold, an unknown kind, a long title", function()
	local config = require("../src/shared/data/config")
	local strings = require("../src/shared/data/strings")
	local master = config.catalog.master
	local function found(text: string): boolean
		local ok, problems = pcall(Validate.run)
		Testkit.expectTrue(ok, tostring(problems))
		for _, message in (if ok then problems else {}) :: { string } do
			if string.find(message, text, 1, true) then
				return true
			end
		end
		return false
	end
	local cosmetics = master.cosmetics
	master.cosmetics = table.clone(cosmetics)
	master.cosmetics[75] = nil
	Testkit.expectTrue(found("catalog.master.thresholds[2]: 75% has no cosmetic"))
	master.cosmetics[75] = "hats"
	Testkit.expectTrue(found("catalog.master.cosmetics[75]: hats is not in catalog.cosmeticKinds"))
	master.cosmetics = cosmetics
	local thresholds = master.thresholds
	master.thresholds = { 50, 40, 100 }
	Testkit.expectTrue(found("catalog.master.thresholds[2]: 40 must rise to 100 at most"))
	master.thresholds = thresholds
	local secret = master.secretCosmetic
	master.secretCosmetic = "crowns"
	Testkit.expectTrue(found("catalog.master.secretCosmetic: crowns is not in catalog.cosmeticKinds"))
	master.secretCosmetic = secret
	master.announce = "yes" :: any
	Testkit.expectTrue(found("catalog.master.announce: true or false"))
	master.announce = true
	local title = strings.catalog.secretTitles[3]
	strings.catalog.secretTitles[3] =
		"Хранитель тайны очень длинного Кораллового рифа"
	Testkit.expectTrue(found("is over 34 characters"))
	strings.catalog.secretTitles[3] = nil
	Testkit.expectTrue(found("strings.catalog.secretTitles[3]: no text"))
	strings.catalog.secretTitles[3] = title
	Testkit.expectEqual(#Validate.run(), 0, "every case undone")
end)

t:test(
	"the validator catches a broken forge: its top rarity, price, inputs; a rarity up dearer than its sale",
	function()
		local config = require("../src/shared/data/config")
		local forge = config.forge
		local saved = table.clone(forge)
		local cases = {
			{ "topRarity", "legend", "forge.topRarity" },
			{ "rarityPriceEggs", 0, "forge.rarityPriceEggs" },
			{ "kindInputs", 1, "forge.kindInputs" },
			-- A step far too cheap: a rarity up beats the best first level and
			-- sells for more than it costs.
			{ "rarityPriceEggs", 0.001, "beats the best first level" },
			{ "rarityPriceEggs", 0.001, "sells for" },
		}
		for _, case in cases do
			forge[case[1]] = case[2]
			local ok, problems = pcall(Validate.run)
			for key, value in saved do
				forge[key] = value
			end
			Testkit.expectTrue(ok, `{case[1]}: {tostring(problems)}`)
			local found = false
			for _, message in (if ok then problems else {}) :: { string } do
				found = found or string.find(message, case[3], 1, true) ~= nil
			end
			Testkit.expectTrue(found, `{case[1]} = {tostring(case[2])}: «{case[3]}» not reported`)
		end
		local items = require("../src/shared/data/items")
		-- A rarity up worn on the furthest sea's ships: sea 2's masts at
		-- x4.5 pass in sea 5 (two sails) and beat the bound in sea 7 (three).
		local masts = {}
		for itemId, def in items do
			if def.kind == "mast" and def.seaId == 2 and def.value ~= nil then
				masts[itemId] = def.value
				def.value *= 4.5
			end
		end
		local okMasts, mastProblems = pcall(Validate.run)
		for itemId, value in masts do
			items[itemId].value = value
		end
		local inSeven = false
		for _, message in (if okMasts then mastProblems else {}) :: { string } do
			inSeven = inSeven
				or string.find(message, "forge: mast_s2_common (rainbow) up a rarity in sea 7", 1, true) ~= nil
		end
		Testkit.expectTrue(okMasts and inSeven, "a sea-2 mast's rarity up in sea 7 not reported")
		-- Two items on one step: the forge's target would not be one.
		items.plank_s5_twin = table.clone(items.plank_s5_common)
		items.plank_s5_twin.id = "plank_s5_twin"
		local ok, problems = pcall(Validate.run)
		items.plank_s5_twin = nil
		local twin = false
		for _, message in (if ok then problems else {}) :: { string } do
			twin = twin or string.find(message, "share sea, kind, role and rarity", 1, true) ~= nil
		end
		Testkit.expectTrue(ok and twin, "two items on one step not reported")
		Testkit.expectEqual(#Validate.run(), 0, "every case undone")
	end
)

return t
