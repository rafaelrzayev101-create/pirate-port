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
local OPEN_COUNT = 1000000 -- SPEC_SYSTEMS §11 sim 1: a million opens per egg.
local SIGMA_TOLERANCE = 4 -- 4 standard deviations, per SPEC_SYSTEMS §11 sim 1.
local PLAYER_COUNT = 100000 -- SPEC_SYSTEMS §11 sim 2: a hundred thousand players.
local PITY_TARGET = 0.10
local PITY_TOLERANCE = 0.02 -- "approximately 10%" per CLAUDE.md

-- Binomial standard deviation for a share with true probability `p` over
-- `n` draws, so the pass bound scales with how rare the rarity actually is
-- instead of using one flat percentage-point cutoff for every row.
local function binomialStdDev(p: number, n: number): number
	return math.sqrt(p * (1 - p) / n)
end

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

-- Pity now fires at pityCount >= guaranteeAfter - 1 (Eggs.open, per
-- SPEC_SYSTEMS §4), so it is the guaranteeAfter-th open itself that gets
-- forced. Rolling only guaranteeAfter - 1 NATURAL opens keeps pity from
-- triggering inside this loop; whoever never lands legendary-or-rarer in
-- those opens is exactly who the guarantee would catch on their very next
-- (the guaranteeAfter-th) open.
local function simulatePityHitRate(tier: string, seed: number)
	local rng = makeRng(seed)
	local guaranteeAfter = config.eggs.pity[tier].guaranteeAfter
	local reachedGuarantee = 0
	for _ = 1, PLAYER_COUNT do
		local pityCount = 0
		local hitTop = false
		for _ = 1, guaranteeAfter - 1 do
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

-- Commit K: each tier's shares and pity are a job of tools/sim/Parallel
-- on its own seed (costs: seconds here, the dearest first).
local PITY_COST = { basic = 115, silver = 30, gold = 10 }
function OpenEggs.jobs(): { { module: string, key: string, cost: number } }
	local list = {}
	for _, tier in TIERS do
		table.insert(list, { module = "OpenEggs", key = `rarity:{tier}`, cost = 3 })
		table.insert(list, { module = "OpenEggs", key = `pity:{tier}`, cost = PITY_COST[tier] })
	end
	return list
end

function OpenEggs.job(key: string): any
	local kind, tier = string.match(key, "^(%a+):(%a+)$")
	assert(tier ~= nil and table.find(TIERS, tier) ~= nil, `OpenEggs: no job {key}`)
	if kind == "rarity" then
		local counts, goldenCount = simulateRarityDistribution(tier, 1000 + #tier)
		return { counts = counts, golden = goldenCount }
	end
	assert(kind == "pity", `OpenEggs: no job {key}`)
	return simulatePityHitRate(tier, 2000 + #tier)
end

-- The section; `results` (by job key) from Parallel.run, or computed here.
function OpenEggs.run(results: { [string]: any }?)
	local function got(key: string): any
		local value = if results ~= nil then results[key] else nil
		if value == nil then
			value = OpenEggs.job(key)
		end
		return value
	end
	local lines = { "## Eggs: rarity shares and pity guarantee", "" }
	local passed = true

	for _, tier in TIERS do
		local shares = got(`rarity:{tier}`)
		local counts, goldenCount = shares.counts, shares.golden
		local expected = config.eggs.chances[tier]

		table.insert(lines, `### {tier} egg (N = {OPEN_COUNT})`)
		table.insert(lines, "")
		table.insert(lines, "| Rarity | Expected | Measured | Delta (4sigma bound) | OK |")
		table.insert(lines, "| --- | --- | --- | --- | --- |")
		for _, rarity in config.eggs.rarityOrder do
			local expectedShare = expected[rarity]
			local measuredShare = (counts[rarity] or 0) / OPEN_COUNT
			local delta = measuredShare - expectedShare
			local bound = SIGMA_TOLERANCE * binomialStdDev(expectedShare, OPEN_COUNT)
			local ok = math.abs(delta) <= bound
			passed = passed and ok
			table.insert(
				lines,
				string.format(
					"| %s | %.3f%% | %.3f%% | %+.3f pp (4sigma=%.3fpp) | %s |",
					rarity,
					expectedShare * 100,
					measuredShare * 100,
					delta * 100,
					bound * 100,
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
		local goldenBound = SIGMA_TOLERANCE * binomialStdDev(config.eggs.goldenItemChance, OPEN_COUNT)
		local goldenOk = math.abs(goldenShare - config.eggs.goldenItemChance) <= goldenBound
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
		local hitRate = got(`pity:{tier}`)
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

return OpenEggs
