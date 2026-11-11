-- The book's section rewards (stage 3 plan, part 4, commit H): coins of a
-- share of the next gate at 25 / 50 / 75 / 100%, once each, in whole
-- numbers; at 100% the sea's cosmetic and title, no power.
local Testkit = require("./testkit")
local Catalog = require("../src/shared/logic/Catalog")
local CatalogRewards = require("../src/shared/logic/CatalogRewards")
local Items = require("../src/shared/logic/Items")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local Ships = require("../src/shared/logic/Ships")
local config = require("../src/shared/data/config")
local items = require("../src/shared/data/items")
local eggs = require("../src/shared/data/eggs")

local t = Testkit.new("CatalogRewards")

local T0 = 1_800_000_000

local function ctx()
	return {
		rng = {
			NextNumber = function()
				return 0.5
			end,
		},
		cfg = config,
		eggs = eggs,
		items = items,
		now = T0,
	}
end

-- Marks the first `count` counted rows of sea n's section.
local function fill(data, seaId: number, count: number)
	local marked = 0
	for _, row in Catalog.rows(seaId, items, config) do
		if marked >= count then
			break
		end
		if
			Catalog.counted(items[row.itemId], row.variant, config) and not Catalog.has(data, row.itemId, row.variant)
		then
			Catalog.mark(data, row.itemId, row.variant)
			marked += 1
		end
	end
	return data
end

local function found(data, seaId: number): number
	return (Catalog.progress(data, seaId, items, config))
end

t:test("coins: sea 1 at 25% -- 5% of gate 2 (50); sea 2 at 25% -- 5% of gate 3 (500); sea 7 from gate 8", function()
	Testkit.expectEqual(CatalogRewards.coins(1, 1, config), 50)
	Testkit.expectEqual(CatalogRewards.coins(1, 4, config), 200)
	Testkit.expectEqual(CatalogRewards.coins(2, 1, config), 500)
	Testkit.expectEqual(CatalogRewards.coins(2, 4, config), 2000)
	Testkit.expectEqual(CatalogRewards.coins(7, 1, config), 50_000_000)
	local data = ProfileSchema.template()
	Catalog.startMarks(data, config)
	-- Sea 1: 74 rows, 25% is 18.5 -> 19 in whole numbers.
	fill(data, 1, 18 - found(data, 1))
	Testkit.expectEqual(found(data, 1), 18)
	Testkit.expectEqual(#CatalogRewards.grantDue(data, config, items, ctx()), 0, "18 of 74 is short of 25%")
	fill(data, 1, 1)
	local coinsBefore = data.coins
	local granted = CatalogRewards.grantDue(data, config, items, ctx())
	Testkit.expectEqual(#granted, 1)
	Testkit.expectEqual(granted[1].seaId, 1)
	Testkit.expectEqual(granted[1].pct, 25)
	Testkit.expectEqual(data.coins - coinsBefore, 50)
	Testkit.expectEqual(data.rewards.catalog_s1_25, "claimed")
end)

t:test(
	"once: a second check, a copy migrated (a rejoin) -- nothing more; a jump past two thresholds pays both",
	function()
		local data = ProfileSchema.template()
		fill(data, 2, 27)
		Testkit.expectEqual(#CatalogRewards.grantDue(data, config, items, ctx()), 1)
		Testkit.expectEqual(#CatalogRewards.grantDue(data, config, items, ctx()), 0)
		local ok, back = ProfileSchema.migrate(ProfileSchema.deepCopy(data))
		Testkit.expectTrue(ok)
		Testkit.expectEqual(#CatalogRewards.grantDue(back, config, items, ctx()), 0, "after a rejoin")
		-- 27 -> 81 of 108: 50% and 75% at once.
		fill(back, 2, 54)
		local coinsBefore = back.coins
		local granted = CatalogRewards.grantDue(back, config, items, ctx())
		Testkit.expectEqual(#granted, 2)
		Testkit.expectEqual(back.coins - coinsBefore, 1000 + 1500)
	end
)

t:test(
	"100%: the sea's cosmetic and title, flags and figureheads by turns; the furthest worn; no power, cargo or time",
	function()
		local data = ProfileSchema.template()
		data.ships.ship_1.equipped.plank_1 = { id = "plank_pine", variant = "normal" }
		local power = Items.fleetPower(data, items, config)
		local cargo = Ships.cargoUnits(data, data.ships.ship_1, 1, config, items)
		local duration = Ships.duration(data, data.ships.ship_1, 1, config, items)
		fill(data, 1, 1000)
		fill(data, 2, 1000)
		local coinsBefore = data.coins
		local granted = CatalogRewards.grantDue(data, config, items, ctx())
		Testkit.expectEqual(#granted, 8, "4 thresholds each of seas 1-2")
		Testkit.expectEqual(data.coins - coinsBefore, 50 + 100 + 150 + 200 + 500 + 1000 + 1500 + 2000)
		Testkit.expectEqual(data.cosmetics.flags["1"], true)
		Testkit.expectEqual(data.cosmetics.figureheads["2"], true)
		Testkit.expectEqual(data.cosmetics.titles["1"] and data.cosmetics.titles["2"], true)
		Testkit.expectEqual(CatalogRewards.worn(data, "titles"), 2)
		Testkit.expectEqual(CatalogRewards.worn(data, "flags"), 1)
		Testkit.expectEqual(CatalogRewards.worn(data, "figureheads"), 2)
		Testkit.expectEqual(Items.fleetPower(data, items, config), power)
		Testkit.expectEqual(Ships.cargoUnits(data, data.ships.ship_1, 1, config, items), cargo)
		Testkit.expectEqual(Ships.duration(data, data.ships.ship_1, 1, config, items), duration)
		for seaId, kind in config.catalog.cosmetics do
			Testkit.expectEqual(kind, if seaId % 2 == 1 then "flag" else "figurehead", `sea {seaId}`)
		end
	end
)

t:test("not lost: left before the check -- 19 of 74 with no key; the load's check pays 50, once", function()
	local data = ProfileSchema.template()
	Catalog.startMarks(data, config)
	fill(data, 1, 19 - found(data, 1))
	Testkit.expectEqual(found(data, 1), 19)
	Testkit.expectEqual(data.rewards.catalog_s1_25, nil)
	local ok, loaded = ProfileSchema.migrate(ProfileSchema.deepCopy(data))
	Testkit.expectTrue(ok)
	Catalog.startMarks(loaded, config)
	local coinsBefore = loaded.coins
	local granted = CatalogRewards.grantDue(loaded, config, items, ctx())
	Testkit.expectEqual(#granted, 1)
	Testkit.expectEqual(loaded.coins - coinsBefore, 50)
	Testkit.expectEqual(#CatalogRewards.grantDue(loaded, config, items, ctx()), 0)
end)

t:test("every section has its cosmetic and title, every threshold its share", function()
	local Strings = require("../src/shared/data/strings")
	Testkit.expectEqual(#config.catalog.rewards.thresholds, #config.catalog.rewards.gateShare)
	for _, seaId in Catalog.sections(config) do
		local kind = config.catalog.cosmetics[seaId]
		Testkit.expectTrue(kind == "flag" or kind == "figurehead", `sea {seaId}`)
		Testkit.expectTrue(
			type(Strings.catalog.titles[seaId]) == "string" and Strings.catalog.titles[seaId] ~= "",
			`title of sea {seaId}`
		)
		Testkit.expectTrue(
			config.seas[seaId + 1] ~= nil and config.seas[seaId + 1].gateCostToEnter ~= nil,
			`the gate after sea {seaId}`
		)
	end
end)

return t
