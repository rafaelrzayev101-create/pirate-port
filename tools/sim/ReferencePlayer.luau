-- SPEC_SYSTEMS §1/§11 simulation 3: the reference player's time to each
-- gate. The model itself (fleet = sum of ships at r units/min each, greedy
-- upgrades, chests) lives in ReferenceModel.luau; this file runs three
-- variants and renders the report section:
--   (a) no purchases at all;
--   (b) the GAME_DESIGN §13 ship-class rule: a new class each sea (levels
--       reset), price CostCurve.upgradePrice (c0 * 1.15^L * 10^(m-1), m =
--       furthest open sea = this sea, rounded up to a whole coin). THIS is
--       the run SPEC_SYSTEMS §11's +/-20% criterion (on the median) is
--       checked against, for seas 2-9 except the owner's expected
--       deviation of seas 6-7 (EXPECTED_DEVIATION_SEAS); sea 1 is checked
--       by the first-minutes scenario with ftueBoost (§11 sim 9), so its
--       row is info only here;
--   (c) comparison only, never tuned: the disproven flat variant
--       (config.disprovenFlatCost, 100 * 1.15^L, no sea scaling), with
--       levels carried across seas.
-- r and c0 are calibrated on seas 2-3 (tools/sim/CalibrateReference.luau);
-- seas 4-9 are the held-out check.

local CostCurve = require("../../src/shared/logic/CostCurve")
local config = require("../../src/shared/data/config")
local ReferenceModel = require("./ReferenceModel")

local ReferencePlayer = {}

local TOLERANCE = 0.20 -- +/-20% per SPEC_SYSTEMS §1
local LAST_SEA_TO_SIMULATE = 9 -- crossing into sea 10, the last gated sea
local FIRST_CHECKED_SEA = 2 -- sea 1 is the FTUE scenario's job
local TRIALS = 200
-- Seas whose time to the next gate is the owner's expected deviation
-- (docs/plans/stage2.md, edit 10, owner question 2): shown with their
-- numbers, outside the verdict, until stage 3's per-sea lever. Every
-- other checked sea, and the time to sea 7, are checked strictly.
local EXPECTED_DEVIATION_SEAS = { [6] = true, [7] = true }
-- The closest fit on seas 2-3 by the median with config's c0
-- (tools/sim/CalibrateReference.luau, 200 trajectories), run here too to
-- compare with config's r.
local CLOSEST_FIT_R = 86

local function renderRun(title: string, run, checkPassFail: boolean): ({ string }, boolean)
	local lines = { `### {title}`, "" }
	table.insert(
		lines,
		"| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | units/min | Chest share | OK (median) |"
	)
	table.insert(lines, "| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |")

	local passed = true
	local expectedNotes = {}
	for _, row in run.rows do
		local expected = checkPassFail and EXPECTED_DEVIATION_SEAS[row.seaIndex] == true
		local checked = checkPassFail and row.seaIndex >= FIRST_CHECKED_SEA and not expected
		local inside = math.abs(row.medianDelta) <= TOLERANCE
		local ok = not checked or inside
		passed = passed and ok
		if expected then
			table.insert(
				expectedNotes,
				string.format(
					"%d -> %d %+.1f%%%s",
					row.seaIndex,
					row.seaIndex + 1,
					row.medianDelta * 100,
					if inside then " (inside +/-20%: the mark can be lifted)" else ""
				)
			)
		end
		table.insert(
			lines,
			string.format(
				"| %d -> %d | %.0f | %.1f | %+.1f%% | %.1f | %+.1f%% | %.1f .. %.1f | %.1f | %.1f | %.0f | %.1f%% | %s |",
				row.seaIndex,
				row.seaIndex + 1,
				row.targetMinutes,
				row.measuredMinutes,
				row.delta * 100,
				row.medianMinutes,
				row.medianDelta * 100,
				row.p10Minutes,
				row.p90Minutes,
				row.cargoLevel,
				row.speedLevel,
				row.unitsPerMinute,
				row.chestShare * 100,
				if expected then "expected" elseif not checked then "info" elseif ok then "PASS" else "FAIL"
			)
		)
	end

	local spread = run.cumulativeSpread
	local cumulativeOk = spread ~= nil and math.abs(spread.median - 189) / 189 <= TOLERANCE
	passed = passed and (not checkPassFail or cumulativeOk)
	table.insert(
		lines,
		string.format(
			"Cumulative time to sea 7: mean %.1f min, median %.1f (p10 .. p90 %.1f .. %.1f) (target ~189 min)%s",
			run.cumulativeToSea7 or -1,
			if spread then spread.median else -1,
			if spread then spread.p10 else -1,
			if spread then spread.p90 else -1,
			if checkPassFail then ` -- by the median: {if cumulativeOk then "PASS" else "FAIL"}` else " (info)"
		)
	)
	if checkPassFail then
		table.insert(lines, "")
		table.insert(
			lines,
			`Expected deviation, outside the verdict (owner question 2, docs/plans/stage2.md edit 10; stage 3): {table.concat(
				expectedNotes,
				", "
			)}. The time to sea 7 includes sea 6 -> 7 and is checked strictly.`
		)
	end
	table.insert(lines, "")

	return lines, passed
