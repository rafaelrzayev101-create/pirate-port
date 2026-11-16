-- The class-aware reference player (tools/sim/ReferenceModel.luau; stage 3
-- plan, part 1, decision 5): a returned ship's first part of cargo is sold,
-- then the rebuild is decided, then the ship sails -- claim, sell, rebuild,
-- send, as in the game.
local Testkit = require("./testkit")
local CostCurve = require("../src/shared/logic/CostCurve")
local config = require("../src/shared/data/config")
local ReferenceModel = require("../tools/sim/ReferenceModel")

local t = Testkit.new("ReferenceModel")

local function oneRun(log: { string })
	return ReferenceModel.run({
		costFn = function(level, seaIndex)
			return CostCurve.upgradePrice(level, seaIndex, config.costCurve)
		end,
		resetLevelsPerSea = true,
		canPurchase = true,
		events = false,
		seedBase = 222,
		trials = 1,
		lastSea = 3,
		cfg = config,
		log = log,
	})
end

local function parse(line: string): (string, string, number)
	local kind, what, at = string.match(line, "^(%a+) (%S+) ([%d%.]+)$")
	return kind :: string, what :: string, tonumber(at) :: number
end

t:test("the reference sells, then rebuilds, then sends: the first sloop", function()
	local log = {}
	oneRun(log)
	local rebuildAt = nil
	for index, line in log do
		local kind, what, at = parse(line)
		if kind == "rebuild" then
			Testkit.expectEqual(what, "sloop")
			rebuildAt = index
			-- Before it, at the same moment: a sale of the boat's bananas.
			local prevKind, prevWhat, prevAt = parse(log[index - 1])
			Testkit.expectEqual(prevKind, "sell", "the line before the rebuild")
			Testkit.expectEqual(prevWhat, "2")
			Testkit.expectClose(prevAt, at, 1e-9)
			-- After it, at the same moment: the rebuilt ship sails to sea 3.
			local nextKind, nextWhat, nextAt = parse(log[index + 1])
			Testkit.expectEqual(nextKind, "depart", "the line after the rebuild")
			Testkit.expectEqual(nextWhat, "3")
			Testkit.expectClose(nextAt, at, 1e-9)
			break
		end
	end
	Testkit.expectTrue(rebuildAt ~= nil, "a sloop is built in sea 3")
end)

t:test("the first boat leaves for sea 1 at 0", function()
	local log = {}
	oneRun(log)
	Testkit.expectEqual(log[1], "depart 1 0.000")
end)

t:test("the reference gets the seas' first-entry events, after 10:00", function()
	local function run(seaEvents: boolean)
		return ReferenceModel.run({
			costFn = function(level, seaIndex)
				return CostCurve.upgradePrice(level, seaIndex, config.costCurve)
			end,
			resetLevelsPerSea = true,
			canPurchase = true,
			events = false,
			seaEvents = seaEvents,
			seedBase = 222,
			trials = 2,
			lastSea = 5,
			cfg = config,
		})
	end
	local on, off = run(true), run(false)
	-- Gate 2 comes before 10:00: sea 2's item waits and comes with the
	-- first return or gate after it (sea 2 or 3), sea 3's oyster in sea 3;
	-- the caravan (sea 4) counts its sales over the coins boost; the cave
	-- (sea 5) brings 500 000 coins.
	Testkit.expectTrue(on.rows[3].seaEventShare > 0, "sea 3: the oyster")
	Testkit.expectTrue(on.rows[4].seaEventShare > 0, "sea 4: the caravan's coins over the coins boost")
	for trial = 1, 2 do
		Testkit.expectTrue(on.caravanCoins[trial] > 0, `trajectory {trial}: the caravan sold something`)
		Testkit.expectEqual(on.auroraExpected[trial], 0, "no aurora before sea 7, none without voyage events")
		Testkit.expectEqual(off.caravanCoins[trial], 0)
	end
	Testkit.expectTrue(on.rows[5].seaEventShare > 0, "sea 5: the cave's coins")
	for seaIndex = 1, 5 do
		Testkit.expectEqual(off.rows[seaIndex].seaEventShare, 0, `sea {seaIndex} without events`)
	end
	-- The invariant is counted without the caravan; with it gate 4 is
	-- higher.
	Testkit.expectTrue(on.minIncomeRatio >= 1 - 1e-9, `income ratio {on.minIncomeRatio}`)
	Testkit.expectTrue(on.minIncomeRatioBoosted >= on.minIncomeRatio - 1e-9, "the boosted ratio is no lower")
end)

