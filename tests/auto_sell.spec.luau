-- Auto-sell of commons and uncommons (SPEC_SYSTEMS §5; stage 3 plan,
-- part 4, decision 2).
local Testkit = require("./testkit")
local EggShop = require("../src/shared/logic/EggShop")
local Items = require("../src/shared/logic/Items")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local RemoteGuard = require("../src/shared/logic/RemoteGuard")
local RemoteSchemas = require("../src/shared/logic/RemoteSchemas")
local Rewards = require("../src/shared/logic/Rewards")
local config = require("../src/shared/data/config")
local items = require("../src/shared/data/items")
local eggs = require("../src/shared/data/eggs")

local t = Testkit.new("AutoSell")

local QUIET_UNTIL = config.ftue.quietEvents.untilSeconds
local T0 = 1_800_000_000
local ITEM = "cannon_s2_common" -- power 4
local SELL = 55.55 -- 10% of sea 2's basic egg

-- An egg whose every rarity holds only ITEM: any roll finds it.
local ONE_ITEM_EGG = { id = "egg_test", seaId = 2, tier = "basic", inShop = true, pool = {} }
for _, rarity in config.eggs.rarityOrder do
	ONE_ITEM_EGG.pool[rarity] = { ITEM }
end

-- 0.5 rolls a plain find: not golden (2%), not secret.
local rng = {
	NextNumber = function(_self)
		return 0.5
	end,
}

-- Past 10:00, the checkbox for commons on, both cannon slots of the boat
-- holding something ITEM doesn't beat, `copies` copies of ITEM in the hold.
local function profile(copies: number)
	local data = ProfileSchema.template()
	data.stats.playSeconds = QUIET_UNTIL
	data.settings.autoSell.common = true
	for _, slotId in { "cannon_1", "cannon_2" } do
		Items.add(data, "cannon_s2_rare", "normal")
		Items.equip(data, "ship_1", slotId, "cannon_s2_rare", "normal", config, items, T0)
	end
	if copies > 0 then
		Items.add(data, ITEM, "normal", copies)
	end
	return data
end

local function open(data)
	return EggShop.roll(data, ONE_ITEM_EGG, rng, config, T0, items)
end

t:test("a new find is kept even with the checkbox on", function()
	local data = profile(0)
	local result = open(data)
	Testkit.expectTrue(result.isNew)
	Testkit.expectEqual(result.autoSold, nil)
	Testkit.expectEqual(Items.count(data, ITEM, "normal"), 1)
end)

t:test("a repeat is sold only beyond one merge of copies in the hold", function()
	-- Two in the hold: the third stays (one merge).
	local data = profile(2)
	Testkit.expectEqual(open(data).autoSold, nil)
	Testkit.expectEqual(Items.count(data, ITEM, "normal"), 3)
	-- Three in the hold: the fourth goes for sellValue, no multipliers.
	data.boosts.coins = { mult = 2, expiresAt = T0 + 600 }
	data.boosts.caravan = { mult = 3, expiresAt = T0 + 120 }
	local result = open(data)
	Testkit.expectTrue(result.autoSold)
	Testkit.expectEqual(result.soldCoins, 55)
	Testkit.expectEqual(Items.count(data, ITEM, "normal"), 3)
	Testkit.expectClose(data.coins + data.coinRemainder, SELL, 1e-9)
	Testkit.expectEqual(data.totalEarned, 0)
	Testkit.expectEqual(data.stats.sales, 0)
end)

t:test("a find with a slot is kept, even while a merge is ready", function()
	local data = profile(3)
	-- An empty cannon slot: "Надеть" would place it.
	data.ships.ship_1.equipped.cannon_2 = nil
	local result = open(data)
	Testkit.expectEqual(result.autoSold, nil)
	Testkit.expectEqual(Items.count(data, ITEM, "normal"), 4)
end)

t:test("gold finds, the uncommon checkbox off and the first ten minutes keep the find", function()
	-- Gold: a separate catalog row and a rare outcome.
	local data = profile(3)
	Items.add(data, ITEM, "gold")
	Testkit.expectEqual(Items.autoSellDue(data, ITEM, "gold", false, config, items), false)
	-- The checkbox of another rarity.
	data = profile(3)
	data.settings.autoSell = { common = false, uncommon = true }
	Testkit.expectEqual(open(data).autoSold, nil)
	-- Before 10:00.
	data = profile(3)
	data.stats.playSeconds = QUIET_UNTIL - 1
	Testkit.expectEqual(open(data).autoSold, nil)
	Testkit.expectEqual(Items.count(data, ITEM, "normal"), 4)
end)

