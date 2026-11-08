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

t:test("a gift's worth: M of the sea, eggs at their price, luck nothing, the chest at V = 10 M", function()
	local rng = stub({ 0 })
	Testkit.expectClose(ReferenceModel.giftValue({ kind = "coins", minutesOfIncome = 6 }, 3, rng, config), 49995, 1e-6)
	Testkit.expectClose(ReferenceModel.giftValue({ kind = "coins", minutesOfIncome = 3 }, 1, rng, config), 999.9, 1e-6)
	Testkit.expectClose(
		ReferenceModel.giftValue({ kind = "egg", tier = "basic", count = 3 }, 4, rng, config),
		41662.5,
		1e-6
	)
	Testkit.expectClose(
		ReferenceModel.giftValue({ kind = "egg", tier = "basic", count = 1 }, 2, rng, config),
		555.5,
		1e-6
	)
	Testkit.expectEqual(
		ReferenceModel.giftValue({ kind = "luck_boost", multiplier = 2, durationMinutes = 10 }, 3, rng, config),
		0
	)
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

t:test("a table of luck gifts only leaves the trajectory as it was", function()
	local cfg = table.clone(config)
	cfg.timeGifts = {
		{ minutes = 2, kind = "luck_boost", multiplier = 2, durationMinutes = 10 },
		{ minutes = 14, kind = "luck_boost", multiplier = 2, durationMinutes = 10 },
	}
	local with, without = {}, {}
	giftRun({ timeGifts = true, cfg = cfg, lastSea = 4 }, with)
	giftRun({ cfg = cfg, lastSea = 4 }, without)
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

return t