t:test("an aurora event in the reference counts its expected extra value", function()
	-- Sea 3's event swapped for an aurora of three departures on a copy of
	-- the config.
	local cfg = table.clone(config)
	cfg.seas = table.clone(config.seas)
	cfg.seas[3] = table.clone(config.seas[3])
	cfg.seas[3].firstEntryEvent = "aurora_test"
	cfg.seaEvents = table.clone(config.seaEvents)
	cfg.seaEvents.aurora_test = { reward = { kind = "boost", boost = "aurora", mult = 2, departures = 3 } }
	local run = ReferenceModel.run({
		costFn = function(level, seaIndex)
			return CostCurve.upgradePrice(level, seaIndex, cfg.costCurve)
		end,
		resetLevelsPerSea = true,
		canPurchase = true,
		seedBase = 222,
		trials = 2,
		lastSea = 3,
		cfg = cfg,
	})
	for trial = 1, 2 do
		Testkit.expectTrue(run.auroraExpected[trial] > 0, `trajectory {trial}`)
	end
end)

t:test("the reference gets the events of seas 6-7: the galleon's coins, the aurora's departures", function()
	local run = ReferenceModel.run({
		costFn = function(level, seaIndex)
			return CostCurve.upgradePrice(level, seaIndex, config.costCurve)
		end,
		resetLevelsPerSea = true,
		canPurchase = true,
		seedBase = 222,
		trials = 2,
		lastSea = 7,
		cfg = config,
	})
	Testkit.expectTrue(run.rows[6].seaEventShare > 0, "sea 6: the galleon's 10 M")
	for trial = 1, 2 do
		Testkit.expectTrue(run.auroraExpected[trial] > 0, `trajectory {trial}: the aurora's departures`)
	end
end)

