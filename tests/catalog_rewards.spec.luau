-- The book's section rewards (stage 3 plan, part 4, commit H; commit I):
-- coins of a share of the next gate at 30 / 50 / 75 / 100%, at most the
-- cap, once each, in whole numbers; the flag at 50%, the title at 75%, the
-- figurehead at 100%, no power.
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

t:test("coins: by the gate's share, at most the cap -- seas 1-5 and 75 / 100% of seas 6-7 by the gate", function()
	local rewards = config.catalog.rewards
	-- By the gate (5 / 10 / 15 / 20% of the gate into sea n + 1).
	Testkit.expectEqual(CatalogRewards.coins(1, 1, config), 50)
	Testkit.expectEqual(CatalogRewards.coins(1, 4, config), 200)
	Testkit.expectEqual(CatalogRewards.coins(2, 1, config), 500)
	Testkit.expectEqual(CatalogRewards.coins(2, 4, config), 2000)
	Testkit.expectEqual(CatalogRewards.coins(5, 1, config), 500_000)
	Testkit.expectEqual(CatalogRewards.coins(6, 3, config), 15_000_000)
	Testkit.expectEqual(CatalogRewards.coins(7, 4, config), 200_000_000)
	-- By the eggs (half their expected cost): 30 / 50% of seas 6-7.
	Testkit.expectEqual(CatalogRewards.coins(6, 1, config), rewards.eggCapCoins[6][1])
	Testkit.expectEqual(CatalogRewards.coins(6, 2, config), rewards.eggCapCoins[6][2])
	Testkit.expectEqual(CatalogRewards.coins(7, 1, config), rewards.eggCapCoins[7][1])
	Testkit.expectEqual(CatalogRewards.coins(7, 2, config), rewards.eggCapCoins[7][2])
	Testkit.expectEqual(CatalogRewards.coins(7, 1, config), 14_500_978)
	Testkit.expectEqual(CatalogRewards.coins(6, 1, config), 2_846_145)
	Testkit.expectTrue(CatalogRewards.coins(7, 2, config) < 100_000_000, "under its gate share")
	local data = ProfileSchema.template()
	Catalog.startMarks(data, config)
	-- Sea 1: 21 rows, 30% is 6.3 -> 7 in whole numbers.
	fill(data, 1, 6 - found(data, 1))
	Testkit.expectEqual(found(data, 1), 6)
	Testkit.expectEqual(#CatalogRewards.grantDue(data, config, items, ctx()), 0, "6 of 21 is short of 30%")
	fill(data, 1, 1)
	local coinsBefore = data.coins
	local granted = CatalogRewards.grantDue(data, config, items, ctx())
	Testkit.expectEqual(#granted, 1)
	Testkit.expectEqual(granted[1].seaId, 1)
	Testkit.expectEqual(granted[1].pct, 30)
	Testkit.expectEqual(granted[1].cosmetic, nil, "no cosmetic at 30%")
	Testkit.expectEqual(data.coins - coinsBefore, 50)
	Testkit.expectEqual(data.rewards.catalog_s1_30, "claimed")
end)

t:test(
	"once: a second check, a copy migrated (a rejoin) -- nothing more; a jump past two thresholds pays both",
	function()
		local data = ProfileSchema.template()
		fill(data, 2, 9)
		Testkit.expectEqual(#CatalogRewards.grantDue(data, config, items, ctx()), 1)
		Testkit.expectEqual(#CatalogRewards.grantDue(data, config, items, ctx()), 0)
		local ok, back = ProfileSchema.migrate(ProfileSchema.deepCopy(data))
		Testkit.expectTrue(ok)
		Testkit.expectEqual(#CatalogRewards.grantDue(back, config, items, ctx()), 0, "after a rejoin")
		-- 9 -> 23 of 30: 50% and 75% at once.
		fill(back, 2, 14)
		local coinsBefore = back.coins
		local granted = CatalogRewards.grantDue(back, config, items, ctx())
		Testkit.expectEqual(#granted, 2)
		Testkit.expectEqual(back.coins - coinsBefore, 1000 + 1500)
	end
)

t:test(
	"50 / 75 / 100%: the sea's flag, title, figurehead (every sea both); the furthest worn; no power, cargo or time",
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
		local byPct = {}
		for _, given in granted do
			byPct[`{given.seaId}_{given.pct}`] = given.cosmetic or "none"
		end
		Testkit.expectEqual(byPct["1_30"], "none")
		Testkit.expectEqual(byPct["1_50"], "flags")
		Testkit.expectEqual(byPct["2_75"], "titles")
		Testkit.expectEqual(byPct["2_100"], "figureheads")
		for _, sea in { "1", "2" } do
			Testkit.expectEqual(data.cosmetics.flags[sea], true, `flag of sea {sea}`)
			Testkit.expectEqual(data.cosmetics.titles[sea], true, `title of sea {sea}`)
			Testkit.expectEqual(data.cosmetics.figureheads[sea], true, `figurehead of sea {sea}`)
		end
		for _, slot in { "titles", "flags", "figureheads" } do
			local worn = CatalogRewards.worn(data, slot)
			Testkit.expectEqual(worn and worn.seaId, 2, `{slot}: the furthest sea`)
			Testkit.expectEqual(worn and worn.tier, "normal", `{slot}: the main track's`)
		end
		Testkit.expectEqual(Items.fleetPower(data, items, config), power)
		Testkit.expectEqual(Ships.cargoUnits(data, data.ships.ship_1, 1, config, items), cargo)
		Testkit.expectEqual(Ships.duration(data, data.ships.ship_1, 1, config, items), duration)
	end
)

t:test("not lost: left before the check -- 7 of 21 with no key; the load's check pays 50, once", function()
	local data = ProfileSchema.template()
	Catalog.startMarks(data, config)
	fill(data, 1, 7 - found(data, 1))
	Testkit.expectEqual(found(data, 1), 7)
	Testkit.expectEqual(data.rewards.catalog_s1_30, nil)
	local ok, loaded = ProfileSchema.migrate(ProfileSchema.deepCopy(data))
	Testkit.expectTrue(ok)
	Catalog.startMarks(loaded, config)
	local coinsBefore = loaded.coins
	local granted = CatalogRewards.grantDue(loaded, config, items, ctx())
	Testkit.expectEqual(#granted, 1)
	Testkit.expectEqual(loaded.coins - coinsBefore, 50)
	Testkit.expectEqual(#CatalogRewards.grantDue(loaded, config, items, ctx()), 0)
end)

t:test("v11 -> v12: a claimed 25% is the claimed 30%, cosmetics by the claimed keys, nothing paid again", function()
	local data = ProfileSchema.template()
	data.version = 11
	data.rewards.catalog_s1_25 = "claimed"
	data.rewards.catalog_s3_50 = "claimed"
	data.rewards.catalog_s2_100 = "claimed"
	data.rewards.catalog_s4_75 = "claimed"
	data.cosmetics.flags["1"] = true -- given at 100% before (kept)
	local coins = data.coins
	local ok, moved = ProfileSchema.migrate(data)
	Testkit.expectTrue(ok, tostring(moved))
	Testkit.expectEqual(moved.version, ProfileSchema.VERSION)
	Testkit.expectEqual(moved.rewards.catalog_s1_25, nil)
	Testkit.expectEqual(moved.rewards.catalog_s1_30, "claimed")
	Testkit.expectEqual(moved.cosmetics.flags["3"], true, "50% of sea 3: its flag")
	Testkit.expectEqual(moved.cosmetics.figureheads["2"], true, "100% of sea 2: its figurehead")
	Testkit.expectEqual(moved.cosmetics.titles["4"], true, "75% of sea 4: its title")
	Testkit.expectEqual(moved.cosmetics.flags["1"], true, "nothing taken away")
	Testkit.expectEqual(moved.coins, coins)
	-- The first threshold is not paid a second time.
	fill(moved, 1, 7)
	for _, given in CatalogRewards.grantDue(moved, config, items, ctx()) do
		Testkit.expectTrue(not (given.seaId == 1 and given.pct == 30), "30% of sea 1 again")
	end
	-- Again: nothing changes, keys and cosmetics as they are.
	local again = ProfileSchema.deepCopy(moved)
	again.version = 11
	local ok2, twice = ProfileSchema.migrate(again)
	Testkit.expectTrue(ok2)
	local function same(a, b): boolean
		for key, value in a do
			if type(value) == "table" then
				if type(b[key]) ~= "table" or not same(value, b[key]) or not same(b[key], value) then
					return false
				end
			elseif b[key] ~= value then
				return false
			end
		end
		for key in b do
			if a[key] == nil then
				return false
			end
		end
		return true
	end
	Testkit.expectTrue(same(twice.rewards, moved.rewards), "rewards after a second migration")
	Testkit.expectTrue(same(twice.cosmetics, moved.cosmetics), "cosmetics after a second migration")
end)

t:test("every section has its title, every threshold its share, the cosmetics on thresholds", function()
	local Strings = require("../src/shared/data/strings")
	local rewards = config.catalog.rewards
	Testkit.expectEqual(#rewards.thresholds, #rewards.gateShare)
	Testkit.expectEqual(rewards.cosmetics[50], "flags")
	Testkit.expectEqual(rewards.cosmetics[75], "titles")
	Testkit.expectEqual(rewards.cosmetics[100], "figureheads")
	for _, seaId in Catalog.sections(config) do
		Testkit.expectTrue(
			type(Strings.catalog.titles[seaId]) == "string" and Strings.catalog.titles[seaId] ~= "",
			`title of sea {seaId}`
		)
		Testkit.expectTrue(
			config.seas[seaId + 1] ~= nil and config.seas[seaId + 1].gateCostToEnter ~= nil,
			`the gate after sea {seaId}`
		)
		Testkit.expectEqual(#rewards.eggCapCoins[seaId], #rewards.thresholds, `cap row of sea {seaId}`)
	end
end)

return t
