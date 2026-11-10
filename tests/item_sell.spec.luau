-- Item_Sell (SPEC_SYSTEMS §5, §9; stage 3 plan, part 4, decision 1).
local Testkit = require("./testkit")
local Items = require("../src/shared/logic/Items")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local config = require("../src/shared/data/config")
local items = require("../src/shared/data/items")

local t = Testkit.new("ItemSell")

local QUIET_UNTIL = config.ftue.quietEvents.untilSeconds
local T0 = 1_800_000_000

-- A profile past the first ten minutes with `n` copies of an item.
local function profileWith(itemId: string, variant: string, n: number)
	local data = ProfileSchema.template()
	data.stats.playSeconds = QUIET_UNTIL
	Items.add(data, itemId, variant, n)
	return data
end

local function deepEqual(a, b): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for key, value in a do
		if not deepEqual(value, b[key]) then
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

t:test("a common of sea 2 sells for 10% of sea 2's basic egg: 55 coins and 0.55 kept", function()
	local data = profileWith("cannon_s2_common", "normal", 2)
	local ok, result = Items.sell(data, "cannon_s2_common", "normal", 1, config, items)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectEqual(result.coins, 55)
	Testkit.expectEqual(data.coins, 55)
	Testkit.expectClose(data.coinRemainder, 0.55, 1e-9)
	Testkit.expectEqual(Items.count(data, "cannon_s2_common", "normal"), 1)
	-- The second copy: 0.55 + 55.55 = 56.1 -> 56 coins, 0.1 kept.
	Items.sell(data, "cannon_s2_common", "normal", 1, config, items)
	Testkit.expectEqual(data.coins, 111)
	Testkit.expectClose(data.coinRemainder, 0.1, 1e-9)
end)

t:test("gold sells x3, rainbow x15, and count copies at once", function()
	local data = profileWith("cannon_s2_common", "gold", 1)
	Items.sell(data, "cannon_s2_common", "gold", 1, config, items)
	Testkit.expectClose(data.coins + data.coinRemainder, 55.55 * 3, 1e-9)
	data = profileWith("cannon_s2_common", "rainbow", 1)
	Items.sell(data, "cannon_s2_common", "rainbow", 1, config, items)
	Testkit.expectClose(data.coins + data.coinRemainder, 55.55 * 15, 1e-9)
	data = profileWith("cannon_s2_common", "normal", 3)
	Items.sell(data, "cannon_s2_common", "normal", 3, config, items)
	Testkit.expectClose(data.coins + data.coinRemainder, 55.55 * 3, 1e-9)
	Testkit.expectEqual(Items.count(data, "cannon_s2_common", "normal"), 0)
end)

t:test("past gate 5 an item of sea 2 still sells by sea 2's egg", function()
	local data = profileWith("cannon_s2_common", "normal", 1)
	data.seaUnlocked = 5
	Items.sell(data, "cannon_s2_common", "normal", 1, config, items)
	Testkit.expectClose(data.coins + data.coinRemainder, 55.55, 1e-9)
end)

t:test("no coin multipliers, no totalEarned, no stats.sales, the catalog stays", function()
	local data = profileWith("cannon_s2_common", "normal", 1)
	data.boosts.coins = { mult = 2, expiresAt = T0 + 1800 }
	data.boosts.caravan = { mult = 3, expiresAt = T0 + 120 }
	data.flags.ftueBoostEnded = false
	local catalog = ProfileSchema.deepCopy(data.catalog)
	Items.sell(data, "cannon_s2_common", "normal", 1, config, items)
	Testkit.expectClose(data.coins + data.coinRemainder, 55.55, 1e-9)
	Testkit.expectEqual(data.totalEarned, 0)
	Testkit.expectEqual(data.stats.sales, 0)
	Testkit.expectTrue(deepEqual(data.catalog, catalog), "the catalog mark stays")
	Testkit.expectTrue(data.catalog.cannon_s2_common.normal)
end)

