-- Every reward goes through Rewards.grant (SPEC_SYSTEMS §10): coins,
-- items, eggs (a real roll), boosts and bundles of them. A reward with a
-- `key` is granted at most once (profile.rewards[key] = "claimed"), so a
-- repeated request can never pay twice. No Roblox API; RNG is injected.
--
-- Also maps a voyage chest's single content roll (Chests.open,
-- SPEC_SYSTEMS §6.3) to a reward.

local Chests = require("./Chests")
local EggShop = require("./EggShop")
local Items = require("./Items")
local Market = require("./Market")

local Rewards = {}

export type Context = {
	rng: { NextNumber: (self: any) -> number },
	cfg: any,
	eggs: { [string]: any },
	items: { [string]: any },
	now: number,
	seaId: number?,
}

local RARITY_RANK = { common = 1, uncommon = 2, rare = 3, epic = 4, legendary = 5, mythic = 6, secret = 7 }

-- The egg a reward of `tier` means in `seaId`; falls back to sea 1 while
-- later seas have no eggs of their own (stage 3 content).
function Rewards.eggIdFor(seaId: number, tier: string, eggs): string
	local id = `egg_s{seaId}_{tier}`
	return if eggs[id] ~= nil then id else `egg_s1_{tier}`
end

-- Rarity at least `minRarity`, weighted like the basic egg above it.
function Rewards.rollRarityAtLeast(minRarity: string, rng, cfg): string
	local chances = cfg.eggs.chances.basic
	local order = cfg.eggs.rarityOrder
	local minRank = RARITY_RANK[minRarity]
	local total = 0
	for _, rarity in order do
		if RARITY_RANK[rarity] >= minRank then
			total += chances[rarity]
		end
	end
	local roll = rng:NextNumber() * total
	local cumulative = 0
	local last = minRarity
	for _, rarity in order do
		if RARITY_RANK[rarity] >= minRank then
			cumulative += chances[rarity]
			last = rarity
			if roll < cumulative then
				return rarity
			end
		end
	end
	return last
end

local function grantOne(data, reward, ctx: Context, granted: { any })
	local kind = reward.kind
	if kind == "coins" then
		local coins, remainder = Market.applyRevenue(data.coinRemainder, reward.amount)
		data.coinRemainder = remainder
		data.coins += coins
		data.totalEarned += coins
		table.insert(granted, { kind = "coins", amount = coins })
	elseif kind == "item" then
		local variant = reward.variant or "normal"
		local count = reward.count or 1
		local isNew = Items.add(data, reward.itemId, variant, count)
		table.insert(
			granted,
			{ kind = "item", itemId = reward.itemId, variant = variant, count = count, isNew = isNew }
		)
	elseif kind == "poolItem" then
		-- A find of exactly `rarity` from the sea's basic egg pool (a boss's
		-- first win).
		local egg = ctx.eggs[Rewards.eggIdFor(ctx.seaId or 1, "basic", ctx.eggs)]
		local itemId = EggShop.pick(egg, reward.rarity, ctx.rng)
		local isNew = Items.add(data, itemId, "normal")
		table.insert(granted, { kind = "item", itemId = itemId, variant = "normal", count = 1, isNew = isNew })
	elseif kind == "randomItem" then
		local rarity = Rewards.rollRarityAtLeast(reward.minRarity, ctx.rng, ctx.cfg)
		local egg = ctx.eggs[Rewards.eggIdFor(ctx.seaId or 1, "basic", ctx.eggs)]
		local itemId = EggShop.pick(egg, rarity, ctx.rng)
		local isNew = Items.add(data, itemId, "normal")
		table.insert(granted, { kind = "item", itemId = itemId, variant = "normal", count = 1, isNew = isNew })
	elseif kind == "forcedEgg" then
		-- An egg opened at a set rarity (the free egg of the first minutes):
		-- no price, no pity change.
		local result = EggShop.openForced(data, reward.eggId, reward.rarity, ctx.rng, ctx.eggs)
		table.insert(granted, { kind = "egg", result = result, forced = true })
	elseif kind == "egg" then
		local eggId = Rewards.eggIdFor(ctx.seaId or 1, reward.tier, ctx.eggs)
		for _ = 1, reward.count or 1 do
			local result = EggShop.roll(data, ctx.eggs[eggId], ctx.rng, ctx.cfg, ctx.now, ctx.items)
			table.insert(granted, { kind = "egg", result = result })
		end
	elseif kind == "boost" and reward.departures ~= nil then
		-- A boost of the fleet's next departures (the aurora): the bigger
		-- multiplier while one is running, the departures added on.
		local boost = data.boosts[reward.boost]
		local active = boost.departuresLeft > 0
		boost.mult = if active then math.max(boost.mult, reward.mult) else reward.mult
		boost.departuresLeft += reward.departures
		table.insert(granted, {
			kind = "boost",
			boost = reward.boost,
			mult = boost.mult,
			departures = reward.departures,
			departuresLeft = boost.departuresLeft,
		})
	elseif kind == "boost" then
		local boost = data.boosts[reward.boost]
		local active = boost.expiresAt > ctx.now
		boost.mult = if active then math.max(boost.mult, reward.mult) else reward.mult
		boost.expiresAt = math.max(boost.expiresAt, ctx.now) + reward.durationMinutes * 60
		table.insert(granted, {
			kind = "boost",
			boost = reward.boost,
			mult = boost.mult,
			durationMinutes = reward.durationMinutes,
			expiresAt = boost.expiresAt,
		})
	elseif kind == "bundle" then
		for _, inner in reward.rewards do
			grantOne(data, inner, ctx, granted)
		end
	elseif kind == "cosmetic" then
		-- A book threshold's cosmetic (commit H; commit I: the flag at 50%,
		-- the title at 75%, the figurehead at 100%; commit J: the master's
		-- and the secret title) of a sea, string keys; no power. Its kind
		-- is on cfg.catalog.cosmeticKinds (Rewards.grant checks first).
		data.cosmetics = data.cosmetics or {}
		data.cosmetics[reward.cosmetic] = data.cosmetics[reward.cosmetic] or {}
		data.cosmetics[reward.cosmetic][tostring(reward.seaId)] = true
		table.insert(granted, { kind = "cosmetic", cosmetic = reward.cosmetic, seaId = reward.seaId })
	else
		error(`unknown reward kind {tostring(kind)}`)
	end
