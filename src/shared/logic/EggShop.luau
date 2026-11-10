-- Opening eggs from a player's point of view, no Roblox API: price, the
-- rarity roll (Eggs.open, with luck and the per-egg pity counter), the
-- pick from the egg's pool, inventory and catalog. RNG is injected.
-- Actions return (true, result) or (false, reason, invalid).
--
-- Stage 2 opens one egg at a time: 3 and 10 need passes (SPEC_SYSTEMS §9,
-- SPEC_ENGAGEMENT §5.2), which arrive in stage 5.

local Eggs = require("./Eggs")
local Economy = require("./Economy")
local Items = require("./Items")
local Ships = require("./Ships")
local Pets = require("./Pets")

local EggShop = {}

export type RNGLike = { NextNumber: (self: RNGLike) -> number }

EggShop.ALLOWED_COUNTS = { [1] = true }
EggShop.MAX_LUCK = 10 -- SPEC_SYSTEMS §4: luck sources are capped at x10

-- An egg of any open sea costs as the egg of the same tier of the
-- furthest open sea (owner's answer 2, stage 3 plan, part 2, decision 7),
-- as a level's price goes by the furthest sea (GAME_DESIGN §13): old eggs
-- are for the collection, not a cheap way to old items. Item sale still
-- goes by the item's own sea (Economy.sellValue).
function EggShop.price(egg, data, cfg): number
	local seaId = math.max(egg.seaId, data.seaUnlocked)
	return math.floor(Economy.eggPrice(seaId, egg.tier, cfg) + 0.5)
end

-- The player's luck: the product of its sources, capped at 10 (SPEC_SYSTEMS
-- §4) -- an active luck boost, and the fleet's cooks: x (1 + their luck),
-- summed over every ship (stage 3 plan, part 2, commit 2b).
function EggShop.luck(data, now: number, cfg, itemDefs: { [string]: Ships.ItemDef }): number
	assert(itemDefs ~= nil, "EggShop.luck needs itemDefs (the fleet's cooks)")
	local luck = 1
	local boost = data.boosts.luck
	if boost ~= nil and boost.expiresAt > now then
		luck *= boost.mult
	end
	local cooks = 0
	for _, ship in data.ships do
		cooks += Ships.effectSum(ship, "luck", itemDefs, cfg)
	end
	-- The pets' luck (commit 5.3): one more factor, capped at x2 by itself.
	return math.min(luck * (1 + cooks) * Pets.luckMult(data, itemDefs, cfg), EggShop.MAX_LUCK)
end

-- A uniform pick among the pool items of `rarity`.
function EggShop.pick(egg, rarity: string, rng: RNGLike): string
	local list = egg.pool[rarity]
	assert(list ~= nil and #list > 0, `egg {egg.id} has no {rarity} items`)
	local index = math.clamp(math.floor(rng:NextNumber() * #list) + 1, 1, #list)
	return list[index]
end

local function grant(data, egg, rarity: string, variant: string, rng: RNGLike, extra)
	local itemId = EggShop.pick(egg, rarity, rng)
	local isNew = Items.add(data, itemId, variant)
	data.stats.eggsOpened += 1
	local result = { eggId = egg.id, itemId = itemId, rarity = rarity, variant = variant, isNew = isNew }
	for key, value in extra or {} do
		result[key] = value
	end
	return result
end

-- A real roll: luck, pity, secret and golden bonus (Eggs.open), no cost,
-- then auto-sell. Used by bought eggs and by eggs from chests.
function EggShop.roll(data, egg, rng: RNGLike, cfg, now: number, itemDefs)
	local pity = data.pity[egg.id] or 0
	local rolled = Eggs.open(egg.tier, rng, pity, cfg, EggShop.luck(data, now, cfg, itemDefs))
	data.pity[egg.id] = rolled.pityCountNext
	local variant = if rolled.isGolden then "gold" else "normal"
	local result = grant(data, egg, rolled.rarity, variant, rng, { pityTriggered = rolled.pityTriggered })
	-- Auto-sell (stage 3 plan, part 4, decision 2): a repeat beyond one
	-- merge with no slot goes for sellValue at once; pity, eggsOpened and
	-- the ceremony are as without it.
	if Items.autoSellDue(data, result.itemId, variant, result.isNew, cfg, itemDefs) then
		local sold, sale = Items.sell(data, result.itemId, variant, 1, cfg, itemDefs)
		if sold then
			result.autoSold = true
			result.soldCoins = sale.coins
		end
	end
	return result
end

function EggShop.buy(data, eggId: string, count: number, rng: RNGLike, cfg, eggDefs, now: number, itemDefs)
	local egg = eggDefs[eggId]
	if egg == nil or not egg.inShop then
		return false, "unknown_egg", true
	end
	if not EggShop.ALLOWED_COUNTS[count] then
		return false, "count_not_available", true
	end
	-- An egg beyond the furthest open sea: no honest client offers it.
	if egg.seaId > data.seaUnlocked then
		return false, "egg_locked", true
	end
	local price = EggShop.price(egg, data, cfg)
	if data.coins < price then
		return false, "not_enough_coins"
	end
	data.coins -= price
	local result = EggShop.roll(data, egg, rng, cfg, now, itemDefs)
	result.price = price
	return true, result
end

-- A scripted open with a fixed rarity (the first-minutes free egg): no
-- cost, no pity change, a normal variant.
function EggShop.openForced(data, eggId: string, rarity: string, rng: RNGLike, eggDefs)
	local egg = eggDefs[eggId]
	assert(egg ~= nil, `unknown egg {eggId}`)
	return grant(data, egg, rarity, "normal", rng, { forced = true })
end

return EggShop
