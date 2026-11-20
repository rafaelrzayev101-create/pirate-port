-- Stage 4 plan, the early estimate: the reference's `server` option
-- (ReferenceModel) and the storm goal's statistics (tools/sim/ServerEvents).
-- The server's events act from 10:00 of play only (the plan's reading 2),
-- on the scenario's clock (reading 16); the storms are the reference's
-- since the owner's answer 24 (S2b), `storms = false` turns them off.
local Testkit = require("./testkit")
local ReferenceModel = require("../tools/sim/ReferenceModel")
local ServerEvents = require("../tools/sim/ServerEvents")
local config = require("../src/shared/data/config")

local t = Testkit.new("ServerEvents")

local QUIET = config.ftue.quietEvents.untilSeconds
local TRIALS, SEED, LAST_SEA = 3, 222, 3

-- The storms reach the reference from about gate 3 (10:00 on the
-- scenario's clock), so the storm tests run further, to gate 6, on more
-- trajectories: a lone player reaches few goals of a short storm.
local STORM_LAST_SEA, STORM_TRIALS = 5, 12

local function run(name: string, lastSea: number?)
	local trials = if lastSea == STORM_LAST_SEA then STORM_TRIALS else TRIALS
	return ReferenceModel.run(ServerEvents.options(ServerEvents.OPTIONS[name], trials, SEED, lastSea or LAST_SEA))
end

-- 10:00 on the scenario's clock: the reference's sea-1 lag behind the
-- scenario's gate 2 added (ReferenceModel's quietUntil).
local function scenarioQuiet(trajectory): number
	return QUIET + math.max(0, trajectory.seaMinutes[1] * 60 - ReferenceModel.SCENARIO_GATE2_SECONDS)
end

