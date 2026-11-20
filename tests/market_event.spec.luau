-- The market event (SPEC_SYSTEMS §7; stage 4 plan, M2, reading 5): x2 to a
-- shared resource's base for 20 minutes once an hour.
local Testkit = require("./testkit")
local Market = require("../src/shared/logic/Market")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local Warehouse = require("../src/shared/logic/Warehouse")
local config = require("../src/shared/data/config")

local t = Testkit.new("MarketEvent")

local QUIET = config.ftue.quietEvents.untilSeconds
local T0 = 1_800_000_000
local E = config.market.event

local function fixedRng(value: number)
	return {
		NextNumber = function(_self)
			return value
		end,
	}
end

local function seller(playSeconds: number, units: number)
	local data = ProfileSchema.template()
	data.stats.playSeconds = playSeconds
	data.flags.ftueBoostEnded = true
	data.seaUnlocked = 2
	data.warehouse.banana = { units = units, goldUnits = 0, rainbowUnits = 0 }
	return data
end

t:test(
	"x2 to the base: sea 2, S = 0, q = 1000 -- 2 x 5 x 50 000 x ln(1.02) = 9 901.3; S after it 1000, not doubled",
	function()
		local ok, result = Warehouse.sell(seller(QUIET, 1000), 0, "banana", 1000, T0, config, E.multiplier)
		Testkit.expectTrue(ok)
		Testkit.expectClose(result.revenue, 2 * 5 * 50000 * math.log(1.02), 1e-6)
		Testkit.expectClose(result.revenue, 9901.3, 0.05)
		Testkit.expectEqual(result.newS, 1000)
	end
)

t:test("a seller before 10:00 of play gets x1; with the caravan x3 it's x6", function()
	local plain = 5 * 50000 * math.log(1.02)
	local _, quiet = Warehouse.sell(seller(QUIET - 1, 1000), 0, "banana", 1000, T0, config, E.multiplier)
	Testkit.expectClose(quiet.revenue, plain, 1e-6)
	local data = seller(QUIET, 1000)
	data.boosts.caravan = { mult = 3, expiresAt = T0 + 60 }
	local _, both = Warehouse.sell(data, 0, "banana", 1000, T0, config, E.multiplier)
	Testkit.expectClose(both.revenue, 6 * plain, 1e-6)
end)

t:test("candidates: shared markets only, of seas open to a player past 10:00; none -- no event", function()
	Testkit.expectEqual(
		#Market.eventCandidates({ { playSeconds = QUIET, seaUnlocked = 1 } }, config),
		0,
		"fish is a player's own"
	)
	local two = Market.eventCandidates({ { playSeconds = QUIET, seaUnlocked = 2 } }, config)
	Testkit.expectEqual(#two, 1)
	Testkit.expectEqual(two[1], "banana")
	local quietOnly = Market.eventCandidates({
		{ playSeconds = QUIET, seaUnlocked = 2 },
		{ playSeconds = QUIET - 1, seaUnlocked = 5 },
	}, config)
	Testkit.expectEqual(#quietOnly, 1, "sea 5 only open to a player before 10:00")
	Testkit.expectEqual(Market.pickEventResource(fixedRng(0.5), {}), nil)
	local state = Market.newEventState(fixedRng(0), T0, config)
	Testkit.expectEqual(Market.advanceEvent(state, fixedRng(0.5), T0, {}, config), false, "no candidate: no event")
	Testkit.expectEqual(state.nextAt, T0 + E.everyMinutes * 60, "it waits for the next hour")
	Testkit.expectEqual((Market.eventNow(state, T0)), nil)
end)

t:test("the clock: the first uniform(0, 60) min after the start, 20 min long, then once an hour", function()
	local state = Market.newEventState(fixedRng(0.5), T0, config)
	Testkit.expectEqual(state.nextAt, T0 + 30 * 60)
	local candidates = { "banana", "pearl" }
	Testkit.expectEqual(Market.advanceEvent(state, fixedRng(0.9), T0 + 30 * 60 - 1, candidates, config), false)
	Testkit.expectEqual(Market.advanceEvent(state, fixedRng(0.9), T0 + 30 * 60, candidates, config), true)
	Testkit.expectEqual(Market.eventMult(state, "pearl", T0 + 30 * 60, config), E.multiplier)
	Testkit.expectEqual(Market.eventMult(state, "banana", T0 + 30 * 60, config), 1, "another resource")
	local resourceId, left = Market.eventNow(state, T0 + 40 * 60)
	Testkit.expectEqual(resourceId, "pearl")
	Testkit.expectEqual(left, 10 * 60)
	Testkit.expectEqual(Market.eventMult(state, "pearl", T0 + 50 * 60, config), 1, "over after 20 min")
	Testkit.expectEqual(state.nextAt, T0 + 90 * 60, "the next an hour after")
end)

t:test(
	"the warehouse's price: x2 (now and a minute ago) only for a player past 10:00 on the event's resource",
	function()
		local now, before = Market.shownPrice(4.9, 5.0, "banana", "banana", true, config)
		Testkit.expectClose(now :: number, 9.8, 1e-9)
		Testkit.expectClose(before :: number, 10.0, 1e-9, "a minute ago too: the event's jump draws no arrow")
		local quietNow, quietBefore = Market.shownPrice(4.9, 5.0, "banana", "banana", false, config)
		Testkit.expectEqual(quietNow, 4.9, "before 10:00 the market as it is")
		Testkit.expectEqual(quietBefore, 5.0)
		local otherNow = Market.shownPrice(4.9, 5.0, "pearl", "banana", true, config)
		Testkit.expectEqual(otherNow, 4.9, "another resource's event")
		Testkit.expectEqual((Market.shownPrice(nil, 5.0, "banana", "banana", true, config)), nil)
	end
)

return t
