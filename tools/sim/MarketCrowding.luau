-- SPEC_SYSTEMS §11 simulation 4: everyone selling the same resource drives
-- its price down; switching to a different resource recovers a higher
-- price; on sea 2, the first shared market (sea 1's fish is each
-- player's own). How much a crowd of players sharing a market slows each
-- sea is ServerEvents' section (stage 4 plan, M1): reference players with
-- items in step, instead of this file's old fleet without levels.

local Market = require("../../src/shared/logic/Market")
local config = require("../../src/shared/data/config")

local MarketCrowding = {}

local FIRST_SHARED_SEA = 2

function MarketCrowding.run()
	local passed = true
	local lines = { "## Market: crowding and resource switching (SPEC_SYSTEMS §11 sim 4)", "" }

	-- Part 1: everyone selling the same resource drives its price down.
	table.insert(lines, "### Selling the same resource repeatedly drives its price down")
	table.insert(lines, "")
	table.insert(
		lines,
		`Sea {FIRST_SHARED_SEA} ({config.seas[FIRST_SHARED_SEA].resourceId}), the first shared market (marketScope "{config.seas[FIRST_SHARED_SEA].marketScope}").`
	)
	table.insert(lines, "")
	table.insert(lines, "| Sale # | S after sale | price(S) |")
	table.insert(lines, "| --- | --- | --- |")
	local base, K = config.seas[FIRST_SHARED_SEA].baseValue, config.market.K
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

	-- Part 3 (crowds of players sharing a market) is ServerEvents' section
	-- from stage 4 (plan, M1): reference players with items, not the
	-- fleet without levels this file ran before.
	table.insert(
		lines,
		"Crowds of players on one market: the next section (ServerEvents), reference players with items."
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
