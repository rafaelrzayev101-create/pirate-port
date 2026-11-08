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
		Testkit.expectEqual(on.auroraExpected[trial], 0, "no aurora in the game's seas yet")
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
	-- Sea 3's event swapped for an aurora on a copy of the config.
	local cfg = table.clone(config)
	cfg.seas = table.clone(config.seas)
	cfg.seas[3] = table.clone(config.seas[3])
	cfg.seas[3].firstEntryEvent = "aurora_test"
	cfg.seaEvents = table.clone(config.seaEvents)
	cfg.seaEvents.aurora_test = { reward = { kind = "boost", boost = "aurora", mult = 2, durationMinutes = 600 } }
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

return t