t:test("equipped copies are not for sale", function()
	local data = profileWith("cannon_bronze", "normal", 1)
	Testkit.expectTrue(Items.equip(data, "ship_1", "cannon_1", "cannon_bronze", "normal", config, items, T0))
	local ok, reason, invalid = Items.sell(data, "cannon_bronze", "normal", 1, config, items)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "not_in_hold")
	Testkit.expectEqual(invalid, nil, "a plain refusal")
	Testkit.expectEqual(data.ships.ship_1.equipped.cannon_1.id, "cannon_bronze")
	-- One in the hold, one equipped: two can't be sold, one can.
	Items.add(data, "cannon_bronze", "normal")
	Testkit.expectEqual(select(2, Items.sell(data, "cannon_bronze", "normal", 2, config, items)), "not_in_hold")
	Testkit.expectTrue(Items.sell(data, "cannon_bronze", "normal", 1, config, items))
	Testkit.expectEqual(Items.count(data, "cannon_bronze", "normal"), 0)
	Testkit.expectEqual(data.ships.ship_1.equipped.cannon_1.id, "cannon_bronze", "the equipped copy stays")
end)

t:test("before 10:00 of play: sell_locked without a strike, nothing changes", function()
	local data = profileWith("cannon_s2_common", "normal", 1)
	data.stats.playSeconds = QUIET_UNTIL - 1
	local before = ProfileSchema.deepCopy(data)
	local ok, reason, invalid = Items.sell(data, "cannon_s2_common", "normal", 1, config, items)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "sell_locked")
	Testkit.expectEqual(invalid, nil)
	Testkit.expectTrue(deepEqual(data, before), "profile unchanged")
end)

t:test("the secret rarity and shipyard goods are not for sale (a strike)", function()
	for _, itemId in { "crew_ghost_cabin_boy", "plank_pine" } do
		local data = profileWith(itemId, "normal", 1)
		local before = ProfileSchema.deepCopy(data)
		local ok, reason, invalid = Items.sell(data, itemId, "normal", 1, config, items)
		Testkit.expectEqual(ok, false, itemId)
		Testkit.expectEqual(reason, "not_sellable", itemId)
		Testkit.expectEqual(invalid, true, itemId)
		Testkit.expectTrue(deepEqual(data, before), `{itemId}: profile unchanged`)
		Testkit.expectEqual(Items.sellable(itemId, config, items), false, itemId)
	end
	Testkit.expectTrue(Items.sellable("cannon_s2_common", config, items))
end)

t:test("too few copies is a plain refusal; garbage is a strike", function()
	local data = profileWith("cannon_s2_common", "normal", 1)
	local ok, reason, invalid = Items.sell(data, "cannon_s2_common", "normal", 2, config, items)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "not_in_hold")
	Testkit.expectEqual(invalid, nil)
	Testkit.expectEqual(Items.count(data, "cannon_s2_common", "normal"), 1)
	local cases = {
		{ "nope_item", "normal", 1, "unknown_item" },
		{ "cannon_s2_common", "golden", 1, "bad_variant" },
		{ "cannon_s2_common", "normal", 0, "bad_count" },
		{ "cannon_s2_common", "normal", 1.5, "bad_count" },
		{ "cannon_s2_common", "normal", -1, "bad_count" },
		{ "cannon_s2_common", "normal", 0 / 0, "bad_count" },
		{ "cannon_s2_common", "normal", math.huge, "bad_count" },
	}
	for _, case in cases do
		local gotOk, gotReason, gotInvalid = Items.sell(data, case[1], case[2], case[3], config, items)
		Testkit.expectEqual(gotOk, false, case[4])
		Testkit.expectEqual(gotReason, case[4])
		Testkit.expectEqual(gotInvalid, true, case[4])
	end
	Testkit.expectEqual(data.coins, 0)
end)

return t
