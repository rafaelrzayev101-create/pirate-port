-- Calibration of the server storms' length (owner's answer 24 of the
-- stage 4 plan, S2b): the reference gets the storms, and their share of
-- its income stays within 10-15%, as the chests' does. The owner's levers
-- are the storm's event multiplier and its length; the interval (15-20 min
-- start to start) and the gate prices stay. The rule (plan, reading 16):
-- x3 first (the documents' number), then -- when after the k refit x3
-- doesn't hold +/-20% or §11 sim 8 -- x4 by the same rule (S2b: x4); for a
-- multiplier (the argument, config's by default) the length goes in half
-- minutes from 4 to 7.5 (half the shortest interval: a storm stays the
-- exception), the one whose mean share over seas 3-9 is nearest the band's
-- middle, 12.5%. The share of a sea is ReferenceModel's
-- Row.stormShare (of a departure in a storm with an event, the storm's
-- (mult - 1) / mult of its chests' coins and of its mutation's extra
-- revenue, over the sea's income -- the chests' share counts their coins
-- the same way). The reference's run (b) on seeds 444, 50 trajectories
-- (the owner's rule of 2026-11-16: fitting on 50 seeds). The k of the
-- classes are config's: after a change of the storms they are fitted
-- again (CalibrateReference), this is run once more at them, and RunAll
-- checks the band on the report's seeds.
--
-- Usage: lune run tools/sim/CalibrateStorms.luau [trials] [mult]
-- Prints each length's shares and the pick; changes nothing on disk (the
-- number goes into config.storms by hand).

local process = require("@lune/process")
local CostCurve = require("../../src/shared/logic/CostCurve")
local config = require("../../src/shared/data/config")
local ReferenceModel = require("./ReferenceModel")

local SEED = 444
local FIRST_SEA, LAST_SEA = 3, 9
local TARGET = 0.125
local FROM, TO, STEP = 4, 7.5, 0.5

local trials = tonumber(process.args[1]) or 50
local mult = tonumber(process.args[2]) or config.storms.eventMult

-- The storm share of each sea 3-9 at `minutes` (and `stormMult`), their
-- mean, and the spread over trajectories of a trajectory's mean over them.
local function shares(stormMult: number, minutes: number, count: number): ({ number }, number, ReferenceModel.Spread)
	local cfg = table.clone(config)
	cfg.storms = table.clone(config.storms)
	cfg.storms.eventMult = stormMult
	cfg.storms.durationMinutes = minutes
	local run = ReferenceModel.run({
		costFn = function(level, sea)
			return CostCurve.upgradePrice(level, sea, cfg.costCurve)
		end,
		resetLevelsPerSea = true,
		canPurchase = true,
		seedBase = SEED,
		trials = count,
		lastSea = LAST_SEA,
		cfg = cfg,
	})
	local list, sum = {}, 0
	for seaIndex = FIRST_SEA, LAST_SEA do
		list[seaIndex] = run.rows[seaIndex].stormShare
		sum += list[seaIndex]
	end
	local means = {}
	for _, trajectory in run.trajectories do
		local own, seas = 0, 0
		for seaIndex = FIRST_SEA, LAST_SEA do
			local income = trajectory.income[seaIndex] or 0
			if trajectory.seaMinutes[seaIndex] ~= nil and income > 0 then
				own += (trajectory.stormValue[seaIndex] or 0) / income
				seas += 1
			end
		end
		if seas > 0 then
			table.insert(means, own / seas)
		end
	end
	return list, sum / (LAST_SEA - FIRST_SEA + 1), ReferenceModel.spreadOf(means)
end

print(`{trials} trajectories per length, seeds {SEED}; storm x{mult}; share of income, seas {FIRST_SEA}-{LAST_SEA}`)
local header, rule = { "| Length |" }, { "| --- |" }
for seaIndex = FIRST_SEA, LAST_SEA do
	table.insert(header, ` {seaIndex} |`)
	table.insert(rule, " --- |")
end
print(table.concat(header) .. " Mean | A trajectory's mean: median (p10-p90) |")
print(table.concat(rule) .. " --- | --- |")
local best, bestMean = nil, nil
local minutes = FROM
while minutes <= TO + 1e-9 do
	local list, mean, spread = shares(mult, minutes, trials)
	local cells = { string.format("| %.1f min |", minutes) }
	for seaIndex = FIRST_SEA, LAST_SEA do
		table.insert(cells, string.format(" %.1f%% |", list[seaIndex] * 100))
	end
	print(
		table.concat(cells)
			.. string.format(
				" %.1f%% | %.1f%% (%.1f-%.1f%%) |",
				mean * 100,
				spread.median * 100,
				spread.p10 * 100,
				spread.p90 * 100
			)
	)
	if bestMean == nil or math.abs(mean - TARGET) < math.abs(bestMean - TARGET) then
		best, bestMean = minutes, mean
	end
	minutes += STEP
end
print(
	string.format(
		"Pick: x%g, %.1f min -- mean %.1f%% (nearest %.1f%%; band 10-15%%)",
		mult,
		best :: number,
		(bestMean :: number) * 100,
		TARGET * 100
	)
)
