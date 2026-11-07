-- Grid search for r (config.economy.shipUnitsPerMinute) and c0
-- (config.costCurve.c0), SPEC_SYSTEMS §1. Calibration targets, seas 2-3
-- only: the reference player's run (b) lands on T(2) and T(3), and its
-- upgrades cut time by 30-40% vs the no-purchase run (a). Seas 4-9 are
-- the held-out check in ReferencePlayer, not a target here.
--
-- Usage: lune run tools/sim/CalibrateReference.luau [trials]
-- Prints one row per (r, c0) pair, best first. The +/-20% term of the
-- score is on the median (the criterion since 2026-11-07, owner); the
-- 30-40% savings term stays on the mean, as ReferencePlayer reports it.
-- The mean delta of each sea is printed next to the median. 200
-- trajectories by default: medians need them. Changes nothing on disk.

local process = require("@lune/process")
local CostCurve = require("../../src/shared/logic/CostCurve")
local config = require("../../src/shared/data/config")
local ReferenceModel = require("./ReferenceModel")

local TRIALS = tonumber(process.args[1]) or 200
local R_VALUES = { 70, 72, 74, 76, 78, 80, 82, 84, 86, 88, 90, 95, 100 }
local C0_VALUES = { 5, 8, 10, 12, 15, 20 }
local CALIBRATION_SEAS = { 2, 3 }

local function withParams(r: number, c0: number)
	local cfg = table.clone(config)
	cfg.economy = table.clone(config.economy)
	cfg.economy.shipUnitsPerMinute = r
	cfg.costCurve = table.clone(config.costCurve)
	cfg.costCurve.c0 = c0
	return cfg
end

print(`{TRIALS} trajectories per pair`)
local results = {}
for _, r in R_VALUES do
	for _, c0 in C0_VALUES do
		local cfg = withParams(r, c0)
		local withUpgrades = ReferenceModel.run({
			costFn = function(level, seaIndex)
				return CostCurve.upgradePrice(level, seaIndex, cfg.costCurve)
			end,
			resetLevelsPerSea = true,
			canPurchase = true,
			seedBase = 222,
			trials = TRIALS,
			lastSea = 3,
			cfg = cfg,
		})
		local noPurchases = ReferenceModel.run({
			costFn = function()
				return math.huge
			end,
			resetLevelsPerSea = true,
			canPurchase = false,
			seedBase = 111,
			trials = TRIALS,
			lastSea = 3,
			cfg = cfg,
		})
		local worst, savingsText, savingsPenalty = 0, {}, 0
		for _, sea in CALIBRATION_SEAS do
			local row = withUpgrades.rows[sea]
			worst = math.max(worst, math.abs(row.medianDelta))
			local savings = 1 - row.measuredMinutes / noPurchases.rows[sea].measuredMinutes
			table.insert(savingsText, string.format("%.0f%%", savings * 100))
			savingsPenalty += math.max(0, 0.30 - savings) + math.max(0, savings - 0.40)
		end
		table.insert(results, {
			r = r,
			c0 = c0,
			score = worst + savingsPenalty,
			text = string.format(
				"r=%3d c0=%3d | mean: sea1 %+6.1f%% sea2 %+6.1f%% sea3 %+6.1f%% | median: sea1 %+6.1f%% sea2 %+6.1f%% sea3 %+6.1f%% | savings %s",
				r,
				c0,
				withUpgrades.rows[1].delta * 100,
				withUpgrades.rows[2].delta * 100,
				withUpgrades.rows[3].delta * 100,
				withUpgrades.rows[1].medianDelta * 100,
				withUpgrades.rows[2].medianDelta * 100,
				withUpgrades.rows[3].medianDelta * 100,
				table.concat(savingsText, " / ")
			),
		})
	end
end

table.sort(results, function(a, b)
	return a.score < b.score
end)
for _, row in results do
	print(row.text)
end
