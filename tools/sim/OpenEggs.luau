-- Simulates egg openings to verify two of CLAUDE.md's stage 1 acceptance
-- criteria: rarity shares match config.eggs.chances, and the pity
-- guarantee triggers for ~10% of players.
--
-- Rarity shares are measured with pityCount frozen at 0 (pity never
-- triggers) so the measurement isolates the raw table odds from the pity
-- mechanic -- otherwise forced pity hits would skew rarities above their
-- configured share. Pity hit rate is measured separately: each simulated
-- player does exactly guaranteeAfter[tier] rolls (pity can't trigger
-- within that span by definition) and we check whether they ever landed
-- legendary-or-rarer; the players who never did are exactly the ones who
-- would receive the guarantee on their next open.

local Eggs = require("../../src/shared/logic/Eggs")
local config = require("../../src/shared/data/config")

local OpenEggs = {}

local TIERS = { "basic", "silver", "gold" }
local OPEN_COUNT = 200000
local PLAYER_COUNT = 20000
local RARITY_TOLERANCE = 0.003 -- 0.3 percentage points absolute
local PITY_TARGET = 0.10
local PITY_TOLERANCE = 0.02 -- "approximately 10%" per CLAUDE.md

local function makeRng(seed: number)
	math.randomseed(seed)
	return {
		NextNumber = function(_self)
			return math.random()
		end,
	}
end

local function isLegendaryOrRarer(rarity: string): boolean
	return rarity == "legendary" or rarity == "mythic" or rarity == "secret"
end

local function simulateRarityDistribution(tier: string, seed: number)
	local rng = makeRng(seed)
	local counts = {}
	local goldenCount = 0
	for _ = 1, OPEN_COUNT do
		local result = Eggs.open(tier, rng, 0, config)
		counts[result.rarity] = (counts[result.rarity] or 0) + 1
		if result.isGolden then
			goldenCount += 1
		end
	end
	return counts, goldenCount
end

local function simulatePityHitRate(tier: string, seed: number)
	local rng = makeRng(seed)
	local guaranteeAfter = config.eggs.pity[tier].guaranteeAfter
	local reachedGuarantee = 0
	for _ = 1, PLAYER_COUNT do
		local pityCount = 0
		local hitTop = false
		for _ = 1, guaranteeAfter do
			local result = Eggs.open(tier, rng, pityCount, config)
			pityCount = result.pityCountNext
			if isLegendaryOrRarer(result.rarity) then
				hitTop = true
			end
		end
		if not hitTop then
			reachedGuarantee += 1
		end
	end
	return reachedGuarantee / PLAYER_COUNT
end

function OpenEggs.run()
	local lines = { "## Eggs: rarity shares and pity guarantee", "" }
	local passed = true

	for _, tier in TIERS do
		local counts, goldenCount = simulateRarityDistribution(tier, 1000 + #tier)
		local expected = config.eggs.chances[tier]

		table.insert(lines, `### {tier} egg (N = {OPEN_COUNT})`)
		table.insert(lines, "")
		table.insert(lines, "| Rarity | Expected | Measured | Delta | OK |")
		table.insert(lines, "| --- | --- | --- | --- | --- |")
		for _, rarity in config.eggs.rarityOrder do
			local expectedShare = expected[rarity]
			local measuredShare = (counts[rarity] or 0) / OPEN_COUNT
			local delta = measuredShare - expectedShare
			local ok = math.abs(delta) <= RARITY_TOLERANCE
			passed = passed and ok
			table.insert(
				lines,
				string.format(
					"| %s | %.3f%% | %.3f%% | %+.3f pp | %s |",
					rarity,
					expectedShare * 100,
					measuredShare * 100,
					delta * 100,
					if ok then "PASS" else "FAIL"
				)
			)
		end
		local secretShare = (counts.secret or 0) / OPEN_COUNT
		local goldenShare = goldenCount / OPEN_COUNT
		table.insert(
			lines,
			string.format(
				"| secret | %.5f%% | %.5f%% | n/a (too rare for a tight bound at this N) | info |",
				config.eggs.secretChance * 100,
				secretShare * 100
			)
		)
		local goldenOk = math.abs(goldenShare - config.eggs.goldenItemChance) <= RARITY_TOLERANCE
		passed = passed and goldenOk
		table.insert(
			lines,
			string.format(
				"| golden bonus | %.3f%% | %.3f%% | %s |",
				config.eggs.goldenItemChance * 100,
				goldenShare * 100,
				if goldenOk then "PASS" else "FAIL"
			)
		)
		table.insert(lines, "")
	end

	table.insert(lines, `### Pity guarantee hit rate (target ~{PITY_TARGET * 100}% of players, N = {PLAYER_COUNT})`)
	table.insert(lines, "")
	table.insert(lines, "| Tier | guaranteeAfter | Measured hit rate | OK |")
	table.insert(lines, "| --- | --- | --- | --- |")
	for _, tier in TIERS do
		local guaranteeAfter = config.eggs.pity[tier].guaranteeAfter
		local hitRate = simulatePityHitRate(tier, 2000 + #tier)
		local ok = math.abs(hitRate - PITY_TARGET) <= PITY_TOLERANCE
		passed = passed and ok
		table.insert(
			lines,
			string.format(
				"| %s | %d | %.2f%% | %s |",
				tier,
				guaranteeAfter,
				hitRate * 100,
				if ok then "PASS" else "FAIL"
			)
		)
	end
	table.insert(lines, "")

	return { markdown = table.concat(lines, "\n"), passed = passed }
end

local result = OpenEggs.run()
print(result.markdown)
print(if result.passed then "OpenEggs: PASS" else "OpenEggs: FAIL")

return {
	run = function()
		return result
	end,
}
