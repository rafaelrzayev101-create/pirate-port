-- Calibration of the ship classes' cargo factor k (stage 3 plan, part 1,
-- decision 6; SPEC_SYSTEMS §1, §11 sim 3): for seas 3-9 in order, a
-- bisection on k of the sea's class on [0.25, 4], 12 steps, rounded to
-- 0.01, so that the reference player's median time to the next gate lands
-- on T(n). Seeds 444, 50 trajectories (the owner's rule of 2026-11-16:
-- fitting on 50 seeds, 200 for the final report only; commit K); the
-- +/-20% verdict is on the report's seeds 222, 200 trajectories
-- (ReferencePlayer), so it is not met by construction.
-- Sea 2 is the boat's (k = 1 for good) and is not fitted. The class of sea
-- 10 takes sea 9's k (validate). r = 84 and c0 = 10 stay (owner).
--
-- Without the bosses of seas 2-7 (commit E): a sea's boss opens T(n)
-- after its gate and pays 10 M(n), about 10 / T(n) of the next gate, so a
-- trajectory slower than T(n) gets it before its gate. That caps a sea's
-- median near T(n) whatever k is, and a bisection onto T(n) with them
-- sinks k until the rebuild stops paying (the sloop at 0.87: §11 sim 8
-- failed). k is the ships' lever, fitted without the bosses; the report
-- checks the +/-20% with them.
--
-- Usage: lune run tools/sim/CalibrateReference.luau [trials] [fromSea]
-- Prints the k of each class and the median of its sea at it; changes
-- nothing on disk (the numbers go into config.shipClasses by hand).
-- fromSea (default 3) skips the earlier seas, whose k a change in a later
-- sea can't move: a sea's time is from its own gate.

local process = require("@lune/process")
local CostCurve = require("../../src/shared/logic/CostCurve")
local Ships = require("../../src/shared/logic/Ships")
local config = require("../../src/shared/data/config")
local ReferenceModel = require("./ReferenceModel")

local TRIALS = tonumber(process.args[1]) or 50
local FROM_SEA = tonumber(process.args[2]) or 3
local SEED = 444
-- The floor 0.25 (0.5 until commit 5.1): the engines of seas 7+ sped seas
-- 8-9 past the old floor (SPEC_SYSTEMS §11 sim 3: the reserve lever).
local LOW, HIGH, STEPS = 0.25, 4, 12

local cfg = table.clone(config)
cfg.shipClasses = {}
for classId, def in config.shipClasses do
	cfg.shipClasses[classId] = table.clone(def)
end

local function medianOf(seaIndex: number): number
	local run = ReferenceModel.run({
		costFn = function(level, sea)
			return CostCurve.upgradePrice(level, sea, cfg.costCurve)
		end,
		resetLevelsPerSea = true,
		canPurchase = true,
		seedBase = SEED,
		trials = TRIALS,
		lastSea = seaIndex,
		cfg = cfg,
		bosses = false,
	})
	return run.rows[seaIndex].medianMinutes
end

print(`{TRIALS} trajectories per step, seeds {SEED}`)
print("| Sea | Class | k | Median, min | T(n) | Delta |")
print("| --- | --- | --- | --- | --- | --- |")
for seaIndex = FROM_SEA, 9 do
	local classId = Ships.classForSea(seaIndex, cfg)
	local target = cfg.seas[seaIndex + 1].gateTimeMinutesRef
	local lo, hi = LOW, HIGH
	for _ = 1, STEPS do
		local mid = (lo + hi) / 2
		cfg.shipClasses[classId].cargoFactor = mid
		if medianOf(seaIndex) > target then
			lo = mid
		else
			hi = mid
		end
	end
	local k = math.floor((lo + hi) / 2 * 100 + 0.5) / 100
	cfg.shipClasses[classId].cargoFactor = k
	local median = medianOf(seaIndex)
	print(
		string.format(
			"| %d | %s | %.2f | %.1f | %.0f | %+.1f%% |",
			seaIndex,
			classId,
			k,
			median,
			target,
			(median - target) / target * 100
		)
	)
end