t:test("storms by default: windows and the storm's multiplier only from 10:00 on the scenario's clock", function()
	local result = run("base", STORM_LAST_SEA)
	local windows, departures = 0, 0
	for _, trajectory in result.trajectories do
		local quiet = scenarioQuiet(trajectory)
		Testkit.expectClose(trajectory.serverQuietUntil, quiet, 1e-6)
		Testkit.expectTrue(quiet >= QUIET, `10:00 on the scenario's clock at {quiet}`)
		for _, window in trajectory.stormWindows do
			windows += 1
			Testkit.expectTrue(window.opened >= quiet, `a window opened at {window.opened}`)
			Testkit.expectTrue(window.opened >= window.start, "opened in its storm")
			Testkit.expectTrue(window.goal > 0, "a goal")
		end
		for _, at in trajectory.stormDepartureTimes do
			departures += 1
			Testkit.expectTrue(at >= quiet, `a stormed departure at {at}`)
		end
		Testkit.expectEqual(#trajectory.stormDepartureTimes, trajectory.stormDepartures)
	end
	Testkit.expectTrue(windows > 0, "some storm windows")
	Testkit.expectTrue(departures > 0, "some departures in a storm")
end)

t:test("storms = false: no storm, no window, no goal egg, no storm share", function()
	local result = run("noStorms", STORM_LAST_SEA)
	for _, trajectory in result.trajectories do
		Testkit.expectEqual(trajectory.stormDepartures, 0)
		Testkit.expectEqual(#trajectory.stormWindows, 0)
		Testkit.expectEqual(trajectory.stormGoalEggs, 0)
	end
	for _, row in result.rows do
		Testkit.expectEqual(row.stormShare, 0, `sea {row.seaIndex}`)
	end
	local stormy = run("base", STORM_LAST_SEA)
	local share = 0
	for _, row in stormy.rows do
		share += row.stormShare
	end
	Testkit.expectTrue(share > 0, "the reference's storms bring coins")
end)

t:test("events = false: no storm either (nothing to multiply), with no server option", function()
	local opts = ServerEvents.options(nil :: any, TRIALS, SEED, STORM_LAST_SEA)
	opts.events = false
	local result = ReferenceModel.run(opts)
	for _, trajectory in result.trajectories do
		Testkit.expectEqual(trajectory.stormDepartures, 0)
		Testkit.expectEqual(#trajectory.stormWindows, 0)
		Testkit.expectEqual(trajectory.stormGoalEggs, 0)
	end
end)

t:test("the storm goal: one silver egg per window reached, none for one not reached", function()
	local result = run("base", STORM_LAST_SEA)
	local reached = 0
	for _, trajectory in result.trajectories do
		local own = 0
		for _, window in trajectory.stormWindows do
			Testkit.expectEqual(window.reached, window.sales >= window.goal, `window at {window.start}`)
			own += if window.reached then 1 else 0
		end
		Testkit.expectEqual(trajectory.stormGoalEggs, own)
		reached += own
	end
	Testkit.expectTrue(reached > 0, "some goal reached")
end)

t:test("the storm share: (m - 1) / m of a chest's coins and of a mutation's extra revenue", function()
	-- A wooden chest of 900 coins in a x3 storm: 600 are the storm's.
	local part = ReferenceModel.stormPart("wooden_chest", 3)
	Testkit.expectClose(part, 2 / 3, 1e-12)
	Testkit.expectClose(900 * part, 600, 1e-9)
	-- A golden mutation (x5) selling for 1000 in a x3 storm: of its 800
	-- extra, two thirds.
	Testkit.expectClose(ReferenceModel.stormSaleCoins(1000, 5, part), 1000 * 4 / 5 * 2 / 3, 1e-9)
	-- Outside a storm, "nothing", and a sale without a mutation: none.
	Testkit.expectEqual(ReferenceModel.stormPart("wooden_chest", 1), 0)
	Testkit.expectEqual(ReferenceModel.stormPart("nothing", 3), 0)
	Testkit.expectEqual(ReferenceModel.stormSaleCoins(1000, 1, part), 0)
	Testkit.expectEqual(ReferenceModel.stormSaleCoins(1000, 5, 0), 0)
end)

t:test("Row.stormShare: the mean over trajectories of the storm's coins over the sea's income", function()
	local result = run("base", STORM_LAST_SEA)
	for _, row in result.rows do
		-- Over the trajectories that got through the sea, as the row's mean.
		local sum, count = 0, 0
		for _, trajectory in result.trajectories do
			if trajectory.seaMinutes[row.seaIndex] ~= nil then
				local income = trajectory.income[row.seaIndex] or 0
				sum += if income > 0 then (trajectory.stormValue[row.seaIndex] or 0) / income else 0
				count += 1
			end
		end
		Testkit.expectClose(row.stormShare, sum / math.max(count, 1), 1e-12, `sea {row.seaIndex}`)
	end
end)

t:test("the departure waits while waiting pays: (m - 1) E / (1 + E) of the voyage", function()
	-- E, the voyage events' coins in V: chests 0.133 and mutations 0.152.
	Testkit.expectClose(ServerEvents.eventCoinsPerVoyage(config), 0.285, 1e-9)
	local x3 = table.clone(config)
	x3.storms = table.clone(config.storms)
	x3.storms.eventMult = 3
	Testkit.expectClose(ServerEvents.waitShare(x3), 2 * 0.285 / 1.285, 1e-9)
	x3.storms.eventMult = 4
	Testkit.expectClose(ServerEvents.waitShare(x3), 3 * 0.285 / 1.285, 1e-9)
	Testkit.expectClose(ServerEvents.waitShare(config), ServerEvents.waitShare(x3), 1e-12, "config's x4")
end)

t:test("barrels: none before 10:00 of play", function()
	local result = run("barrels")
	for _, trajectory in result.trajectories do
		local first = trajectory.firstBarrelAt
		Testkit.expectTrue(first ~= nil, "a barrel taken")
		Testkit.expectTrue((first :: number) >= QUIET, `the first barrel at {first}`)
	end
end)

-- S3 and M2: barrels and the market event draw from generators of their
-- own, so a trajectory with barrels or without the market event goes past
-- the same storms as run (b)'s on its seed -- the paired differences then
-- show the variant, not the storms' luck.
t:test("barrels and no market event: the same storms as run (b) in every trajectory", function()
	local base = run("base", STORM_LAST_SEA)
	for _, name in { "barrels", "noMarket" } do
		local other = run(name, STORM_LAST_SEA)
		local compared = 0
		for index, trajectory in base.trajectories do
			local mine, theirs = trajectory.stormStarts, other.trajectories[index].stormStarts
			-- The storms both plays went past (the shorter one's), start for start.
			for k = 1, math.min(#mine, #theirs) do
				Testkit.expectEqual(theirs[k], mine[k], `{name}, trajectory {index}, storm {k}`)
				compared += 1
			end
		end
		Testkit.expectTrue(compared > 0, `{name}: no storm compared`)
	end
end)

-- M2: the market event is the reference's by default (owner's answer 29),
-- from 10:00 on the scenario's clock, on a shared market of a sea open to
-- the player; `marketEvent = false` turns it off.
t:test("the market event: by default, from 10:00 on the scenario's clock, on an open shared market", function()
	local result = run("base", STORM_LAST_SEA)
	local starts = 0
	for index, trajectory in result.trajectories do
		for _, start in trajectory.marketEventStarts do
			starts += 1
			Testkit.expectTrue(
				start.at >= scenarioQuiet(trajectory) - 1e-6,
				`trajectory {index}: an event at {start.at}`
			)
			local seaId = nil
			for n, sea in config.seas do
				if sea.resourceId == start.resourceId then
					seaId = n
				end
			end
			Testkit.expectTrue(
				seaId ~= nil and config.seas[seaId].marketScope == "server",
				`{start.resourceId}: a shared market`
			)
			Testkit.expectTrue((seaId :: number) <= start.seaUnlocked, `{start.resourceId}: an open sea`)
		end
	end
	Testkit.expectTrue(starts > 0, "no market event")
	local off = run("noMarket", STORM_LAST_SEA)
	for index, trajectory in off.trajectories do
		Testkit.expectEqual(#trajectory.marketEventStarts, 0, `trajectory {index}: an event with marketEvent = false`)
		for sea, value in trajectory.marketEventValue do
			Testkit.expectEqual(value, 0, `trajectory {index}, sea {sea}: market event coins`)
		end
	end
end)

t:test("a crowd of 1: the same trajectories as no option", function()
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

t:test("run (b)'s windows and storm departures on the variants' horizon (gate LAST_SEA + 1)", function()
	-- Run (b) goes to gate 10; the section counts it as far as the
	-- variants go, so its lines compare with theirs.
	local long = ReferenceModel.run(ServerEvents.options({}, TRIALS, SEED, 9))
	local short = ReferenceModel.run(ServerEvents.options({}, TRIALS, SEED, ServerEvents.LAST_SEA))
	local shortWindows, shortDepartures = 0, 0
	for _, trajectory in short.trajectories do
		shortWindows += #trajectory.stormWindows
		shortDepartures += trajectory.stormDepartures
	end
	Testkit.expectEqual(#ServerEvents.windowsOf(long.trajectories), shortWindows)
	local longDepartures = 0
	for _, trajectory in long.trajectories do
		local horizon = ServerEvents.horizonOf(trajectory)
		for _, at in trajectory.stormDepartureTimes do
			longDepartures += if at <= horizon then 1 else 0
		end
	end
	Testkit.expectEqual(longDepartures, shortDepartures)
end)

t:test("the departure waits for the storm: only from 10:00, and more departures in storms", function()
	local plain = run("base", STORM_LAST_SEA)
	local waiting = run("stormWait", STORM_LAST_SEA)
	local waits, plainStorm, waitStorm = 0, 0, 0
	for index, trajectory in waiting.trajectories do
		waits += trajectory.stormWaits
		waitStorm += trajectory.stormDepartures
		plainStorm += plain.trajectories[index].stormDepartures
		for _, at in trajectory.stormDepartureTimes do
			Testkit.expectTrue(at >= scenarioQuiet(trajectory), `a stormed departure at {at}`)
		end
	end
	Testkit.expectTrue(waits > 0, "some departures waited")
	Testkit.expectTrue(waitStorm > plainStorm, `{waitStorm} departures in storms, {plainStorm} without waiting`)
end)

return t
