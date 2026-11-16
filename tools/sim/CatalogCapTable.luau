-- The cap of the book's section rewards (stage 3 plan, commit I, reading
-- 8; the owner's cap of 2026-11-16): for every launch sea n and threshold,
-- eggCostShare x E[basic eggs of sea n to the threshold] x the basic egg's
-- shop price, rounded (CatalogEggs.expected: Poissonized, the lazy kind
-- change in seas from forge.opensAtSea). The game reads the table from
-- config.catalog.rewards.eggCapCoins; RunAll re-derives it and checks it.
--
-- Usage: CATALOG_CAP_PRINT=1 lune run tools/sim/CatalogCapTable.luau (prints
-- the table; required as a module it prints nothing).

local Budget = require("../../src/shared/logic/Budget")
local CatalogEggs = require("./CatalogEggs")

local CatalogCapTable = {}

-- The table and, per sea and threshold, the expectation it came from.
function CatalogCapTable.derive(cfg, itemDefs, eggDefs): ({ { number } }, { { number } })
	local caps, expectations = {}, {}
	for seaId = 1, cfg.launchLastSea do
		local price = Budget.eggPrice(eggDefs[`egg_s{seaId}_basic`], cfg)
		caps[seaId], expectations[seaId] = {}, {}
		for index, pct in cfg.catalog.rewards.thresholds do
			local expected = CatalogEggs.expected(seaId, pct, cfg, itemDefs, eggDefs)
			expectations[seaId][index] = expected
			caps[seaId][index] = math.floor(cfg.catalog.rewards.eggCostShare * expected * price + 0.5)
		end
	end
	return caps, expectations
end

-- The table as config's Luau text.
function CatalogCapTable.text(caps: { { number } }): string
	local lines = { "eggCapCoins = {" }
	for _, row in caps do
		local cells = {}
		for _, coins in row do
			table.insert(cells, tostring(coins))
		end
		table.insert(lines, `\t\{ {table.concat(cells, ", ")} },`)
	end
	table.insert(lines, "},")
	return table.concat(lines, "\n")
end

if require("@lune/process").env.CATALOG_CAP_PRINT == "1" then
	local config = require("../../src/shared/data/config")
	local caps =
		CatalogCapTable.derive(config, require("../../src/shared/data/items"), require("../../src/shared/data/eggs"))
	print(CatalogCapTable.text(caps))
end

return CatalogCapTable
