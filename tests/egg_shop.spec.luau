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
	local ok, result = EggShop.buy(data, "egg_s1_basic", 1, queueRng({ 0.5, 0.0, 0.5, 0.0 }), config, eggs, NOW, items)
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
	local _, result = EggShop.buy(data, "egg_s1_basic", 1, queueRng({ 0.5, 0.0, 0.0, 0.0 }), config, eggs, NOW, items)
	Testkit.expectEqual(result.variant, "gold")
	Testkit.expectEqual(data.inventory[result.itemId].gold, 1)
end)

t:test("pity forces legendary on the pityN-th open and resets", function()
	local data = rich()
	data.pity.egg_s1_basic = config.eggs.pity.basic.guaranteeAfter - 1
	local _, result = EggShop.buy(data, "egg_s1_basic", 1, queueRng({ 0.5, 0.0, 0.5, 0.0 }), config, eggs, NOW, items)
	Testkit.expectEqual(result.rarity, "legendary")
	Testkit.expectTrue(result.pityTriggered)
	Testkit.expectEqual(data.pity.egg_s1_basic, 0)
end)

t:test("count 3 or 10, unknown eggs and chest-only eggs are invalid; no coins is a refusal", function()
	for _, case in { { "egg_s1_basic", 3 }, { "egg_s1_basic", 10 }, { "egg_s9_basic", 1 }, { "egg_s1_gold", 1 } } do
		local data = rich()
		local ok, _, invalid = EggShop.buy(data, case[1], case[2], queueRng({}), config, eggs, NOW, items)
		Testkit.expectEqual(ok, false, `{case[1]} x{case[2]}`)
		Testkit.expectTrue(invalid == true)
		Testkit.expectEqual(data.coins, 10_000)
	end
	local poor = ProfileSchema.template()
	poor.coins = 110
	local ok, reason, invalid = EggShop.buy(poor, "egg_s1_basic", 1, queueRng({}), config, eggs, NOW, items)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "not_enough_coins")
	Testkit.expectTrue(not invalid)
end)

t:test("an active luck boost reaches the roll", function()
	local data = rich()
	data.boosts.luck = { mult = 2, expiresAt = NOW + 60 }
	Testkit.expectEqual(EggShop.luck(data, NOW, config, items), 2)
	Testkit.expectEqual(EggShop.luck(data, NOW + 61, config, items), 1)
	data.boosts.luck = { mult = 50, expiresAt = NOW + 60 }
	Testkit.expectEqual(EggShop.luck(data, NOW, config, items), EggShop.MAX_LUCK)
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

-- Luck from cooks (stage 3 plan, part 2, commit 2b).
local COOKS = table.clone(items)
COOKS.crew_cook_test = {
	id = "crew_cook_test",
	kind = "crew",
	role = "cook",
	name = "test",
	rarity = "rare",
	seaId = 2,
	effect = "luck",
	value = 0.3,
	power = 1,
}

t:test("luck is the boost times (1 + the fleet's cooks), capped at 10", function()
	local data = rich()
	Testkit.expectEqual(EggShop.luck(data, NOW, config, COOKS), 1, "no boost, no cooks")
	data.ships.ship_1.equipped.crew_1 = { id = "crew_cook_test", variant = "normal" }
	Testkit.expectClose(EggShop.luck(data, NOW, config, COOKS), 1.3, 1e-12, "a cook alone")
	data.boosts.luck = { mult = 2, expiresAt = NOW + 60 }
	Testkit.expectClose(EggShop.luck(data, NOW, config, COOKS), 2.6, 1e-12, "boost 2 and a cook 0.3")
	data.ships.ship_1.equipped.crew_1 = { id = "crew_cook_test", variant = "gold" }
	Testkit.expectClose(EggShop.luck(data, NOW, config, COOKS), 3.8, 1e-12, "a gold cook: 2 x 1.9")
	Testkit.expectClose(EggShop.luck(data, NOW + 61, config, COOKS), 1.9, 1e-12, "the boost ran out, the cook stays")
	data.boosts.luck = { mult = 10, expiresAt = NOW + 60 }
	Testkit.expectEqual(EggShop.luck(data, NOW, config, COOKS), EggShop.MAX_LUCK, "boost 10 and cooks stay at 10")
end)

t:test("luck sums the cooks over the whole fleet: two cooks of 0.3 give 1.6, not 1.69", function()
	local data = rich()
	data.ships.ship_1.equipped.crew_1 = { id = "crew_cook_test", variant = "normal" }
	data.ships.ship_1.equipped.crew_2 = { id = "crew_cook_test", variant = "normal" }
	Testkit.expectClose(EggShop.luck(data, NOW, config, COOKS), 1.6, 1e-12, "two cooks on one ship")
	data.ships.ship_1.equipped.crew_2 = nil
	data.ships.ship_2 =
		{ class = "boat", equipped = { crew_1 = { id = "crew_cook_test", variant = "normal" } }, crew = {} }
	data.docks = 2
	Testkit.expectClose(EggShop.luck(data, NOW, config, COOKS), 1.6, 1e-12, "one cook on each ship")
	data.boosts.luck = { mult = 2, expiresAt = NOW + 60 }
	Testkit.expectClose(EggShop.luck(data, NOW, config, COOKS), 3.2, 1e-12, "and with boost 2")
end)

t:test("a bought egg rolls with the cooks' luck: 0.57 is common at luck 2, uncommon at 2.6", function()
	-- Basic shares: common 0.65 / (0.89 + 0.11 luck) -- 0.586 at luck 2,
	-- 0.553 at 2.6 (SPEC_SYSTEMS §4). Rolls: secret, rarity, golden, pick.
	local function rarityAt(withCook: boolean): string
		local data = rich()
		data.boosts.luck = { mult = 2, expiresAt = NOW + 60 }
		if withCook then
			data.ships.ship_1.equipped.crew_1 = { id = "crew_cook_test", variant = "normal" }
		end
		local _, result =
			EggShop.buy(data, "egg_s1_basic", 1, queueRng({ 0.5, 0.57, 0.5, 0.5 }), config, eggs, NOW, COOKS)
		return result.rarity
	end
	Testkit.expectEqual(rarityAt(false), "common")
	Testkit.expectEqual(rarityAt(true), "uncommon")
end)

return t
