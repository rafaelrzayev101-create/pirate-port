local Testkit = require("./testkit")
local EggShop = require("../src/shared/logic/EggShop")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local config = require("../src/shared/data/config")
local items = require("../src/shared/data/items")
local eggs = require("../src/shared/data/eggs")

local t = Testkit.new("EggShop")

local NOW = 1_800_000_000

local function queueRng(values: { number })
	local index = 0
	return {
		NextNumber = function(_self)
			index += 1
			local value = values[index]
			assert(value ~= nil, "rng queue exhausted")
			return value
		end,
	}
end

local function rich()
	local data = ProfileSchema.template()
	data.coins = 10_000
	return data
end

t:test("the sea-1 basic egg costs 111 (20 s of reference income)", function()
	Testkit.expectEqual(EggShop.price(eggs.egg_s1_basic, config), 111)
end)

t:test("buying an egg pays, rolls, adds the item and marks it new", function()
	local data = rich()
	-- secret no, rarity 0.0 -> common, golden no, pick 0.0 -> first common item
	local ok, result = EggShop.buy(data, "egg_s1_basic", 1, queueRng({ 0.5, 0.0, 0.5, 0.0 }), config, eggs, NOW)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectEqual(result.rarity, "common")
	Testkit.expectEqual(result.itemId, eggs.egg_s1_basic.pool.common[1])
	Testkit.expectEqual(result.variant, "normal")
	Testkit.expectTrue(result.isNew)
	Testkit.expectEqual(data.coins, 10_000 - 111)
	Testkit.expectEqual(data.stats.eggsOpened, 1)
	Testkit.expectEqual(data.pity.egg_s1_basic, 1)
end)

t:test("the golden bonus roll gives the gold variant", function()
	local data = rich()
	local _, result = EggShop.buy(data, "egg_s1_basic", 1, queueRng({ 0.5, 0.0, 0.0, 0.0 }), config, eggs, NOW)
	Testkit.expectEqual(result.variant, "gold")
	Testkit.expectEqual(data.inventory[result.itemId].gold, 1)
end)

t:test("pity forces legendary on the pityN-th open and resets", function()
	local data = rich()
	data.pity.egg_s1_basic = config.eggs.pity.basic.guaranteeAfter - 1
	local _, result = EggShop.buy(data, "egg_s1_basic", 1, queueRng({ 0.5, 0.0, 0.5, 0.0 }), config, eggs, NOW)
	Testkit.expectEqual(result.rarity, "legendary")
	Testkit.expectTrue(result.pityTriggered)
	Testkit.expectEqual(data.pity.egg_s1_basic, 0)
end)

t:test("count 3 or 10, unknown eggs and chest-only eggs are invalid; no coins is a refusal", function()
	for _, case in { { "egg_s1_basic", 3 }, { "egg_s1_basic", 10 }, { "egg_s9_basic", 1 }, { "egg_s1_gold", 1 } } do
		local data = rich()
		local ok, _, invalid = EggShop.buy(data, case[1], case[2], queueRng({}), config, eggs, NOW)
		Testkit.expectEqual(ok, false, `{case[1]} x{case[2]}`)
		Testkit.expectTrue(invalid == true)
		Testkit.expectEqual(data.coins, 10_000)
	end
	local poor = ProfileSchema.template()
	poor.coins = 110
	local ok, reason, invalid = EggShop.buy(poor, "egg_s1_basic", 1, queueRng({}), config, eggs, NOW)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "not_enough_coins")
	Testkit.expectTrue(not invalid)
end)

t:test("an active luck boost reaches the roll", function()
	local data = rich()
	data.boosts.luck = { mult = 2, expiresAt = NOW + 60 }
	Testkit.expectEqual(EggShop.luck(data, NOW), 2)
	Testkit.expectEqual(EggShop.luck(data, NOW + 61), 1)
	data.boosts.luck = { mult = 50, expiresAt = NOW + 60 }
	Testkit.expectEqual(EggShop.luck(data, NOW), EggShop.MAX_LUCK)
end)

t:test("the free egg gives the forced rarity without cost or pity", function()
	local data = ProfileSchema.template()
	local result = EggShop.openForced(data, "egg_s1_basic", "rare", queueRng({ 0.99 }), eggs)
	Testkit.expectEqual(result.rarity, "rare")
	Testkit.expectEqual(items[result.itemId].rarity, "rare")
	Testkit.expectEqual(data.coins, 0)
	Testkit.expectEqual(data.pity.egg_s1_basic, nil)
	Testkit.expectEqual(data.inventory[result.itemId].normal, 1)
end)

t:test("pools cover every rarity Eggs.open can return, and never hold boards", function()
	for _, egg in eggs do
		for _, rarity in { "common", "uncommon", "rare", "epic", "legendary", "mythic", "secret" } do
			Testkit.expectTrue(egg.pool[rarity] ~= nil and #egg.pool[rarity] > 0, `{egg.id} {rarity}`)
			for _, id in egg.pool[rarity] do
				Testkit.expectTrue(items[id].kind ~= "plank", `{id} is a board`)
			end
		end
	end
end)

return t
