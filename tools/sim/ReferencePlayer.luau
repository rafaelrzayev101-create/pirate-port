-- SPEC_SYSTEMS §1/§11 simulation 3: the reference player's time to each
-- gate. The model itself (fleet = sum of ships at r units/min each, greedy
-- upgrades, chests) lives in ReferenceModel.luau; this file runs three
-- variants and renders the report section:
--   (a) no purchases at all;
--   (b) the GAME_DESIGN §13 ship-class rule: a new class each sea (levels
--       reset), price CostCurve.upgradePrice (c0 * 1.15^L * 10^(m-1), m =
--       furthest open sea = this sea, rounded up to a whole coin). THIS is
--       the run SPEC_SYSTEMS §11's +/-20% criterion is checked against, for
--       seas 2-9; sea 1 is checked by the first-minutes scenario with
--       ftueBoost (§11 sim 9), so its row is info only here;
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

local function renderRun(title: string, run, checkPassFail: boolean): ({ string }, boolean)
	local lines = { `### {title}`, "" }
	table.insert(
		lines,
		"| Sea -> gate | Target T(n), min | Measured, min | Delta | Cargo L | Speed L | units/min | Chest share | OK |"
	)
	table.insert(lines, "| --- | --- | --- | --- | --- | --- | --- | --- | --- |")

	local passed = true
	for _, row in run.rows do
		local checked = checkPassFail and row.seaIndex >= FIRST_CHECKED_SEA
		local ok = not checked or math.abs(row.delta) <= TOLERANCE
		passed = passed and ok
		table.insert(
			lines,
			string.format(
				"| %d -> %d | %.0f | %.1f | %+.1f%% | %.1f | %.1f | %.0f | %.1f%% | %s |",
				row.seaIndex,
				row.seaIndex + 1,
				row.targetMinutes,
				row.measuredMinutes,
				row.delta * 100,
				row.cargoLevel,
				row.speedLevel,
				row.unitsPerMinute,
				row.chestShare * 100,
				if not checked then "info" elseif ok then "PASS" else "FAIL"
			)
		)
	end

	local cumulativeOk = run.cumulativeToSea7 ~= nil and math.abs(run.cumulativeToSea7 - 189) / 189 <= TOLERANCE
	passed = passed and (not checkPassFail or cumulativeOk)
	table.insert(
		lines,
		string.format(
			"Cumulative time to sea 7: %.1f min (target ~189 min)%s",
			run.cumulativeToSea7 or -1,
			if checkPassFail then ` -- {if cumulativeOk then "PASS" else "FAIL"}` else " (info)"
		)
	)
	table.insert(lines, "")

	return lines, passed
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
	local function options(costFn, resetLevelsPerSea: boolean, canPurchase: boolean, seedBase: number)
		return {
			costFn = costFn,
			resetLevelsPerSea = resetLevelsPerSea,
			canPurchase = canPurchase,
			seedBase = seedBase,
			trials = TRIALS,
			lastSea = LAST_SEA_TO_SIMULATE,
			cfg = config,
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

	local lines = {
		"## Reference player: time to each gate (SPEC_SYSTEMS §1)",
		"",
		`Each row is the mean of {TRIALS} independent trajectories (a single seed`,
		"is dominated by chest-luck noise, especially in cheap early seas).",
		"Three runs: (a) no purchases at all; (b) the GAME_DESIGN §13 ship-class",
		"rule (CostCurve.upgradePrice: cost scales x10 per furthest sea, rounded",
		"up to a whole coin, levels reset each sea) -- this is the run",
		"SPEC_SYSTEMS §11's +/-20% criterion is checked against, seas 2-9; sea 1",
		"is checked by the first-minutes scenario with ftueBoost (§11 sim 9) and",
		"is info only here; (c) comparison only, never tuned -- the disproven flat",
		"variant (100 * 1.15^L) with levels carried across seas.",
		"",
		`Fleet = sum of ships: r={config.economy.shipUnitsPerMinute} units/min per ship at level 0, one ship`,
		"in sea 1, two staggered from sea 2 (SPEC_SYSTEMS §1). r and",
		`c0={config.costCurve.c0} were calibrated on seas 2-3 (tools/sim/CalibrateReference.luau):`,
		"run (b) matches T(2) and T(3), and its upgrades cut time by 30-40% vs",
		"run (a). Seas 4-9 are the held-out check. The closest fit on seas 2-3,",
		"r=80 (-3.2% / +2.7%), put held-out sea 7 at +21.6%; the owner chose",
		"r=84 (-7.0% / -0.4%), which keeps every sea inside +/-20%. The drift",
		"of ~23 points from sea 2 to sea 7 at any r is an open question for",
		"stage 3 (SPEC_SYSTEMS §11).",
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
