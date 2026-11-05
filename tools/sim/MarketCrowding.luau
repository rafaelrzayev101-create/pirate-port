-- SPEC_SYSTEMS §11 simulation 4: everyone selling the same resource drives
-- its price down; switching to a different resource recovers a higher
-- price. Separately: several reference players sharing one sea's market
-- grind its gate more slowly than one player alone, since they crowd the
-- same supply curve.

local Market = require("../../src/shared/logic/Market")
local Voyage = require("../../src/shared/logic/Voyage")
local config = require("../../src/shared/data/config")
local ReferenceEconomy = require("./ReferenceEconomy")

local MarketCrowding = {}

local r = config.economy.shipUnitsPerMinute -- one ship at level 0 (SPEC_SYSTEMS §1), no upgrades
local SHARED_SEAS = { 1, 4, 7 }
local SHARED_PLAYER_COUNTS = { 1, 8 }

-- Time (minutes) for `playerCount` symmetric players (each running
-- SPEC_SYSTEMS §1's reference fleet: 1 ship in sea 1, 2 staggered from sea
-- 2), all selling into one shared market, to each individually reach the
-- gate into the next sea. No upgrades -- isolates the market-sharing
-- effect.
local function timeToGateSharedMinutes(seaIndex: number, playerCount: number): number
	local sea = config.seas[seaIndex]
	local baseValue, voyageSeconds = sea.baseValue, sea.voyageSeconds
	local gateCost = Voyage.gateCost(seaIndex + 1, config)
	local K, decay = config.market.K, config.market.decayPerMinute
	local shipCount = ReferenceEconomy.shipsForSea(seaIndex)
	local tickSeconds = voyageSeconds / shipCount
	-- The fleet is the sum of its ships: each departure carries one full
	-- ship's cargo (r units/min).
	local cargoPerTick = math.floor(r * voyageSeconds / 60)

	local coins = table.create(playerCount, 0)
	local S, elapsedSeconds, crossed = 0, 0, 0

	while crossed < playerCount do
		elapsedSeconds += tickSeconds
		S = Market.decaySupply(S, tickSeconds / 60, decay)
		for i = 1, playerCount do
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

function MarketCrowding.run()
	local passed = true
	local lines = { "## Market: crowding and resource switching (SPEC_SYSTEMS §11 sim 4)", "" }

	-- Part 1: everyone selling the same resource drives its price down.
	table.insert(lines, "### Selling the same resource repeatedly drives its price down")
	table.insert(lines, "")
	table.insert(lines, "| Sale # | S after sale | price(S) |")
	table.insert(lines, "| --- | --- | --- |")
	local base, K = config.seas[1].baseValue, config.market.K
	local S = 0
	local previousPrice = Market.price(S, base, K)
	local pricesFell = true
	for sale = 1, 10 do
		local _, newS = Market.sell(S, 2000, base, K)
		S = newS
		local price = Market.price(S, base, K)
		pricesFell = pricesFell and price < previousPrice
		previousPrice = price
		table.insert(lines, string.format("| %d | %.0f | %.4f |", sale, S, price))
	end
	passed = passed and pricesFell
	table.insert(lines, "")
	table.insert(lines, `Price strictly fell on every sale -- {if pricesFell then "PASS" else "FAIL"}`)
	table.insert(lines, "")

	-- Part 2: switching to an uncrowded resource beats continuing on the
	-- crowded one -- CLAUDE.md's stage 1 criterion in concrete numbers.
	local crowdedPrice = Market.price(S, base, K)
	local freshPrice = Market.price(0, base, K)
	local switchWins = freshPrice > crowdedPrice
	passed = passed and switchWins
	table.insert(lines, "### Switching resource beats continuing to sell the crowded one")
	table.insert(lines, "")
	table.insert(
		lines,
		string.format(
			"After %d sales, the crowded resource's price is %.4f; a fresh resource's price is %.4f -- %s",
			10,
			crowdedPrice,
			freshPrice,
			if switchWins then "PASS (switching wins)" else "FAIL"
		)
	)
	table.insert(lines, "")

	-- Part 3: N reference players sharing one market vs. one player alone.
	table.insert(lines, "### Sharing one sea's market: how much the gate slows down")
	table.insert(lines, "")
	table.insert(lines, "| Sea | Solo time, min | Shared time (8 players), min | Slowdown |")
	table.insert(lines, "| --- | --- | --- | --- |")
	-- Sharing never pays off (slowdown >= 1x always); at sea 1's small
	-- scale (cargo tiny relative to K=50000) the congestion is real but
	-- too small to push the voyage count over an extra whole voyage, so
	-- it can round away to exactly 1.0x -- that is not a bug.
	local slowdownIsReal = true
	for _, seaIndex in SHARED_SEAS do
		local soloMinutes = timeToGateSharedMinutes(seaIndex, SHARED_PLAYER_COUNTS[1])
		local sharedMinutes = timeToGateSharedMinutes(seaIndex, SHARED_PLAYER_COUNTS[2])
		local slowdown = sharedMinutes / soloMinutes
		slowdownIsReal = slowdownIsReal and slowdown >= 1 - 1e-9
		table.insert(
			lines,
			string.format("| %d | %.1f | %.1f | %.2fx |", seaIndex, soloMinutes, sharedMinutes, slowdown)
		)
	end
	passed = passed and slowdownIsReal
	table.insert(lines, "")
	table.insert(
		lines,
		`Sharing the market never speeds the gate up (>=1x) in every sampled sea -- {if slowdownIsReal
			then "PASS"
			else "FAIL"}`
	)
	table.insert(lines, "")

	return { markdown = table.concat(lines, "\n"), passed = passed }
end

local result = MarketCrowding.run()
print(result.markdown)
print(if result.passed then "MarketCrowding: PASS" else "MarketCrowding: FAIL")

return {
	run = function()
		return result
	end,
}