t:test("pity and eggsOpened go as without auto-sell", function()
	local on, off = profile(3), profile(3)
	off.settings.autoSell.common = false
	for _ = 1, 5 do
		open(on)
		open(off)
	end
	Testkit.expectEqual(on.pity.egg_test, off.pity.egg_test)
	Testkit.expectEqual(on.stats.eggsOpened, off.stats.eggsOpened)
	Testkit.expectEqual(Items.count(on, ITEM, "normal"), 3)
	Testkit.expectEqual(Items.count(off, ITEM, "normal"), 8)
end)

t:test("rewards of items are never auto-sold: the crab's pines, the monkey's find", function()
	local data = profile(3)
	data.settings.autoSell.uncommon = true
	local ctx = { rng = rng, cfg = config, eggs = eggs, items = items, now = T0, seaId = 2 }
	Rewards.grant(data, { kind = "item", itemId = ITEM, count = 2 }, ctx)
	Testkit.expectEqual(Items.count(data, ITEM, "normal"), 5)
	Rewards.grant(data, { kind = "item", itemId = "plank_pine", count = 2 }, ctx)
	Testkit.expectEqual(Items.count(data, "plank_pine", "normal"), 2)
	Testkit.expectTrue(Rewards.grant(data, { kind = "randomItem", minRarity = "rare" }, ctx))
	Testkit.expectEqual(data.coins, 0, "nothing sold")
end)

t:test("Item_AutoSell: saved at any time, garbage is a strike", function()
	local data = ProfileSchema.template()
	data.stats.playSeconds = 0
	Testkit.expectTrue(Items.setAutoSell(data, "uncommon", true))
	Testkit.expectEqual(data.settings.autoSell.uncommon, true)
	Testkit.expectTrue(Items.setAutoSell(data, "uncommon", false))
	Testkit.expectEqual(data.settings.autoSell.uncommon, false)
	for _, case in { { "rare", true }, { "common", "true" }, { "common", 1 }, { "common", nil } } do
		local ok, reason, invalid = Items.setAutoSell(data, case[1], case[2] :: any)
		Testkit.expectEqual(ok, false)
		Testkit.expectEqual(reason, "bad_setting")
		Testkit.expectEqual(invalid, true)
	end
	-- The Remote's schema rejects the same garbage before the handler.
	local schema = RemoteSchemas.Item_AutoSell
	Testkit.expectTrue(RemoteGuard.validate(schema, table.pack("common", true)))
	Testkit.expectEqual(RemoteGuard.validate(schema, table.pack("common", "true")), false)
	Testkit.expectEqual(RemoteGuard.validate(schema, table.pack("common", 1)), false)
	Testkit.expectEqual(RemoteGuard.validate(schema, table.pack("common", nil)), false)
	Testkit.expectEqual(RemoteGuard.validate(schema, table.pack("rare", true)), false)
	Testkit.expectEqual(RemoteGuard.validate(schema, table.pack("common", true, 1)), false)
end)

t:test("an egg from a chest is auto-sold the same way", function()
	local data = profile(3)
	local chestEggs = table.clone(eggs)
	chestEggs.egg_s2_basic = ONE_ITEM_EGG
	local ctx = { rng = rng, cfg = config, eggs = chestEggs, items = items, now = T0, seaId = 2 }
	local ok, parts = Rewards.grant(data, { kind = "egg", tier = "basic" }, ctx)
	Testkit.expectTrue(ok)
	Testkit.expectTrue(parts[1].result.autoSold == true)
	Testkit.expectEqual(parts[1].result.soldCoins, 55)
	Testkit.expectEqual(Items.count(data, ITEM, "normal"), 3)
end)

t:test("the checkbox set before 10:00 is kept; the sale starts at 10:00", function()
	local data = profile(3)
	data.settings.autoSell.common = false
	data.stats.playSeconds = QUIET_UNTIL - 1
	Testkit.expectTrue(Items.setAutoSell(data, "common", true))
	Testkit.expectEqual(open(data).autoSold, nil, "9:59: kept")
	Testkit.expectEqual(Items.count(data, ITEM, "normal"), 4)
	data.stats.playSeconds = QUIET_UNTIL
	Testkit.expectTrue(open(data).autoSold == true, "10:00: sold")
	Testkit.expectEqual(Items.count(data, ITEM, "normal"), 4)
end)

t:test("the Remote's rarities are the auto-sell rarities", function()
	local schema = RemoteSchemas.Item_AutoSell
	for _, rarity in config.eggs.rarityOrder do
		Testkit.expectEqual(
			RemoteGuard.validate(schema, table.pack(rarity, true)),
			Items.AUTO_SELL_RARITIES[rarity] == true,
			rarity
		)
	end
end)

return t
