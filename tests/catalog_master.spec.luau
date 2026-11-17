-- «Мастер коллекции» (owner's answer 18, stage 3 plan, commit J): a track
-- per section of the rows outside the percent but the secret items'; at
-- 50 / 75 / 100% the sea's gold flag, «Мастер <моря>», the rainbow
-- figurehead, no coins, once each; a secret item's row gives «Хранитель
-- тайны <моря>» and its record with the check's time; what each slot
-- wears; no power.
local Testkit = require("./testkit")
local Catalog = require("../src/shared/logic/Catalog")
local CatalogRewards = require("../src/shared/logic/CatalogRewards")
local Items = require("../src/shared/logic/Items")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local Rewards = require("../src/shared/logic/Rewards")
local Ships = require("../src/shared/logic/Ships")
local config = require("../src/shared/data/config")
local items = require("../src/shared/data/items")
local eggs = require("../src/shared/data/eggs")

local t = Testkit.new("CatalogMaster")

local T0 = 1_800_000_000

local function ctx(now: number?)
	return {
		rng = {
			NextNumber = function()
				return 0.5
			end,
		},
		cfg = config,
		eggs = eggs,
		items = items,
		now = now or T0,
	}
end

-- Marks track rows of sea n's section until `count` of them are found.
local function fillTrack(data, seaId: number, count: number)
	for _, row in Catalog.rows(seaId, items, config) do
		if (Catalog.masterProgress(data, seaId, items, config)) >= count then
			break
		end
		if Catalog.inMaster(items[row.itemId], row.variant, config) then
			Catalog.mark(data, row.itemId, row.variant)
		end
	end
	return data
end

local function secretOf(seaId: number): string
	for _, row in Catalog.rows(seaId, items, config) do
		if Catalog.isSecret(items[row.itemId]) then
			return row.itemId
		end
	end
	error(`no secret item in sea {seaId}`)
end

t:test("the track's rows: 53 .. 130, none counted, secret or hidden", function()
	local expected = { 53, 78, 91, 104, 117, 117, 130 }
	local data = ProfileSchema.template()
	for _, seaId in Catalog.sections(config) do
		local _, total = Catalog.masterProgress(data, seaId, items, config)
		Testkit.expectEqual(total, expected[seaId], `sea {seaId}`)
		for _, row in Catalog.rows(seaId, items, config) do
			local def = items[row.itemId]
			if Catalog.inMaster(def, row.variant, config) then
				Testkit.expectTrue(not Catalog.counted(def, row.variant, config), `{row.itemId} counted`)
				Testkit.expectTrue(def.rarity ~= "secret", `{row.itemId} secret`)
			end
		end
	end
	Testkit.expectTrue(not Catalog.inMaster(items.plank_pine, "rainbow", config), "the radiant pine is not shown")
	Testkit.expectTrue(Catalog.inMaster(items.plank_pine, "gold", config), "the golden pine is on the track")
end)

t:test("sea 1's thresholds: 27 of 53 -> 50%, 40 -> 75%, 53 -> 100%; no coins; once each", function()
	local data = ProfileSchema.template()
	local coins, earned = data.coins, data.totalEarned
	fillTrack(data, 1, 26)
	Testkit.expectEqual(#CatalogRewards.grantMasterDue(data, config, items, ctx()), 0, "26 of 53 is short of 50%")
	fillTrack(data, 1, 27)
	local granted = CatalogRewards.grantMasterDue(data, config, items, ctx())
	Testkit.expectEqual(#granted, 1)
	Testkit.expectEqual(granted[1].pct, 50)
	Testkit.expectEqual(granted[1].track, "master")
	Testkit.expectEqual(granted[1].cosmetic, "masterFlags")
	Testkit.expectEqual(data.rewards.catalog_master_s1_50, "claimed")
	Testkit.expectEqual(data.cosmetics.masterFlags["1"], true)
	Testkit.expectEqual(#CatalogRewards.grantMasterDue(data, config, items, ctx()), 0, "once")
	fillTrack(data, 1, 39)
	Testkit.expectEqual(#CatalogRewards.grantMasterDue(data, config, items, ctx()), 0, "39 of 53 is short of 75%")
	fillTrack(data, 1, 40)
	granted = CatalogRewards.grantMasterDue(data, config, items, ctx())
	Testkit.expectEqual(#granted, 1)
	Testkit.expectEqual(granted[1].pct, 75)
	Testkit.expectEqual(data.cosmetics.masterTitles["1"], true)
	fillTrack(data, 1, 52)
	Testkit.expectEqual(#CatalogRewards.grantMasterDue(data, config, items, ctx()), 0, "52 of 53 is short of 100%")
	fillTrack(data, 1, 53)
	granted = CatalogRewards.grantMasterDue(data, config, items, ctx())
	Testkit.expectEqual(#granted, 1)
	Testkit.expectEqual(granted[1].pct, 100)
	Testkit.expectEqual(data.cosmetics.masterFigureheads["1"], true)
	Testkit.expectEqual(data.coins, coins, "the track pays no coins")
	Testkit.expectEqual(data.totalEarned, earned)
	-- The main track is not touched: no catalog_s1_<pct> from the track rows.
	for _, pct in config.catalog.rewards.thresholds do
		Testkit.expectEqual(data.rewards[CatalogRewards.key(1, pct)], nil)
	end
end)

t:test("rows found before the check: every threshold due at the first one", function()
	local data = fillTrack(ProfileSchema.template(), 2, 78)
	local granted = CatalogRewards.grantMasterDue(data, config, items, ctx())
	Testkit.expectEqual(#granted, 3)
	for _, pct in config.catalog.master.thresholds do
		Testkit.expectEqual(data.rewards[CatalogRewards.masterKey(2, pct)], "claimed", `{pct}%`)
	end
	Testkit.expectEqual(#CatalogRewards.grantMasterDue(data, config, items, ctx()), 0, "after a rejoin")
end)

t:test("a secret item's gold row: the sea's title and the record at the check's time, never rewritten", function()
	local data = ProfileSchema.template()
	local itemId = secretOf(1)
	Catalog.mark(data, itemId, "gold")
	local granted = CatalogRewards.grantMasterDue(data, config, items, ctx(T0 + 5))
	Testkit.expectEqual(#granted, 1)
	Testkit.expectEqual(granted[1].track, "secret")
	Testkit.expectEqual(granted[1].cosmetic, "secretTitles")
	Testkit.expectEqual(data.rewards[CatalogRewards.secretKey(1)], "claimed")
	Testkit.expectEqual(data.cosmetics.secretTitles["1"], true)
	local record = data.catalogSecrets["1"]
	Testkit.expectEqual(record.itemId, itemId)
	Testkit.expectEqual(record.variant, "gold")
	Testkit.expectEqual(record.at, T0 + 5)
	Catalog.mark(data, itemId, "normal")
	Testkit.expectEqual(#CatalogRewards.grantMasterDue(data, config, items, ctx(T0 + 999)), 0, "once")
	Testkit.expectEqual(data.catalogSecrets["1"].at, T0 + 5, "the record keeps its time")
	Testkit.expectEqual(data.catalogSecrets["1"].variant, "gold")
	-- Outside both percents.
	local mainFound = Catalog.progress(data, 1, items, config)
	local trackFound = Catalog.masterProgress(data, 1, items, config)
	Testkit.expectEqual(mainFound, 0)
	Testkit.expectEqual(trackFound, 0)
end)

t:test("what is worn: by tier, then the furthest sea", function()
	local data = ProfileSchema.template()
	Testkit.expectEqual(CatalogRewards.worn(data, "flags"), nil)
	data.cosmetics.flags = { ["1"] = true, ["5"] = true }
	data.cosmetics.titles = { ["6"] = true }
	data.cosmetics.figureheads = { ["4"] = true }
	local flag = CatalogRewards.worn(data, "flags") :: any
	Testkit.expectEqual(flag.seaId, 5)
	Testkit.expectEqual(flag.tier, "normal")
	data.cosmetics.masterFlags = { ["1"] = true, ["2"] = true }
	flag = CatalogRewards.worn(data, "flags") :: any
	Testkit.expectEqual(flag.seaId, 2, "a master's flag of sea 2 before the flag of sea 5")
	Testkit.expectEqual(flag.tier, "master")
	data.cosmetics.masterTitles = { ["3"] = true }
	local title = CatalogRewards.worn(data, "titles") :: any
	Testkit.expectEqual(title.tier, "master")
	Testkit.expectEqual(title.seaId, 3)
	data.cosmetics.secretTitles = { ["1"] = true }
	title = CatalogRewards.worn(data, "titles") :: any
	Testkit.expectEqual(title.tier, "secret", "the secret title before the master's")
	Testkit.expectEqual(title.seaId, 1)
	local figurehead = CatalogRewards.worn(data, "figureheads") :: any
	Testkit.expectEqual(figurehead.tier, "normal")
	data.cosmetics.masterFigureheads = { ["1"] = true }
	figurehead = CatalogRewards.worn(data, "figureheads") :: any
	Testkit.expectEqual(figurehead.tier, "master")
end)

t:test("the track's cosmetics change no power, cargo or duration", function()
	local data = ProfileSchema.template()
	data.seaUnlocked = 2
	Items.add(data, "plank_pine", "normal")
	local power = Items.fleetPower(data, items, config)
	local cargo = Ships.cargoUnits(data, data.ships.ship_1, 1, config, items)
	local duration = Ships.duration(data, data.ships.ship_1, 1, config, items)
	fillTrack(data, 1, 53)
	Catalog.mark(data, secretOf(1), "normal")
	Testkit.expectEqual(#CatalogRewards.grantMasterDue(data, config, items, ctx()), 4)
	Testkit.expectEqual(Items.fleetPower(data, items, config), power)
	Testkit.expectEqual(Ships.cargoUnits(data, data.ships.ship_1, 1, config, items), cargo)
	Testkit.expectEqual(Ships.duration(data, data.ships.ship_1, 1, config, items), duration)
end)

t:test("an unknown cosmetic: an error, nothing granted, the key not burnt", function()
	local data = ProfileSchema.template()
	local coins = data.coins
	local reward = {
		kind = "bundle",
		key = "test_unknown_cosmetic",
		rewards = {
			{ kind = "coins", amount = 100 },
			{ kind = "cosmetic", cosmetic = "hats", seaId = 1 },
		},
	}
	local ok = pcall(Rewards.grant, data, reward, ctx())
	Testkit.expectTrue(not ok, "an unknown cosmetic errors")
	Testkit.expectEqual(data.coins, coins, "the coins part not granted either")
	Testkit.expectEqual(data.rewards.test_unknown_cosmetic, nil)
	Testkit.expectEqual(data.cosmetics.hats, nil)
end)

return t
