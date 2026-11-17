-- Stage 4 plan, the early estimate: the reference's `server` option
-- (ReferenceModel) and the storm goal's statistics (tools/sim/ServerEvents).
-- The server's events act from 10:00 of play only (the plan's reading 2),
-- and with every event off the option changes nothing.
local Testkit = require("./testkit")
local ReferenceModel = require("../tools/sim/ReferenceModel")
local ServerEvents = require("../tools/sim/ServerEvents")
local config = require("../src/shared/data/config")

local t = Testkit.new("ServerEvents")

local QUIET = config.ftue.quietEvents.untilSeconds
local TRIALS, SEED, LAST_SEA = 3, 222, 3

local function run(name: string)
	return ReferenceModel.run(ServerEvents.options(ServerEvents.OPTIONS[name], TRIALS, SEED, LAST_SEA))
end

t:test("storms: windows and the x3 only from 10:00 of play", function()
	local result = run("storm")
	local windows, departures = 0, 0
	for _, trajectory in result.trajectories do
		for _, window in trajectory.stormWindows do
			windows += 1
			Testkit.expectTrue(window.start >= QUIET, `a window at {window.start}`)
			Testkit.expectTrue(window.goal > 0, "a goal")
		end
		for _, at in trajectory.stormDepartureTimes do
			departures += 1
			Testkit.expectTrue(at >= QUIET, `a stormed departure at {at}`)
		end
		Testkit.expectEqual(#trajectory.stormDepartureTimes, trajectory.stormDepartures)
	end
	Testkit.expectTrue(windows > 0, "some storm windows")
	Testkit.expectTrue(departures > 0, "some departures in a storm")
end)

t:test("barrels: none before 10:00 of play", function()
	local result = run("barrels")
	for _, trajectory in result.trajectories do
		local first = trajectory.firstBarrelAt
		Testkit.expectTrue(first ~= nil, "a barrel taken")
		Testkit.expectTrue((first :: number) >= QUIET, `the first barrel at {first}`)
	end
end)

t:test("a crowd of 1 without events: the same trajectories as no option", function()
	local off = ReferenceModel.run(ServerEvents.options(nil :: any, TRIALS, SEED, LAST_SEA))
	local one = ReferenceModel.run(ServerEvents.options({ crowd = 1 }, TRIALS, SEED, LAST_SEA))
	for index, trajectory in off.trajectories do
		for sea = 1, LAST_SEA do
			Testkit.expectEqual(one.trajectories[index].seaMinutes[sea], trajectory.seaMinutes[sea], `sea {sea}`)
		end
	end
end)

t:test("goalStats: shares alone, by sea and together", function()
	-- Two windows reach their goal alone, two don't; together any two of
	-- them reach it when the sales cover both goals.
	local windows = { { 2, 15, 10 }, { 2, 5, 10 }, { 3, 30, 10 }, { 3, 1, 10 } }
	local stats = ServerEvents.goalStats(windows, { 1, 4 }, 2000, 444)
	Testkit.expectEqual(stats.count, 4)
	Testkit.expectClose(stats.reached, 0.5, 1e-12)
	Testkit.expectClose(stats.bySea[2].reached, 0.5, 1e-12)
	Testkit.expectClose(stats.bySea[3].reached, 0.5, 1e-12)
	-- One player: about half the draws.
	Testkit.expectTrue(math.abs(stats.together[1] - 0.5) < 0.05, `one player {stats.together[1]}`)
	-- Four draws reach together at least when the 30 is among them.
	Testkit.expectTrue(stats.together[4] > 0.5, `four players {stats.together[4]}`)
end)

t:test("a run stopped at an earlier sea: the same trajectories up to its gate", function()
	-- RunAll compares the crowds (lastSea 7) with run (b) (lastSea 9): up
	-- to the earlier run's last gate both make the same moves.
	local short = ReferenceModel.run(ServerEvents.options(nil :: any, TRIALS, SEED, 3))
	local long = ReferenceModel.run(ServerEvents.options(nil :: any, TRIALS, SEED, 4))
	for index, trajectory in short.trajectories do
		for sea = 1, 3 do
			Testkit.expectEqual(long.trajectories[index].seaMinutes[sea], trajectory.seaMinutes[sea], `sea {sea}`)
		end
	end
end)

t:test("the departure waits for the storm: only from 10:00, and more departures in storms", function()
	local plain = run("storm")
	local waiting = run("stormWait")
	local waits, plainStorm, waitStorm = 0, 0, 0
	for index, trajectory in waiting.trajectories do
		waits += trajectory.stormWaits
		waitStorm += trajectory.stormDepartures
		plainStorm += plain.trajectories[index].stormDepartures
		for _, at in trajectory.stormDepartureTimes do
			Testkit.expectTrue(at >= QUIET, `a stormed departure at {at}`)
		end
	end
	Testkit.expectTrue(waits > 0, "some departures waited")
	Testkit.expectTrue(waitStorm > plainStorm, `{waitStorm} departures in storms, {plainStorm} without waiting`)
end)

return t
