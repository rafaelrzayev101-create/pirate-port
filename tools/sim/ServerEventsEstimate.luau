-- Stage 4 plan, «Ранняя оценка (до кода)»: every variant of
-- tools/sim/ServerEvents in the pool of tools/sim/Parallel, then the
-- table of the plan's findings 1-3:
--   lune run tools/sim/ServerEventsEstimate.luau [trials] [seed] [--jobs J]
-- (default 200 trials on the reference's seeds 222, as run (b)). Prints
-- per variant and sea the median minutes against T(n) and against the
-- reference (variant "base": run (b), with its storms since the owner's
-- answer 24; "noStorms" without them), p10-p90, the minutes to sea 7, the
-- barrels' and the market event's share of income, and the storm's goal: one
-- player, by sea, 1 / 3 / 8 players at random points of their play
-- (draws from an LCG on seed 444), and N players in step in one sea (the
-- crowd N variant's own share: their windows are the same).

local process = require("@lune/process")
local Parallel = require("./Parallel")
local ServerEvents = require("./ServerEvents")

local positional = {}
for index, value in process.args do
	if value ~= "--jobs" and process.args[index - 1] ~= "--jobs" then
		table.insert(positional, value)
	end
end
local trials = tonumber(positional[1]) or 200
local seed = tonumber(positional[2]) or 222
local GOAL_SEED, GOAL_DRAWS, GOAL_PLAYERS = 444, 20000, { 1, 3, 8 }

local started = os.clock()
local jobs = {}
for _, name in ServerEvents.VARIANTS do
	table.insert(jobs, { module = "ServerEvents", key = `{name}|{trials}|{seed}`, cost = 1 })
end
local results = Parallel.run(jobs, Parallel.jobCount(process.args)).ServerEvents
local function result(name: string)
	return results[`{name}|{trials}|{seed}`]
end

local LAST = ServerEvents.LAST_SEA
local base = result("base")
print(`ServerEventsEstimate: {trials} trajectories, seed {seed}, lastSea {LAST}`)
print("Median minutes by sea (vs T(n) / vs base); to sea 7 median (p10-p90)")
for _, name in ServerEvents.VARIANTS do
	local r = result(name)
	local cells = {}
	for sea = 2, LAST do
		local row = r.seas[sea]
		table.insert(
			cells,
			string.format(
				"%7.2f %+6.1f%% %+6.1f%%",
				row.median,
				100 * (row.median / row.target - 1),
				100 * (row.median / base.seas[sea].median - 1)
			)
		)
	end
	local c = r.toSea7
	print(string.format("%-11s %s | %6.1f (%.0f-%.0f)", name, table.concat(cells, " |"), c.median, c.p10, c.p90))
end
print("p10-p90 by sea")
for _, name in ServerEvents.VARIANTS do
	local r = result(name)
	local cells = {}
	for sea = 2, LAST do
		table.insert(cells, string.format("%6.1f-%-6.1f", r.seas[sea].p10, r.seas[sea].p90))
	end
	print(string.format("%-11s %s", name, table.concat(cells, " ")))
end
-- "base" has the market event since M2 (the reference's), "barrels" too.
for _, name in { "base", "barrels", "solo" } do
	local r = result(name)
	local cells = {}
	for sea = 2, LAST do
		table.insert(
			cells,
			string.format(
				"sea %d barrels %.1f%% market %.1f%%",
				sea,
				100 * r.barrel[sea] / r.income[sea],
				100 * r.market[sea] / r.income[sea]
			)
		)
	end
	print(`share of income, {name}: {table.concat(cells, ", ")}`)
end
print(`storm departures: base {result("base").stormDepartures}, solo {result("solo").stormDepartures}`)
print("Storm goal (10 M per present player; sales during the storm)")
for _, name in { "base", "solo", "crowd3solo", "crowd8solo" } do
	local stats = ServerEvents.goalStats(result(name).windows, GOAL_PLAYERS, GOAL_DRAWS, GOAL_SEED)
	print(
		string.format(
			"%s: %d windows; sales/goal median %.2f p10 %.2f p90 %.2f; reached by the window's own player(s) %.1f%%",
			name,
			stats.count,
			stats.median,
			stats.p10,
			stats.p90,
			100 * stats.reached
		)
	)
	local cells = {}
	for sea = 1, LAST do
		local s = stats.bySea[sea]
		if s ~= nil then
			table.insert(cells, string.format("%d: %.2f (%.0f%%, n=%d)", sea, s.median, 100 * s.reached, s.count))
		end
	end
	print(`  by sea: {table.concat(cells, ", ")}`)
	local together = {}
	for _, count in GOAL_PLAYERS do
		table.insert(together, string.format("%d players %.1f%%", count, 100 * stats.together[count]))
	end
	print(`  at random points of their play: {table.concat(together, ", ")}`)
end
print(string.format("seconds %.0f", os.clock() - started))
