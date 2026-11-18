-- Stage 4 plan, S1: the server's storms (Storms) and their reach into a
-- departure (Departures -> Ships.send -> VoyageEvents.roll).
local Testkit = require("./testkit")
local Storms = require("../src/shared/logic/Storms")
local Departures = require("../src/shared/logic/Departures")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local ReferenceModel = require("../tools/sim/ReferenceModel")
local config = require("../src/shared/data/config")
local items = require("../src/shared/data/items")

local t = Testkit.new("Storms")

local MIN, MAX = config.storms.everyMinMinutes * 60, config.storms.everyMaxMinutes * 60
local DURATION = config.storms.durationMinutes * 60
local QUIET = config.ftue.quietEvents.untilSeconds
-- "nothing" in a storm: every other outcome x eventMult (0.600 at x4).
local STORM_NOTHING = 1 - config.storms.eventMult * (1 - config.voyage.eventChances.nothing)
-- Four sigma of a share near STORM_NOTHING over 20 000 departures.
local FOUR_SIGMA = 4 * math.sqrt(STORM_NOTHING * (1 - STORM_NOTHING) / 20000)

t:test("config: SPEC_SYSTEMS §8 numbers, storms never overlap", function()
	Testkit.expectEqual(config.storms.everyMinMinutes, 15)
	Testkit.expectEqual(config.storms.everyMaxMinutes, 20)
	-- x3 and 5 min until the owner's answer 24 (stage 4 plan, S2b;
	-- tools/sim/CalibrateStorms, reading 16).
	Testkit.expectEqual(config.storms.durationMinutes, 4)
	Testkit.expectEqual(config.storms.eventMult, 4)
	Testkit.expectClose(STORM_NOTHING, 0.6, 1e-9)
	Testkit.expectTrue(DURATION < MIN, "a storm ends before the next can start")
end)

t:test("the interval, start to start, is always within 15-20 minutes", function()
	local rng = ReferenceModel.makeLcg(77)
	local state = Storms.newState(rng, 0, config)
	Testkit.expectTrue(state.nextAt >= MIN and state.nextAt <= MAX, `first at {state.nextAt}`)
	local lowest, highest = math.huge, 0
	local previous: number? = nil
	for now = 0, 3600 * 200, 1 do
		if Storms.advance(state, rng, now, config) then
			local started = state.startedAt :: number
			Testkit.expectTrue(
				now - started >= 0 and now - started < 1,
				"starts at its own time, seen within the second"
			)
			if previous ~= nil then
				lowest = math.min(lowest, started - previous)
				highest = math.max(highest, started - previous)
			end
			previous = started
		end
	end
	Testkit.expectTrue(lowest >= MIN - 1 and highest <= MAX + 1, `intervals {lowest}-{highest} s`)
	-- 200 hours: about 690 storms, both ends of the range nearly reached.
	Testkit.expectTrue(lowest < MIN + 30 and highest > MAX - 30, `intervals {lowest}-{highest} s`)
end)

t:test("active, seconds left and the multiplier", function()
	local rng = ReferenceModel.makeLcg(5)
	local state = Storms.newState(rng, 0, config)
	local at = state.nextAt
	Testkit.expectEqual(Storms.eventMult(state, at - 1, config), 1)
	Testkit.expectTrue(not Storms.advance(state, rng, at - 1, config))
	Testkit.expectTrue(Storms.advance(state, rng, at, config))
	Testkit.expectTrue(Storms.active(state, at))
	Testkit.expectEqual(Storms.eventMult(state, at + 10, config), config.storms.eventMult)
	Testkit.expectEqual(Storms.secondsLeft(state, at + 10), DURATION - 10)
	Testkit.expectTrue(not Storms.active(state, at + DURATION))
	Testkit.expectEqual(Storms.secondsLeft(state, at + DURATION), 0)
	Testkit.expectEqual(Storms.eventMult(state, at + DURATION, config), 1)
	Testkit.expectTrue(state.nextAt >= at + MIN and state.nextAt <= at + MAX, "the next from this one's start")
end)

t:test("a stalled loop: the storm starts at its own time", function()
	local rng = ReferenceModel.makeLcg(9)
	local state = Storms.newState(rng, 0, config)
	local due = state.nextAt
	Testkit.expectTrue(Storms.advance(state, rng, due + 100, config))
	Testkit.expectEqual(state.startedAt, due)
	Testkit.expectEqual(Storms.secondsLeft(state, due + 100), DURATION - 100)
end)

