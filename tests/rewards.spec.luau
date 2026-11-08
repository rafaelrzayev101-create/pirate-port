local Testkit = require("./testkit")
local Rewards = require("../src/shared/logic/Rewards")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local config = require("../src/shared/data/config")
local items = require("../src/shared/data/items")
local eggs = require("../src/shared/data/eggs")

local t = Testkit.new("Rewards")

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

local function ctx(values: { number }?)
	return { rng = queueRng(values or {}), cfg = config, eggs = eggs, items = items, now = NOW, seaId = 1 }
end

t:test("coins are granted whole, the fraction carries in coinRemainder", function()
	local data = ProfileSchema.template()
	local ok, granted = Rewards.grant(data, { kind = "coins", amount = 340.6 }, ctx())
	Testkit.expectTrue(ok)
	Testkit.expectEqual(granted[1].amount, 340)
	Testkit.expectEqual(data.coins, 340)
	Testkit.expectEqual(data.totalEarned, 340)
	Testkit.expectClose(data.coinRemainder, 0.6, 1e-9)
end)

t:test("a keyed reward is granted once; a repeat changes nothing", function()
	local data = ProfileSchema.template()
	local reward = {
		kind = "bundle",
		key = "boss_old_crab",
		rewards = {
			{ kind = "coins", amount = 833 },
			{ kind = "item", itemId = "plank_pine", count = 2 },
		},
	}
	Testkit.expectTrue(Rewards.grant(data, reward, ctx()))
	local ok, reason = Rewards.grant(data, reward, ctx())
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "already_claimed")
	Testkit.expectEqual(data.coins, 833)
	Testkit.expectEqual(data.inventory.plank_pine.normal, 2)
end)

t:test("boosts start, extend while active and keep the higher multiplier", function()
	local data = ProfileSchema.template()
	Rewards.grant(data, { kind = "boost", boost = "luck", mult = 2, durationMinutes = 10 }, ctx())
	Testkit.expectEqual(data.boosts.luck.mult, 2)
	Testkit.expectEqual(data.boosts.luck.expiresAt, NOW + 600)
	Rewards.grant(data, { kind = "boost", boost = "luck", mult = 2, durationMinutes = 15 }, ctx())
	Testkit.expectEqual(data.boosts.luck.expiresAt, NOW + 600 + 900)
	-- A stronger boost of the same kind raises the multiplier ...
	Rewards.grant(data, { kind = "boost", boost = "luck", mult = 3, durationMinutes = 5 }, ctx())
	Testkit.expectEqual(data.boosts.luck.mult, 3)
	Testkit.expectEqual(data.boosts.luck.expiresAt, NOW + 600 + 900 + 300)
	-- ... and a weaker one while it runs keeps it, adding only time.
	Rewards.grant(data, { kind = "boost", boost = "luck", mult = 2, durationMinutes = 10 }, ctx())
	Testkit.expectEqual(data.boosts.luck.mult, 3, "the higher multiplier stays")
	Testkit.expectEqual(data.boosts.luck.expiresAt, NOW + 600 + 900 + 300 + 600)
end)

t:test("after a boost expires, a new one starts fresh at its own multiplier", function()
	local data = ProfileSchema.template()
	data.boosts.luck = { mult = 3, expiresAt = NOW - 1 }
	Rewards.grant(data, { kind = "boost", boost = "luck", mult = 2, durationMinutes = 10 }, ctx())
	Testkit.expectEqual(data.boosts.luck.mult, 2)
	Testkit.expectEqual(data.boosts.luck.expiresAt, NOW + 600)
end)

t:test("an egg reward rolls the real egg (pity counts) and adds the find", function()
	local data = ProfileSchema.template()
	local ok, granted = Rewards.grant(data, { kind = "egg", tier = "silver" }, ctx({ 0.5, 0.0, 0.5, 0.0 }))
	Testkit.expectTrue(ok)
	Testkit.expectEqual(granted[1].kind, "egg")
	Testkit.expectEqual(granted[1].result.eggId, "egg_s1_silver")
	Testkit.expectEqual(data.pity.egg_s1_silver, 1)
	Testkit.expectEqual(data.stats.eggsOpened, 1)
end)

t:test("a chest's egg is of the voyage's sea; a sea without eggs falls back to sea 1", function()
	Testkit.expectEqual(Rewards.eggIdFor(2, "gold", eggs), "egg_s2_gold")
	Testkit.expectEqual(Rewards.eggIdFor(1, "basic", eggs), "egg_s1_basic")
	local seaOneOnly = { egg_s1_gold = eggs.egg_s1_gold }
	Testkit.expectEqual(Rewards.eggIdFor(2, "gold", seaOneOnly), "egg_s1_gold")
end)

t:test("a random item reward is at least its minimum rarity", function()
	for _, roll in { 0, 0.5, 0.999 } do
		local data = ProfileSchema.template()
		local _, granted = Rewards.grant(data, { kind = "randomItem", minRarity = "epic" }, ctx({ roll, 0.0 }))
		local rarity = items[granted[1].itemId].rarity
		Testkit.expectTrue(table.find({ "epic", "legendary", "mythic" }, rarity) ~= nil, `got {rarity}`)
	end
end)

t:test("chest contents map to rewards (coins scale with V)", function()
	-- wooden: 0.0 -> coins entry, then 0.5 -> middle of 0.5..1.5 V
	local coins = Rewards.fromChest("wooden_chest", 100, queueRng({ 0.0, 0.5 }), config)
	Testkit.expectEqual(coins.kind, "coins")
	Testkit.expectClose(coins.amount, 100, 1e-9)
	local egg = Rewards.fromChest("cursed_chest", 100, queueRng({ 0.7 }), config)
	Testkit.expectEqual(egg.kind, "egg")
	Testkit.expectEqual(egg.tier, "gold")
	Testkit.expectEqual(egg.count, 3)
	local boost = Rewards.fromChest("gold_chest", 100, queueRng({ 0.85 }), config)
	Testkit.expectEqual(boost.kind, "boost")
	Testkit.expectEqual(boost.boost, "coins")
	local item = Rewards.fromChest("silver_chest", 100, queueRng({ 0.99 }), config)
	Testkit.expectEqual(item.kind, "randomItem")
	Testkit.expectEqual(item.minRarity, "rare")
end)

t:test("an egg from a chest rolls with the fleet's cooks, like a bought one", function()
	local defs = table.clone(items)
	defs.crew_cook_test = {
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
	local function rarityAt(withCook: boolean): string
		local data = ProfileSchema.template()
		data.boosts.luck = { mult = 2, expiresAt = NOW + 60 }
		if withCook then
			data.ships.ship_1.equipped.crew_1 = { id = "crew_cook_test", variant = "normal" }
		end
		local context = ctx({ 0.5, 0.57, 0.5, 0.5 })
		context.items = defs
		local _, granted = Rewards.grant(data, { kind = "egg", tier = "basic" }, context)
		return granted[1].result.rarity
	end
	-- Common below 0.586 at luck 2, below 0.553 at 2.6 (SPEC_SYSTEMS §4).
	Testkit.expectEqual(rarityAt(false), "common")
	Testkit.expectEqual(rarityAt(true), "uncommon")
end)

return t