end

-- Every cosmetic in `reward` (a bundle's parts too) is of a known kind --
-- checked before any part is granted, so an unknown one grants nothing.
local function checkCosmetics(reward, cfg)
	if reward.kind == "bundle" then
		for _, inner in reward.rewards do
			checkCosmetics(inner, cfg)
		end
	elseif reward.kind == "cosmetic" then
		if table.find(cfg.catalog.cosmeticKinds, reward.cosmetic) == nil then
			error(`unknown cosmetic {tostring(reward.cosmetic)}`)
		end
	end
end

-- Grants `reward`. Returns (true, granted parts) or (false, "already_claimed")
-- when its key was granted before.
function Rewards.grant(data, reward, ctx: Context): (boolean, any)
	local key = reward.key
	if key ~= nil and data.rewards[key] == "claimed" then
		return false, "already_claimed"
	end
	checkCosmetics(reward, ctx.cfg)
	local granted = {}
	grantOne(data, reward, ctx, granted)
	-- Marked after the grant: nothing here yields, so a repeat can't slip
	-- in between, and a failed grant doesn't burn the key.
	if key ~= nil then
		data.rewards[key] = "claimed"
	end
	return true, granted
end

-- The reward inside a voyage chest. V is the voyage's value: its cargo at
-- the sea's base price on an empty market (SPEC_SYSTEMS §6.3).
function Rewards.fromChest(chestId: string, V: number, rng, cfg)
	local content = Chests.open(chestId, V, rng, cfg)
	if content.kind == "coins" then
		return { kind = "coins", amount = content.coins }
	elseif content.kind == "egg" then
		return { kind = "egg", tier = content.tier, count = content.count or 1 }
	elseif content.kind == "luck_boost" then
		return { kind = "boost", boost = "luck", mult = content.multiplier, durationMinutes = content.durationMinutes }
	elseif content.kind == "coins_boost" then
		return { kind = "boost", boost = "coins", mult = content.multiplier, durationMinutes = content.durationMinutes }
	elseif content.kind == "item" then
		return { kind = "randomItem", minRarity = content.minRarity }
	end
	error(`unknown chest content {tostring(content.kind)}`)
end

return Rewards
