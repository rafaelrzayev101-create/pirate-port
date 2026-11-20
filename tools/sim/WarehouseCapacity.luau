-- The warehouse's capacity by the furthest sea (owner's answer 8; stage 3
-- plan, commit F), shared by tools/sim/WarehouseTable.luau (prints the
-- table) and the report (ReferencePlayer: re-derives it and checks the
-- config holds it, as Ftue checks its tuned numbers).
--
-- A fleet return: the cargo of every ship sailing for one resource, one
-- voyage each, at each departure (ReferenceModel's fleetReturn); a
-- trajectory's largest over the sea. The table (the owner's rule of
-- 2026-11-20, stage 4 M2b: no single trajectory sets the capacity): over
-- 200 trajectories, seeds 444, the larger of two of the second largest
-- and the largest, rounded up to two significant digits, never
-- under the base capacity nor under an earlier sea's (a gate never shrinks
-- the warehouse); sea 10 takes sea 9's (the reference runs to sea 9; a
-- unit's count, not its value, is what the warehouse holds, and seas 9-10
-- share voyage cap, k, slots and items' percents).

local CostCurve = require("../../src/shared/logic/CostCurve")
local ReferenceModel = require("./ReferenceModel")

local WarehouseCapacity = {}

WarehouseCapacity.SEED = 444
WarehouseCapacity.TRIALS = 200
WarehouseCapacity.LAST_SEA = 9

function WarehouseCapacity.roundUp2(x: number): number
	if x <= 0 then
		return 0
	end
	local step = 10 ^ (math.floor(math.log10(x)) - 1)
	return math.ceil(x / step - 1e-9) * step
end

-- Each trajectory's largest fleet return in the sea, sorted; `field`
-- "stormFleetReturn" takes the departures in a storm only (owner,
-- 2026-11-19; stage 4 plan, W1) -- a part of all departures, so never more
-- than the largest over all, and the table (б) by the storm's alone is
-- never above the table (б) by all.
function WarehouseCapacity.largest(run, seaIndex: number, field: string?): { number }
	local values = {}
	for _, trajectory in run.trajectories do
		local value = (trajectory :: any)[field or "fleetReturn"][seaIndex]
		if value ~= nil then
			table.insert(values, value)
		end
	end
	table.sort(values)
	return values
end

-- The p-th share of a sorted list (nearest rank).
function WarehouseCapacity.percentile(sorted: { number }, p: number): number
	if #sorted == 0 then
		return 0
	end
	return sorted[math.clamp(math.ceil(p * #sorted), 1, #sorted)]
end

function WarehouseCapacity.run(cfg, trials: number?, seed: number?)
	return ReferenceModel.run({
		costFn = function(level, sea)
			return CostCurve.upgradePrice(level, sea, cfg.costCurve)
		end,
		resetLevelsPerSea = true,
		canPurchase = true,
		seedBase = seed or WarehouseCapacity.SEED,
		trials = trials or WarehouseCapacity.TRIALS,
		lastSea = WarehouseCapacity.LAST_SEA,
		cfg = cfg,
	})
end

-- What a sea's capacity must hold, from its sorted largest returns: two
-- of the second largest, and the largest once (one «Продать всё» a
-- return, also in a storm -- owner, 2026-11-19). One trajectory alone (a
-- lucky outlier) moves it at most up to the largest return; with no
-- second, the largest alone.
function WarehouseCapacity.need(sorted: { number }): number
	local most = sorted[#sorted] or 0
	local second = sorted[#sorted - 1] or 0
	return math.max(2 * second, most)
end

-- The table for seas 1-10 from a run.
function WarehouseCapacity.tableOf(run, cfg): { number }
	local capacities = {}
	for seaIndex = 1, WarehouseCapacity.LAST_SEA do
		capacities[seaIndex] = math.max(
			cfg.warehouse.capacityPerResource,
			WarehouseCapacity.roundUp2(WarehouseCapacity.need(WarehouseCapacity.largest(run, seaIndex))),
			capacities[seaIndex - 1] or 0
		)
	end
	for seaIndex = WarehouseCapacity.LAST_SEA + 1, #cfg.seas do
		capacities[seaIndex] = capacities[WarehouseCapacity.LAST_SEA]
	end
	return capacities
end

return WarehouseCapacity