-- A player past the first voyage, boat 1 at its dock.
local function profile(playSeconds: number)
	local data = ProfileSchema.template()
	data.stats.voyages = 1
	data.stats.playSeconds = playSeconds
	return data
end

-- `count` departures of one boat (it is reset to Idle after each), with
-- `eventMult`; the share of each outcome.
local function shares(playSeconds: number, eventMult: number, count: number, seed: number): { [string]: number }
	local rng = ReferenceModel.makeLcg(seed)
	local data = profile(playSeconds)
	local tally = {}
	for _ = 1, count do
		-- No chest guarantee: the table's own shares.
		data.ships.ship_1.voyage = nil
		data.chestPity = 0
		local ok = Departures.sendWithRules(data, "ship_1", 1_800_000_000, rng, config, items, nil, eventMult)
		assert(ok, "sent")
		local event = data.ships.ship_1.voyage.event
		tally[event] = (tally[event] or 0) + 1
	end
	for outcome, n in tally do
		tally[outcome] = n / count
	end
	return tally
end

t:test("before 10:00 of play a storm doesn't reach the departure", function()
	local before = shares(QUIET - 1, config.storms.eventMult, 2000, 31)
	Testkit.expectEqual(before.nothing, 1, "the quiet minutes roll nothing")
end)

t:test("from 10:00 a storm's departures roll the storm's table", function()
	-- 20 000 departures: "nothing" STORM_NOTHING against 0.900.
	local storm = shares(QUIET, config.storms.eventMult, 20000, 32)
	Testkit.expectTrue(math.abs(storm.nothing - STORM_NOTHING) < FOUR_SIGMA, `nothing {storm.nothing}`)
	local calm = shares(QUIET, 1, 20000, 33)
	Testkit.expectTrue(math.abs(calm.nothing - 0.900) < 0.009, `nothing {calm.nothing}`)
end)

t:test("chancesNow: a set outcome before 10:00, the storm's table in a storm from 10:00", function()
	local before = profile(QUIET - 1)
	local forced, table1 = Departures.chancesNow(before, config, config.storms.eventMult)
	Testkit.expectEqual(forced, "nothing")
	Testkit.expectEqual(table1, nil)
	local after = profile(QUIET)
	local none, storm = Departures.chancesNow(after, config, config.storms.eventMult)
	Testkit.expectEqual(none, nil)
	Testkit.expectClose((storm :: any).nothing, STORM_NOTHING, 1e-9)
	local _, calm = Departures.chancesNow(after, config, 1)
	Testkit.expectClose((calm :: any).nothing, 0.900, 1e-9)
	-- A Studio test event wins.
	Testkit.expectEqual(Departures.chancesNow(after, config, 3, "gold_chest"), "gold_chest")
end)

-- `count` sends of boat 1 by `send(data, rng)` after resetting it to Idle
-- (no chest guarantee): the share of "nothing".
local function nothingShare(playSeconds: number, count: number, seed: number, send): number
	local rng = ReferenceModel.makeLcg(seed)
	local data = profile(playSeconds)
	local nothing = 0
	for _ = 1, count do
		data.ships.ship_1.voyage = nil
		data.chestPity = 0
		send(data, rng)
		nothing += if data.ships.ship_1.voyage.event == "nothing" then 1 else 0
	end
	return nothing / count
end

t:test("the send on leave and the engine's departure after a claim get the storm too", function()
	local T = 1_800_000_000
	local onLeave = function(data, rng)
		Departures.beforeRelease(data, T, rng, config, items, config.storms.eventMult)
	end
	Testkit.expectTrue(
		math.abs(nothingShare(QUIET, 20000, 41, onLeave) - STORM_NOTHING) < FOUR_SIGMA,
		"on leave, from 10:00"
	)
	Testkit.expectEqual(nothingShare(QUIET - 1, 500, 42, onLeave), 1, "on leave, before 10:00")
	-- An engine's ship leaves again once unloaded (Departures.afterClaim).
	local afterClaim = function(data, rng)
		data.ships.ship_1.class = "ship_of_the_line"
		data.ships.ship_1.equipped.engine_1 = { id = "engine_s7_common", variant = "normal" }
		Departures.afterClaim(data, "ship_1", T, rng, config, items, nil, config.storms.eventMult)
	end
	Testkit.expectTrue(
		math.abs(nothingShare(QUIET, 20000, 43, afterClaim) - STORM_NOTHING) < FOUR_SIGMA,
		"after a claim, from 10:00"
	)
	Testkit.expectEqual(nothingShare(QUIET - 1, 500, 44, afterClaim), 1, "after a claim, before 10:00")
end)

return t