-- Gifts for play time (SPEC_SYSTEMS §11 sim 7; stage 3 plan, part 6,
-- task 1).
local function stub(values: { number })
	local index = 0
	return {
		NextNumber = function(_self)
			index += 1
			return values[math.min(index, #values)]
		end,
	}
end

t:test("a gift's coins: M of the sea, the chest at V = 10 M; eggs and luck go through apply", function()
	local rng = stub({ 0 })
	Testkit.expectClose(ReferenceModel.giftValue({ kind = "coins", minutesOfIncome = 6 }, 3, rng, config), 49995, 1e-6)
	Testkit.expectClose(ReferenceModel.giftValue({ kind = "coins", minutesOfIncome = 3 }, 1, rng, config), 999.9, 1e-6)
	-- Eggs bring no coins (commit D): they open, through `apply`.
	local opened, luck = {}, {}
	local apply = {
		eggs = function(tier, count)
			table.insert(opened, `{tier} x{count}`)
		end,
		luck = function(mult, minutes)
			table.insert(luck, `x{mult} {minutes}`)
		end,
	}
	Testkit.expectEqual(ReferenceModel.giftValue({ kind = "egg", tier = "basic", count = 3 }, 4, rng, config, apply), 0)
	Testkit.expectEqual(table.concat(opened, ","), "basic x3")
	Testkit.expectEqual(
		ReferenceModel.giftValue({ kind = "luck_boost", multiplier = 2, durationMinutes = 10 }, 3, rng, config, apply),
		0
	)
	Testkit.expectEqual(table.concat(luck, ","), "x2 10")
	-- The gold chest in sea 2: V = 10 x 1 666.5 = 16 665; the coins branch
	-- (the first draw 0) at min 6 and near max 18.
	local chest = { kind = "chest", chestId = "gold_chest" }
	Testkit.expectClose(ReferenceModel.giftValue(chest, 2, stub({ 0, 0 }), config), 99990, 1e-6)
	Testkit.expectClose(ReferenceModel.giftValue(chest, 2, stub({ 0, 0.9999999 }), config), 299970, 0.1)
end)

t:test("the gift chest draws only from its own generator", function()
	math.randomseed(42)
	local expected = { math.random(), math.random() }
	math.randomseed(42)
	ReferenceModel.giftValue({ kind = "chest", chestId = "gold_chest" }, 2, ReferenceModel.makeLcg(1), config)
	Testkit.expectEqual(math.random(), expected[1])
	Testkit.expectEqual(math.random(), expected[2])
	-- Two generators are independent of each other.
	local a, b, fresh = ReferenceModel.makeLcg(5), ReferenceModel.makeLcg(9), ReferenceModel.makeLcg(9)
	for _ = 1, 10 do
		a:NextNumber()
	end
	for _ = 1, 5 do
		Testkit.expectEqual(b:NextNumber(), fresh:NextNumber())
	end
end)

local function giftRun(extra: { [string]: any }, log: { string }?)
	local opts = {
		costFn = function(level, seaIndex)
			return CostCurve.upgradePrice(level, seaIndex, config.costCurve)
		end,
		resetLevelsPerSea = true,
		canPurchase = true,
		seedBase = 222,
		trials = 1,
		lastSea = 7,
		cfg = config,
		log = log,
	}
	for key, value in extra do
		opts[key] = value
	end
	return ReferenceModel.run(opts :: any)
end

local function giftTimes(log: { string }): { number }
	local times = {}
	for _, line in log do
		local index, at = string.match(line, "^gift (%d+) ([%d%.]+)$")
		if index ~= nil then
			times[tonumber(index) :: number] = tonumber(at) :: number
		end
	end
	return times
end

t:test("twelve gifts, each at its minute of play, none without the option", function()
	local log = {}
	local run = giftRun({ timeGifts = true }, log)
	local times = giftTimes(log)
	Testkit.expectEqual(#times, 12)
	Testkit.expectEqual(run.trajectories[1].gifts, 12)
	for index, gift in config.timeGifts do
		Testkit.expectClose(times[index], gift.minutes * 60, 1e-6, `gift {index}`)
	end
	local plain = {}
	giftRun({}, plain)
	Testkit.expectEqual(#giftTimes(plain), 0)
end)

t:test("from 10:00: every gift moves by the quiet minutes plus the sea-1 lag", function()
	local log = {}
	local run = giftRun({ timeGifts = true, giftClock = "fromQuiet", scenarioGate2Seconds = 181 }, log)
	local times = giftTimes(log)
	Testkit.expectEqual(#times, 12)
	-- The lag is the reference's gate 2 behind the scenario's 3:01.
	local gate2 = run.trajectories[1].seaMinutes[1] * 60
	Testkit.expectTrue(gate2 > 181, "a non-zero lag on this seed")
	local offset = times[1] - config.timeGifts[1].minutes * 60
	Testkit.expectClose(offset, config.ftue.quietEvents.untilSeconds + gate2 - 181, 1e-6)
	for index, gift in config.timeGifts do
		Testkit.expectClose(times[index] - gift.minutes * 60, offset, 1e-6, `gift {index}`)
	end
end)

t:test("with no egg rolls (no shop eggs, no voyage chests) luck gifts leave the trajectory as it was", function()
	local cfg = table.clone(config)
	cfg.timeGifts = {
		{ minutes = 2, kind = "luck_boost", multiplier = 2, durationMinutes = 10 },
		{ minutes = 14, kind = "luck_boost", multiplier = 2, durationMinutes = 10 },
	}
	local with, without = {}, {}
	-- Luck acts on egg rolls only (commit D): with none, nothing changes.
	giftRun({ timeGifts = true, cfg = cfg, lastSea = 4, buyEggs = false, events = false }, with)
	giftRun({ cfg = cfg, lastSea = 4, buyEggs = false, events = false }, without)
	local filtered = {}
	for _, line in with do
		if string.sub(line, 1, 4) ~= "gift" then
			table.insert(filtered, line)
		end
	end
	Testkit.expectEqual(#filtered, #without)
	Testkit.expectEqual(table.concat(filtered, "\n"), table.concat(without, "\n"))
end)

t:test("an injected generator rolls the gift chest: (0, 0) gives 99 990 in sea 2", function()
	-- On seed 223 gate 2 opens at 4:20 and gate 3 later than 6:00: the
	-- chest at minute 6 comes in sea 2.
	local cfg = table.clone(config)
	cfg.timeGifts = { { minutes = 6, kind = "chest", chestId = "gold_chest" } }
	local calls = 0
	local rng = {
		NextNumber = function(_self)
			calls += 1
			return 0
		end,
	}
	local run = giftRun({ timeGifts = true, cfg = cfg, lastSea = 3, giftRng = rng })
	local trajectory = run.trajectories[1]
	Testkit.expectEqual(trajectory.gifts, 1)
	Testkit.expectEqual(trajectory.giftChestSea, 2)
	Testkit.expectEqual(trajectory.giftValue[1], nil)
	Testkit.expectClose(trajectory.giftChestValue, 99990, 1e-6)
	Testkit.expectEqual(calls, 2, "the branch and the amount, from the given generator")
end)

t:test("the gift chest's boost coins go to the chest across the seas it lasts", function()
	local cfg = table.clone(config)
	cfg.timeGifts = { { minutes = 6, kind = "chest", chestId = "gold_chest" } }
	-- 0.85: the gold chest's coins boost branch (coins 45%, egg 35%, boost 15%).
	local with = giftRun({ timeGifts = true, cfg = cfg, lastSea = 3, events = false, giftRng = stub({ 0.85 }) })
	local trajectory = with.trajectories[1]
	Testkit.expectEqual(trajectory.gifts, 1)
	Testkit.expectTrue(trajectory.giftChestValue > 0, "the boost's coins are the chest's worth")
	-- All the gifts' value is the chest's (its boost spans the seas it lasts).
	local total = 0
	for _, value in trajectory.giftValue do
		total += value
	end
	Testkit.expectClose(trajectory.giftChestValue, total, 1e-6)
end)

t:test("the boost's worth exactly: x2 over every sale of sea 1 is half its income", function()
	-- The chest at 6 s: its 30 minutes cover all of sea 1's sales (gate 2
	-- comes within them), so each sale is 2 x plain and the gift's part is
	-- plain -- half of sea 1's income.
	local cfg = table.clone(config)
	cfg.timeGifts = { { minutes = 0.1, kind = "chest", chestId = "gold_chest" } }
	local run = giftRun({ timeGifts = true, cfg = cfg, lastSea = 1, events = false, giftRng = stub({ 0.85 }) })
	local trajectory = run.trajectories[1]
	Testkit.expectTrue(trajectory.seaMinutes[1] < 30, "sea 1 inside the boost")
	Testkit.expectClose(trajectory.giftChestValue, trajectory.income[1] / 2, 1e-6)
end)

-- Commit D: the reference wears items and buys eggs.
local ItemsLogic = require("../src/shared/logic/Items")
local ShipsLogic = require("../src/shared/logic/Ships")
local Profile = require("../src/shared/logic/ProfileSchema")

-- One boat at its dock in sea 2, a pool of one sailor (+10% cargo).
local CARGO_ITEMS = {
	sailor_t = {
		id = "sailor_t",
		kind = "crew",
		role = "sailor",
		rarity = "common",
		seaId = 2,
		effect = "cargo",
		value = 0.1,
		power = 1,
	},
}
local function oneBoat()
	local data = Profile.template()
	data.seaUnlocked = 2
	data.flags.ftueBoostEnded = true
	return data
end

t:test("an egg's expected gain: a common sailor +10% cargo, one boat, cargo whole: 63 -> 69 (81 gold)", function()
	local data = oneBoat()
	local egg = { id = "egg_t", seaId = 2, tier = "basic", pool = { common = { "sailor_t" } } }
	local function shipIncome(ship)
		return ShipsLogic.incomePerMinute(data, ship, config, CARGO_ITEMS, function()
			return 5
		end)
	end
	local rel = ReferenceModel.eggGainRel(data, egg, config, CARGO_ITEMS, shipIncome, 0)
	-- Cargo is whole units: floor(63 x 1.1) = 69, floor(63 x 1.3) = 81.
	Testkit.expectClose(rel, 0.65 * (0.98 * (69 / 63 - 1) + 0.02 * (81 / 63 - 1)), 1e-9)
	-- The expectation leaves the profile as it was.
	Testkit.expectEqual(next(data.ships.ship_1.equipped), nil)
end)

t:test("a find goes on and the next departure carries x1.1; three copies merge into a gold one first", function()
	local data = oneBoat()
	local before = ShipsLogic.cargoUnits(data, data.ships.ship_1, 2, config, CARGO_ITEMS)
	ItemsLogic.add(data, "sailor_t", "normal")
	Testkit.expectTrue(ReferenceModel.mergeAndEquip(data, "sailor_t", config, CARGO_ITEMS, 0))
	Testkit.expectEqual(data.ships.ship_1.equipped.crew_1.id, "sailor_t")
	local after = ShipsLogic.cargoUnits(data, data.ships.ship_1, 2, config, CARGO_ITEMS)
	Testkit.expectEqual(after, math.floor(63 * 1.1))
	Testkit.expectEqual(before, 63)
	-- Three more copies: merged into a gold one, which takes the second seat.
	ItemsLogic.add(data, "sailor_t", "normal", 3)
	ReferenceModel.mergeAndEquip(data, "sailor_t", config, CARGO_ITEMS, 0)
	Testkit.expectEqual(ItemsLogic.count(data, "sailor_t", "normal"), 0)
	Testkit.expectEqual(data.ships.ship_1.equipped.crew_2.variant, "gold")
end)

t:test("voyage chests' eggs are opened, not counted as coins; no egg bought without the option", function()
	local run = ReferenceModel.run({
		costFn = function(level, seaIndex)
			return CostCurve.upgradePrice(level, seaIndex, config.costCurve)
		end,
		resetLevelsPerSea = true,
		canPurchase = true,
		buyEggs = false,
		seedBase = 222,
		trials = 4,
		lastSea = 5,
		cfg = config,
	})
	local opened = 0
	for _, trajectory in run.trajectories do
		opened += trajectory.eggsOpened
		Testkit.expectEqual(next(trajectory.eggsBought), nil, "no egg bought")
	end
	Testkit.expectTrue(opened > 0, "no chest egg was opened")
end)

t:test("items with no effect: no egg is worth buying, the trajectory is the run without eggs", function()
	local plain = {}
	for id, def in require("../src/shared/data/items") do
		local copy = table.clone(def)
		copy.effect, copy.value = nil, nil
		copy.power = math.max(copy.power, 1)
		plain[id] = copy
	end
	-- Without the bosses: an egg for a boss's power is worth it (commit E).
	local withEggs, withoutEggs = {}, {}
	giftRun({ items = plain, lastSea = 5, bosses = false }, withEggs)
	giftRun({ items = plain, lastSea = 5, buyEggs = false, bosses = false }, withoutEggs)
	Testkit.expectEqual(table.concat(withEggs, "\n"), table.concat(withoutEggs, "\n"))
end)

t:test("a find with no seat waits; a rebuild's new seat takes it; a replacement waits for the dock", function()
	local data = oneBoat()
	-- The boat's two crew seats full of sailors, a third in the hold.
	ItemsLogic.add(data, "sailor_t", "normal", 2)
	data.ships.ship_1.equipped.crew_1 = { id = "sailor_t", variant = "normal" }
	data.ships.ship_1.equipped.crew_2 = { id = "sailor_t", variant = "normal" }
	ItemsLogic.remove(data, "sailor_t", "normal", 2)
	ItemsLogic.add(data, "sailor_t", "normal")
	Testkit.expectEqual(ReferenceModel.mergeAndEquip(data, "sailor_t", config, CARGO_ITEMS, 0), false)
	-- Rebuilt into a sloop (crew 3): the hold's sailor takes the new seat.
	data.ships.ship_1.class = "sloop"
	Testkit.expectTrue(ReferenceModel.mergeAndEquip(data, "sailor_t", config, CARGO_ITEMS, 0))
	Testkit.expectEqual(data.ships.ship_1.equipped.crew_3.id, "sailor_t")
	-- At sea, a stronger copy can't replace one: it waits for the return.
	local strong = table.clone(CARGO_ITEMS)
	strong.sailor_u = table.clone(CARGO_ITEMS.sailor_t)
	strong.sailor_u.id, strong.sailor_u.value, strong.sailor_u.power = "sailor_u", 0.5, 5
	data.ships.ship_1.voyage = { seaId = 3, departedAt = 0, duration = 120, cargo = 1, event = "nothing" }
	ItemsLogic.add(data, "sailor_u", "normal")
	Testkit.expectEqual(ReferenceModel.mergeAndEquip(data, "sailor_u", config, strong, 0), false)
	data.ships.ship_1.voyage = nil
	Testkit.expectTrue(ReferenceModel.mergeAndEquip(data, "sailor_u", config, strong, 0))
	Testkit.expectEqual(ItemsLogic.count(data, "sailor_u", "normal"), 0)
end)

t:test("eggs are bought where they bring the gate nearer: seas 5-7", function()
	local run = ReferenceModel.run({
		costFn = function(level, seaIndex)
			return CostCurve.upgradePrice(level, seaIndex, config.costCurve)
		end,
		resetLevelsPerSea = true,
		canPurchase = true,
		seedBase = 222,
		trials = 2,
		lastSea = 7,
		cfg = config,
	})
	for _, trajectory in run.trajectories do
		local bought = 0
		for _, count in trajectory.eggsBought do
			bought += count
		end
		Testkit.expectTrue(bought > 0, "no egg bought to sea 7")
		Testkit.expectEqual(trajectory.eggsBought[2], nil, "sea 2's eggs never beat a level")
	end
end)

t:test("a chest of eggs only brings no coins: chest share 0, its eggs opened", function()
	local cfg = table.clone(config)
	cfg.voyage = table.clone(config.voyage)
	cfg.voyage.chestContents = {}
	for chestId in config.voyage.chestContents do
		cfg.voyage.chestContents[chestId] = { { chance = 1, kind = "egg", tier = "basic" } }
	end
	local run = ReferenceModel.run({
		costFn = function(level, seaIndex)
			return CostCurve.upgradePrice(level, seaIndex, cfg.costCurve)
		end,
		resetLevelsPerSea = true,
		canPurchase = true,
		buyEggs = false,
		seedBase = 222,
		trials = 4,
		lastSea = 5,
		cfg = cfg,
	})
	for _, row in run.rows do
		Testkit.expectEqual(row.chestShare, 0, `sea {row.seaIndex}`)
	end
	local opened = 0
	for _, trajectory in run.trajectories do
		opened += trajectory.eggsOpened
	end
	Testkit.expectTrue(opened > 0, "no chest egg opened")
end)

t:test("an item a replacement sends back waits for the ship at sea it beats a weaker one on", function()
	local defs = {}
	for id, power in { weak_t = 1, mid_t = 5, strong_t = 9 } do
		defs[id] = { id = id, kind = "cannon", rarity = "common", seaId = 2, power = power }
	end
	local data = oneBoat()
	data.docks = 2
	data.ships.ship_2 = { class = "boat", equipped = {}, crew = {} }
	data.ships.ship_1.equipped.cannon_1 = { id = "weak_t", variant = "normal" }
	data.ships.ship_1.equipped.cannon_2 = { id = "weak_t", variant = "normal" }
	data.ships.ship_2.equipped.cannon_1 = { id = "mid_t", variant = "normal" }
	data.ships.ship_2.equipped.cannon_2 = { id = "mid_t", variant = "normal" }
	data.ships.ship_1.voyage = { seaId = 2, departedAt = 0, duration = 45, cargo = 1, event = "nothing" }
	ItemsLogic.add(data, "strong_t", "normal")
	local changed, touched = ReferenceModel.mergeAndEquip(data, "strong_t", config, defs, 0)
	Testkit.expectTrue(changed)
	-- The strong one pushed a middle one off ship 2 (at the dock); that one
	-- beats ship 1's weak cannons but ship 1 is at sea: it waits.
	Testkit.expectTrue(touched.mid_t == true, "the middle cannon handled")
	Testkit.expectEqual(ItemsLogic.count(data, "mid_t", "normal"), 1)
	Testkit.expectTrue(ItemsLogic.slotFor(data, "mid_t", "normal", config, defs) ~= nil, "it ranks for a slot")
	data.ships.ship_1.voyage = nil
	ReferenceModel.mergeAndEquip(data, "mid_t", config, defs, 0)
	Testkit.expectEqual(ItemsLogic.count(data, "mid_t", "normal"), 0)
end)

t:test("at every gate no hold copy is left that «Надеть» or a merge would still take", function()
	local run = ReferenceModel.run({
		costFn = function(level, seaIndex)
			return CostCurve.upgradePrice(level, seaIndex, config.costCurve)
		end,
		resetLevelsPerSea = true,
		canPurchase = true,
		seedBase = 222,
		trials = 6,
		lastSea = 8,
		cfg = config,
	})
	for index, trajectory in run.trajectories do
		Testkit.expectEqual(trajectory.missedAtGate, 0, `trajectory {index}`)
	end
end)

-- Commit E: the reference fights the bosses of seas 2-7.
local items = require("../src/shared/data/items")

t:test("an egg's expected power: one cannon of power 100 into an empty seat, s x (0.98 x 100 + 0.02 x 300)", function()
	local data = oneBoat()
	data.seaUnlocked = 3
	local egg = { id = "egg_t", seaId = 3, tier = "basic", pool = { common = { "cannon_s3_common" } } }
	Testkit.expectEqual(items.cannon_s3_common.power, 100)
	local gold = ItemsLogic.power(items.cannon_s3_common, "gold", config)
	Testkit.expectEqual(gold, 300)
	-- The basic egg's common share at luck 1.
	local share = config.eggs.chances.basic.common
	local gain = ReferenceModel.eggPowerGain(data, egg, config, items, 0)
	Testkit.expectClose(gain, share * (0.98 * 100 + 0.02 * 300), 1e-9)
	-- Over a worn one of power 100: only the gold copy adds, 300 - 100.
	data.ships.ship_1.equipped.cannon_1 = { id = "cannon_s3_common", variant = "normal" }
	data.ships.ship_1.equipped.cannon_2 = { id = "cannon_s3_common", variant = "normal" }
	Testkit.expectClose(ReferenceModel.eggPowerGain(data, egg, config, items, 0), share * 0.02 * 200, 1e-9)
end)

t:test("a find that would raise the power and waits for the ship at sea holds back the eggs for a boss", function()
	local data = oneBoat()
	data.seaUnlocked = 3
	data.ships.ship_1.equipped.cannon_1 = { id = "cannon_s2_common", variant = "normal" }
	data.ships.ship_1.equipped.cannon_2 = { id = "cannon_s2_common", variant = "normal" }
	ItemsLogic.add(data, "cannon_s3_common", "normal")
	local waiting = { cannon_s3_common = true }
	Testkit.expectTrue(ReferenceModel.waitingRaisesPower(data, waiting, config, items))
	-- A weaker one waiting raises nothing.
	local weaker = oneBoat()
	weaker.seaUnlocked = 3
	weaker.ships.ship_1.equipped.cannon_1 = { id = "cannon_s3_common", variant = "normal" }
	weaker.ships.ship_1.equipped.cannon_2 = { id = "cannon_s3_common", variant = "normal" }
	ItemsLogic.add(weaker, "cannon_s2_common", "normal")
	Testkit.expectEqual(ReferenceModel.waitingRaisesPower(weaker, { cannon_s2_common = true }, config, items), false)
	Testkit.expectEqual(ReferenceModel.waitingRaisesPower(data, {}, config, items), false)
end)

local function bossRun(trials: number, lastSea: number, seedBase: number?)
	return ReferenceModel.run({
		costFn = function(level, seaIndex)
			return CostCurve.upgradePrice(level, seaIndex, config.costCurve)
		end,
		resetLevelsPerSea = true,
		canPurchase = true,
		seedBase = seedBase or 222,
		trials = trials,
		lastSea = lastSea,
		cfg = config,
	})
end

t:test("eggs for a boss stay a handful: no burst of purchases while finds wait for a dock (seas 3-7)", function()
	-- Seed 270 bought 167 eggs for the sea-7 boss at one moment while its
	-- finds waited for the ships at sea (review of commit E); 20 at most
	-- over seeds 222 now.
	local run = ReferenceModel.run({
		costFn = function(level, seaIndex)
			return CostCurve.upgradePrice(level, seaIndex, config.costCurve)
		end,
		resetLevelsPerSea = true,
		canPurchase = true,
		seedBase = 269,
		trials = 1,
		lastSea = 7,
		cfg = config,
	})
	for _, trajectory in run.trajectories do
		for seaIndex, count in trajectory.bossEggs do
			Testkit.expectTrue(count <= 30, `{count} eggs for the boss in sea {seaIndex}`)
		end
	end
end)

t:test(
	"the sea-2 boss opens 7:59 after the reference's gate 2 (11:00 less the scenario's 3:01), every boss won to sea 4",
	function()
		local run = bossRun(5, 4)
		for _, trajectory in run.trajectories do
			local minute = trajectory.bossWinMinute[2]
			Testkit.expectTrue(minute ~= nil, "the sea-2 boss not won")
			Testkit.expectTrue(minute >= (660 - 181) / 60 - 1e-9, `won {minute} min after gate 2`)
			Testkit.expectTrue(trajectory.bossWinMinute[3] ~= nil, "the sea-3 boss not won")
			Testkit.expectTrue(trajectory.bossValue[3] ~= nil, "no boss coins in sea 3")
		end
	end
)

-- Stage 3 part 5, commit 5.0: the first rainbow merge.
t:test("15 copies of one common: five gold merges, then one rainbow merge counted", function()
	local data = oneBoat()
	ItemsLogic.add(data, "cannon_s2_common", "normal", 15)
	-- No seat for it: the merges alone.
	data.ships.ship_1.equipped.cannon_1 = { id = "cannon_s2_common", variant = "rainbow" }
	data.ships.ship_1.equipped.cannon_2 = { id = "cannon_s2_common", variant = "rainbow" }
	local _, _, rainbows = ReferenceModel.mergeAndEquip(data, "cannon_s2_common", config, items, 0)
	Testkit.expectEqual(rainbows, 1)
	Testkit.expectEqual(data.stats.merges, 6, "five gold merges and one rainbow")
	Testkit.expectEqual(ItemsLogic.count(data, "cannon_s2_common", "normal"), 0)
	Testkit.expectEqual(ItemsLogic.count(data, "cannon_s2_common", "gold"), 0)
	Testkit.expectEqual(ItemsLogic.count(data, "cannon_s2_common", "rainbow"), 1)
end)

-- The minute lies between the gate into the marked sea and the next (a
-- run of 20 trajectories, not one seed: a new k moves single seeds).
local function insideItsSea(trajectory): boolean
	local before, through = 0, 0
	for seaIndex = 1, trajectory.firstRainbowSea do
		local minutes = trajectory.seaMinutes[seaIndex] or math.huge
		if seaIndex < trajectory.firstRainbowSea then
			before += minutes
		end
		through += minutes
	end
	return before <= trajectory.firstRainbowMinute and trajectory.firstRainbowMinute <= through
end

t:test("the reference marks the sea and minute of its first rainbow merge, or neither", function()
	-- With pets and captains in the pools (commits 5.3-5.4) a rainbow by
	-- sea 7 comes to about one trajectory in ten (RunAll: about 20 of 200),
	-- and the first 20 of RunAll's seeds hold none: this run takes RunAll's
	-- trajectories 60-104, which held marks under the k of both commits
	-- (7 with 5.4's, one of them in sea 6) and of 5.5 with the mast's weight
	-- 0.65 (2: 87 in sea 6, 88 in sea 7; 8 of RunAll's 200). If a balance
	-- change leaves it none, rescan RunAll's seeds for a stretch that has
	-- some.
	local run = bossRun(45, 7, 222 + 59)
	local marked = 0
	for _, trajectory in run.trajectories do
		if trajectory.firstRainbowSea ~= nil then
			marked += 1
			Testkit.expectTrue(trajectory.firstRainbowSea <= 7, "marked past the run's last sea")
			Testkit.expectTrue(insideItsSea(trajectory), `minute {trajectory.firstRainbowMinute} outside its sea`)
		else
			Testkit.expectEqual(trajectory.firstRainbowMinute, nil)
		end
	end
	Testkit.expectTrue(marked > 0, "no trajectory of the stretch merged a rainbow by sea 7")
end)

-- Commit 5.1: the same guard for the shop's eggs.
t:test("a find that would raise the income and waits for the ship at sea holds back the shop's eggs", function()
	local data = oneBoat()
	data.seaUnlocked = 3
	data.ships.ship_1.equipped.crew_1 = { id = "crew_sailor_s2_common", variant = "normal" }
	data.ships.ship_1.equipped.crew_2 = { id = "crew_sailor_s2_common", variant = "normal" }
	ItemsLogic.add(data, "crew_sailor_s2_uncommon", "normal")
	Testkit.expectTrue(ReferenceModel.waitingRaisesIncome(data, { crew_sailor_s2_uncommon = true }, config, items))
	-- A find of no income (a cannon) or a weaker one raises nothing.
	ItemsLogic.add(data, "cannon_s3_common", "normal")
	Testkit.expectEqual(ReferenceModel.waitingRaisesIncome(data, { cannon_s3_common = true }, config, items), false)
	local weaker = oneBoat()
	weaker.ships.ship_1.equipped.crew_1 = { id = "crew_sailor_s2_uncommon", variant = "normal" }
	weaker.ships.ship_1.equipped.crew_2 = { id = "crew_sailor_s2_uncommon", variant = "normal" }
	ItemsLogic.add(weaker, "crew_sailor_s2_common", "normal")
	Testkit.expectEqual(
		ReferenceModel.waitingRaisesIncome(weaker, { crew_sailor_s2_common = true }, config, items),
		false
	)
end)

-- Commit 5.2: an egg's expected power counts the boarders' damage.
t:test("an egg of one common boarder into an empty crew seat: power under the share, damage over the fleet", function()
	local data = oneBoat()
	data.seaUnlocked = 5
	data.ships.ship_1.class = "frigate"
	data.ships.ship_1.equipped.cannon_1 = { id = "cannon_s5_common", variant = "normal" } -- 2 500
	local egg = { id = "egg_t", seaId = 5, tier = "basic", pool = { common = { "crew_boarder_s5_common" } } }
	local share = config.eggs.chances.basic.common
	local fleet = 2500
	local normal = 1250 + (fleet + 1250) * 0.01
	local gold = 3750 + (fleet + 3750) * 0.03
	local expected = share * (0.98 * normal + 0.02 * gold)
	Testkit.expectClose(ReferenceModel.eggPowerGain(data, egg, config, items, 0), expected, 1e-9)
	-- Without the damage (the report's comparison): the power alone.
	Testkit.expectClose(
		ReferenceModel.eggPowerGain(data, egg, config, items, 0, true),
		share * (0.98 * 1250 + 0.02 * 3750),
		1e-9
	)
end)

t:test("a rare boarder over a worn common one: power under the share, damage over the old one", function()
	local data = oneBoat()
	data.seaUnlocked = 5
	data.ships.ship_1.class = "frigate"
	data.ships.ship_1.equipped.cannon_1 = { id = "cannon_s5_common", variant = "normal" } -- 2 500
	for n = 1, 6 do
		data.ships.ship_1.equipped[`crew_{n}`] = { id = "crew_boarder_s5_common", variant = "normal" } -- 1 250, +1%
	end
	local fleet, share = 10000, 0.06
	local egg = { id = "egg_t", seaId = 5, tier = "basic", pool = { rare = { "crew_boarder_s5_rare" } } }
	local rare = config.eggs.chances.basic.rare
	-- Normal: power 3 125 over 1 250, damage 0.025 over 0.01.
	local normal = (3125 - 1250) * (1 + share) + (fleet + 3125 - 1250) * (0.025 - 0.01)
	-- Gold: power 9 375 over 1 250, damage 0.075 over 0.01.
	local gold = (9375 - 1250) * (1 + share) + (fleet + 9375 - 1250) * (0.075 - 0.01)
	Testkit.expectClose(
		ReferenceModel.eggPowerGain(data, egg, config, items, 0),
		rare * (0.98 * normal + 0.02 * gold),
		1e-9
	)
	-- A cannon into an empty seat: its power under the boarders' share.
	local cannon = { id = "egg_c", seaId = 5, tier = "basic", pool = { common = { "cannon_s5_common" } } }
	local common = config.eggs.chances.basic.common
	Testkit.expectClose(
		ReferenceModel.eggPowerGain(data, cannon, config, items, 0),
		common * (0.98 * 2500 * (1 + share) + 0.02 * 7500 * (1 + share)),
		1e-9
	)
end)

t:test("the boarders decide a fight only when the bare fleet power falls short of it", function()
	local data = oneBoat()
	data.seaUnlocked = 5
	data.ships.ship_1.class = "frigate"
	data.ships.ship_1.equipped.cannon_1 = { id = "cannon_s5_common", variant = "normal" } -- 2 500
	data.ships.ship_1.equipped.crew_1 = { id = "crew_boarder_s5_mythic", variant = "normal" } -- 12 500, +10%
	-- 15 000 bare, 16 500 effective.
	Testkit.expectTrue(ReferenceModel.decidedByDamage(data, 16000, config, items))
	Testkit.expectEqual(ReferenceModel.decidedByDamage(data, 15000, config, items), false, "bare power enough")
	Testkit.expectEqual(ReferenceModel.decidedByDamage(data, 17000, config, items), false, "not even with them")
	-- In a run: a decided win is a won one.
	local run = bossRun(20, 7)
	for _, trajectory in run.trajectories do
		for seaIndex in trajectory.bossWonByDamage do
			Testkit.expectTrue(trajectory.bossWinMinute[seaIndex] ~= nil, `decided but unbeaten sea {seaIndex}`)
		end
	end
end)

return t
