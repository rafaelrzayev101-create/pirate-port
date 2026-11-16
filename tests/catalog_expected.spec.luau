-- The expected basic eggs to a section's threshold (tools/sim/CatalogEggs
-- .expected; stage 3 plan, commit I, reading 8): the cap of a threshold's
-- coins. Exact cases by hand, the precision of the integral, one number of
-- the cap table, the time.
local Testkit = require("./testkit")
local Budget = require("../src/shared/logic/Budget")
local CatalogEggs = require("../tools/sim/CatalogEggs")
local config = require("../src/shared/data/config")
local eggs = require("../src/shared/data/eggs")
local items = require("../src/shared/data/items")

local t = Testkit.new("CatalogExpected")

-- A sea-7 section of the given items, all common, a basic egg of them at
-- `chance` common, no golden drop, no start marks.
local function synthetic(defs: { [string]: any }, chance: number)
	local cfg = table.clone(config)
	cfg.eggs = table.clone(config.eggs)
	cfg.eggs.chances = table.clone(config.eggs.chances)
	cfg.eggs.chances.basic = { common = chance }
	cfg.eggs.goldenItemChance = 0
	cfg.catalog = table.clone(config.catalog)
	cfg.catalog.startMarks = {}
	local pool = {}
	for itemId in defs do
		table.insert(pool, itemId)
	end
	table.sort(pool)
	local eggDefs = { egg_s7_basic = { id = "egg_s7_basic", seaId = 7, tier = "basic", pool = { common = pool } } }
	return cfg, eggDefs
end

local function common(id: string, kind: string)
	return { id = id, kind = kind, rarity = "common", seaId = 7, effect = "cargo", value = 0.01 }
end

t:test("by hand: one item, E = 1 / q; two items, 15 eggs to both, 12.5 with the lazy kind change", function()
	local started = os.clock()
	local one = { a = common("a", "plank") }
	local cfg, eggDefs = synthetic(one, 0.1)
	Testkit.expectClose(CatalogEggs.expected(7, 100, cfg, one, eggDefs, false), 10, 1e-8)
	local two = { a = common("a", "plank"), b = common("b", "mast") }
	cfg, eggDefs = synthetic(two, 0.2)
	-- Each item's copy at q = 0.1 an egg: the later of two, 1 / q + 1 / q - 1 / 2q.
	Testkit.expectClose(CatalogEggs.expected(7, 50, cfg, two, eggDefs, false), 5, 1e-8)
	Testkit.expectClose(CatalogEggs.expected(7, 100, cfg, two, eggDefs, false), 15, 1.5e-8)
	-- With the change: three copies of either make the other -- 2.5 copies
	-- on average at the pair's rate 0.2.
	Testkit.expectClose(CatalogEggs.expected(7, 100, cfg, two, eggDefs, true), 12.5, 1.25e-8)
	-- A change of two copies (cfg.forge.kindInputs): the second copy of
	-- either makes the other -- two copies at 0.2, E = 10.
	local twoInputs = table.clone(cfg)
	twoInputs.forge = table.clone(cfg.forge)
	twoInputs.forge.kindInputs = 2
	Testkit.expectClose(CatalogEggs.expected(7, 100, twoInputs, two, eggDefs, true), 10, 1e-8)
	Testkit.expectTrue(os.clock() - started < 3, "by hand within 3 s")
end)

t:test("a captain is found by its drop only: the kind change doesn't make it", function()
	local defs = {
		a = common("a", "plank"),
		c = { id = "c", kind = "captain", rarity = "common", seaId = 7, effect = "captainMult", value = 0.01 },
	}
	local cfg, eggDefs = synthetic(defs, 0.2)
	Testkit.expectClose(CatalogEggs.expected(7, 100, cfg, defs, eggDefs, true), 15, 1.5e-8)
	Testkit.expectClose(CatalogEggs.expected(7, 100, cfg, defs, eggDefs, false), 15, 1.5e-8)
end)

t:test("the cap table: sea 7 at 30% is half its expected eggs at the shop's price", function()
	local started = os.clock()
	local expected = CatalogEggs.expected(7, 30, config, items, eggs)
	local price = Budget.eggPrice(eggs.egg_s7_basic, config)
	local cap = math.floor(config.catalog.rewards.eggCostShare * expected * price + 0.5)
	Testkit.expectEqual(cap, config.catalog.rewards.eggCapCoins[7][1])
	Testkit.expectEqual(cap, 14_500_978)
	Testkit.expectTrue(os.clock() - started < 3, "within 3 s")
end)

return t
