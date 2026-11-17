-- SPEC_SYSTEMS §11 simulation 5: how much +/-20% to K (market depth) and
-- to the decay rate shifts time-to-gate. No pass/fail target is given for
-- the shifts themselves -- only the direction is checked: a deeper market
-- (bigger K) or faster decay should never make the gate slower, and a
-- shallower market or slower decay should never make it faster.

local Market = require("../../src/shared/logic/Market")
local Voyage = require("../../src/shared/logic/Voyage")
local Ships = require("../../src/shared/logic/Ships")
local config = require("../../src/shared/data/config")
local ReferenceEconomy = require("./ReferenceEconomy")

local Sensitivity = {}

local SAMPLE_SEAS = { 1, 4, 7 }
-- A solo reference player barely dents a K=50000 market by design (SPEC_SYSTEMS
-- §1), so +/-20% to K or decay is invisible to them. 8 players sharing one
-- market (the fleet without levels that MarketCrowding ran before stage 4)
-- is where it actually shows up.
local SHARED_PLAYER_COUNT = 8

-- No-upgrade time (minutes) for SHARED_PLAYER_COUNT symmetric players,
-- sharing one market, to each afford the gate into seaIndex + 1, under the
-- given K and decayPerMinute (retention factor, e.g. 0.95).
local function timeToGateMinutes(seaIndex: number, K: number, decayPerMinute: number): number
	local sea = config.seas[seaIndex]
	local baseValue, voyageSeconds = sea.baseValue, sea.voyageSeconds
	local gateCost = Voyage.gateCost(seaIndex + 1, config)
	local shipCount = ReferenceEconomy.shipsForSea(seaIndex)
	local tickSeconds = voyageSeconds / shipCount
	-- The fleet is the sum of its ships: each departure carries one full
	-- ship's cargo -- the sea's class in its own sea at level 0, r x k
	-- units/min (Ships.baseCargo; stage 3 plan, part 1, decision 5).
	local cargoPerTick = math.floor(Ships.baseCargo(Ships.classForSea(seaIndex, config), seaIndex, config) + 1e-9)

	local coins = table.create(SHARED_PLAYER_COUNT, 0)
	local S, elapsedSeconds, crossed = 0, 0, 0
	while crossed < SHARED_PLAYER_COUNT do
		elapsedSeconds += tickSeconds
		S = Market.decaySupply(S, tickSeconds / 60, decayPerMinute)
		for i = 1, SHARED_PLAYER_COUNT do
			if coins[i] < gateCost then
				local revenue, newS = Market.sell(S, cargoPerTick, baseValue, K)
				S = newS
				coins[i] += revenue
				if coins[i] >= gateCost then
					crossed += 1
				end
			end
		end
	end
	return elapsedSeconds / 60
end

local function renderVariant(
	title: string,
	K: number,
	decayPerMinute: number,
	baselineBySea: { [number]: number }
): ({ string }, { [number]: number })
	local lines = { `### {title} (K={K}, decayPerMinute={decayPerMinute})`, "" }
	table.insert(lines, "| Sea | Time, min | vs baseline |")
	table.insert(lines, "| --- | --- | --- |")
	local bySea = {}
	for _, seaIndex in SAMPLE_SEAS do
		local minutes = timeToGateMinutes(seaIndex, K, decayPerMinute)
		bySea[seaIndex] = minutes
		local baseline = baselineBySea[seaIndex]
		local deltaText = if baseline
			then string.format("%+.1f%%", (minutes - baseline) / baseline * 100)
			else "(baseline)"
		table.insert(lines, string.format("| %d | %.2f | %s |", seaIndex, minutes, deltaText))
	end
	table.insert(lines, "")
	return lines, bySea
end

function Sensitivity.run()
	local baseK, baseDecay = config.market.K, config.market.decayPerMinute
	local baseDecayRate = 1 - baseDecay

	local baselineLines, baseline = renderVariant("Baseline", baseK, baseDecay, {})

	local kUpLines, kUp = renderVariant("K +20% (deeper market)", baseK * 1.2, baseDecay, baseline)
	local kDownLines, kDown = renderVariant("K -20% (shallower market)", baseK * 0.8, baseDecay, baseline)
	local decayUpLines, decayUp =
		renderVariant("Decay rate +20% (faster decay)", baseK, 1 - baseDecayRate * 1.2, baseline)
	local decayDownLines, decayDown =
		renderVariant("Decay rate -20% (slower decay)", baseK, 1 - baseDecayRate * 0.8, baseline)

	local passed = true
	for _, seaIndex in SAMPLE_SEAS do
		-- Deeper market / faster decay: never slower than baseline.
		passed = passed and kUp[seaIndex] <= baseline[seaIndex] + 1e-9
		passed = passed and decayUp[seaIndex] <= baseline[seaIndex] + 1e-9
		-- Shallower market / slower decay: never faster than baseline.
		passed = passed and kDown[seaIndex] >= baseline[seaIndex] - 1e-9
		passed = passed and decayDown[seaIndex] >= baseline[seaIndex] - 1e-9
	end

	local lines = {
		"## Sensitivity: +/-20% to K and to decay rate (SPEC_SYSTEMS §11 sim 5)",
		"",
	}
	for _, chunk in { baselineLines, kUpLines, kDownLines, decayUpLines, decayDownLines } do
		for _, line in chunk do
			table.insert(lines, line)
		end
	end
	table.insert(
		lines,
		`Direction check -- bigger K / faster decay never slower, smaller K / slower decay never faster: {if passed
			then "PASS"
			else "FAIL"}`
	)
	table.insert(lines, "")

	return { markdown = table.concat(lines, "\n"), passed = passed }
end

local result = Sensitivity.run()
print(result.markdown)
print(if result.passed then "Sensitivity: PASS" else "Sensitivity: FAIL")

return {
	run = function()
		return result
	end,
}