end

local function driftRow(run, seaIndex: number)
	for _, row in run.rows do
		if row.seaIndex == seaIndex then
			return row
		end
	end
	error(`no row for sea {seaIndex}`)
end

local function savingsRange(withUpgrades, noPurchases): (number, number)
	local low, high = math.huge, -math.huge
	for index, row in withUpgrades.rows do
		if row.seaIndex >= FIRST_CHECKED_SEA then
			local savings = 1 - row.measuredMinutes / noPurchases.rows[index].measuredMinutes
			low, high = math.min(low, savings), math.max(high, savings)
		end
	end
	return low, high
end

function ReferencePlayer.run()
	local function options(costFn, resetLevelsPerSea: boolean, canPurchase: boolean, seedBase: number, cfg: any?)
		return {
			costFn = costFn,
			resetLevelsPerSea = resetLevelsPerSea,
			canPurchase = canPurchase,
			seedBase = seedBase,
			trials = TRIALS,
			lastSea = LAST_SEA_TO_SIMULATE,
			cfg = cfg or config,
		}
	end

	local noPurchases = ReferenceModel.run(options(function()
		return math.huge
	end, true, false, 111))

	-- In sea n the reference player's furthest open sea is n.
	local shipClassModel = ReferenceModel.run(options(function(level, seaIndex)
		return CostCurve.upgradePrice(level, seaIndex, config.costCurve)
	end, true, true, 222))

	local flat = config.disprovenFlatCost
	local flatPersistent = ReferenceModel.run(options(function(level, _seaIndex)
		return math.ceil(CostCurve.cost(level, flat.baseCost, flat.growth))
	end, false, true, 333))

	local savingsLow, savingsHigh = savingsRange(shipClassModel, noPurchases)

	-- Run (b) at the closest fit's r, same seeds.
	local closestCfg = table.clone(config)
	closestCfg.economy = table.clone(config.economy)
	closestCfg.economy.shipUnitsPerMinute = CLOSEST_FIT_R
	local closestFit = ReferenceModel.run(options(function(level, seaIndex)
		return CostCurve.upgradePrice(level, seaIndex, closestCfg.costCurve)
	end, true, true, 222, closestCfg))

	local function seaSavings(seaIndex: number): number
		return 1 - driftRow(shipClassModel, seaIndex).measuredMinutes / driftRow(noPurchases, seaIndex).measuredMinutes
	end
	-- The worse of seas 2 and 3 by the median (the calibration's measure).
	local function worstMedian(run): number
		return math.max(math.abs(driftRow(run, 2).medianDelta), math.abs(driftRow(run, 3).medianDelta))
	end
	local function deltas(run, seaIndex: number): string
		local row = driftRow(run, seaIndex)
		return string.format("%+.1f%% mean / %+.1f%% median", row.delta * 100, row.medianDelta * 100)
	end

	local lines = {
		"## Reference player: time to each gate (SPEC_SYSTEMS §1)",
		"",
		`Each row is over {TRIALS} independent trajectories: the mean (a single`,
		"seed is dominated by chest-luck noise, especially in cheap early seas),",
		"the median and p10 .. p90. The +/-20% check uses the median. Median and",
		"percentiles: the round(p * (n - 1)) + 1-th of the n sorted trajectories",
		"(for n = 200 the median is the upper of the two middle values).",
		"Three runs: (a) no purchases at all; (b) the GAME_DESIGN §13 ship-class",
		"rule (CostCurve.upgradePrice: cost scales x10 per furthest sea, rounded",
		"up to a whole coin, levels reset each sea) -- this is the run",
		"SPEC_SYSTEMS §11's +/-20% criterion is checked against, seas 2-9 except",
		"the expected deviation of seas 6-7 (owner, edit 10); sea 1",
		"is checked by the first-minutes scenario with ftueBoost (§11 sim 9) and",
		"is info only here; (c) comparison only, never tuned -- the disproven flat",
		"variant (100 * 1.15^L) with levels carried across seas.",
		"",
		`Fleet = sum of ships: r={config.economy.shipUnitsPerMinute} units/min per ship at level 0, one ship`,
		"in sea 1, two staggered from sea 2 (SPEC_SYSTEMS §1). r and",
		`c0={config.costCurve.c0} were calibrated on seas 2-3 (tools/sim/CalibrateReference.luau):`,
		"targets: run (b) lands on T(2) and T(3), and its upgrades cut time by",
		"30-40% vs run (a). Seas 4-9 are the held-out check.",
		string.format(
			"Run (b) at r=%d: sea 2 -> 3 %s, sea 3 -> 4 %s; upgrades cut time by %.0f%% / %.0f%% on seas 2 / 3 (by the mean).",
			config.economy.shipUnitsPerMinute,
			deltas(shipClassModel, 2),
			deltas(shipClassModel, 3),
			seaSavings(2) * 100,
			seaSavings(3) * 100
		),
		string.format(
			"The closest fit on seas 2-3 by the median with c0=%d, r=%d (same seeds): sea 2 -> 3 %s, sea 3 -> 4 %s (worst |median| %.1f%% vs %.1f%% at r=%d), held-out sea 6 -> 7 %s, sea 7 -> 8 %s; the owner keeps r=%d (SPEC_SYSTEMS §1, edit 10).",
			config.costCurve.c0,
			CLOSEST_FIT_R,
			deltas(closestFit, 2),
			deltas(closestFit, 3),
			worstMedian(closestFit) * 100,
			worstMedian(shipClassModel) * 100,
			config.economy.shipUnitsPerMinute,
			deltas(closestFit, 6),
			deltas(closestFit, 7),
			config.economy.shipUnitsPerMinute
		),
		"The drift from sea 2 to sea 7 is an open question for stage 3 (SPEC_SYSTEMS §11).",
		string.format(
			"Drift from sea 2 to sea 7 in run (b): %.1f points by the mean, %.1f by the median.",
			(driftRow(shipClassModel, 7).delta - driftRow(shipClassModel, 2).delta) * 100,
			(driftRow(shipClassModel, 7).medianDelta - driftRow(shipClassModel, 2).medianDelta) * 100
		),
		string.format(
			"Upgrades cut time by %.1f%%-%.1f%% vs run (a) over seas 2-9.",
			savingsLow * 100,
			savingsHigh * 100
		),
		"The cargo model (r, smoothed milestones) stays a stand-in until stage 3",
		"ship/plank/power content replaces it with real data.",
		"",
	}

	local noPurchaseLines, _ = renderRun("(a) No purchases", noPurchases, false)
	local shipClassLines, shipClassPassed = renderRun("(b) Ship-class rule (checked)", shipClassModel, true)
	local flatLines, _ =
		renderRun("(c) Disproven flat cost, persistent levels (comparison only)", flatPersistent, false)

	for _, chunk in { noPurchaseLines, shipClassLines, flatLines } do
		for _, line in chunk do
			table.insert(lines, line)
		end
	end

	return { markdown = table.concat(lines, "\n"), passed = shipClassPassed }
end

local result = ReferencePlayer.run()
print(result.markdown)
print(if result.passed then "ReferencePlayer: PASS" else "ReferencePlayer: FAIL")

return {
	run = function()
		return result
	end,
}
