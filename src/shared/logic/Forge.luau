-- The forge (stage 3 plan, answers 11-16 reading 11; owner's answers 15
-- and 17; plan section «answer 17», reading 7), no Roblox API. From gate 5
-- two actions, neither random, on copies in the hold only (a worn copy is
-- not for the forge, as not for sale):
--   * a rarity up one step -- the same kind (crew and pets: the same role)
--     of the same sea, the same variant -- up to cfg.forge.topRarity, for
--     rarityPriceEggs x the furthest open sea's basic egg / P(the target
--     rarity or better) x the variant's copies, for an item of any sea;
--   * a kind for free -- cfg.forge.kindInputs copies of one sea, rarity and
--     variant (the items may differ) into one chosen item of the same sea,
--     rarity and variant; captains neither in nor out.
-- Secret items and goods only from the shipyard (the pine) are never in
-- nor out: the radiant pine stays out of reach and the shipyard's board
-- limit holds. A result goes to the hold through Items.add, so the book
-- marks it (and its "NEW"); the section rewards come with the next sync.
--
-- Actions return (true, result) or (false, reason, invalid); `invalid`
-- marks a request no honest client sends (strike).

local Economy = require("./Economy")
local Items = require("./Items")

local Forge = {}

local SECRET = "secret"
local CAPTAIN = "captain"

function Forge.isOpen(data, cfg): boolean
	return data.seaUnlocked >= cfg.forge.opensAtSea
end

local function rankOf(rarity: string, cfg): number?
	for index, each in cfg.eggs.rarityOrder do
		if each == rarity then
			return index
		end
	end
	return nil
end

-- Whether an item may go into the forge or come out of it.
function Forge.forgeable(itemId: string, cfg, itemDefs): boolean
	local def = itemDefs[itemId]
	if def == nil or def.future or def.rarity == SECRET or rankOf(def.rarity, cfg) == nil then
		return false
	end
	return not Items.shipyardOnly(itemId, cfg)
end

-- Items by sea, kind, role and rarity (one each in the data; validate
-- checks it), kept per item table: read-only.
local indexCache = setmetatable({}, { __mode = "k" }) :: any
local function slotKey(seaId: number, kind: string, role: string?, rarity: string): string
	return `{seaId}|{kind}|{role or "-"}|{rarity}`
end
local function indexOf(itemDefs)
	local index = indexCache[itemDefs]
	if index == nil then
		index = {}
		for itemId, def in itemDefs do
			if not def.future and def.seaId ~= nil then
				index[slotKey(def.seaId, def.kind, def.role, def.rarity)] = itemId
			end
		end
		indexCache[itemDefs] = table.freeze(index)
	end
	return index
end

-- The item one rarity up: the same sea, kind and role; nil at topRarity,
-- when the sea has no such step (sea 1 has no uncommon board) or the item
-- isn't forgeable.
function Forge.rarityTarget(itemId: string, cfg, itemDefs): string?
	if not Forge.forgeable(itemId, cfg, itemDefs) then
		return nil
	end
	local def = itemDefs[itemId]
	local rank = rankOf(def.rarity, cfg) :: number
	if rank >= (rankOf(cfg.forge.topRarity, cfg) :: number) then
		return nil
	end
	local target = indexOf(itemDefs)[slotKey(def.seaId, def.kind, def.role, cfg.eggs.rarityOrder[rank + 1])]
	if target == nil or not Forge.forgeable(target, cfg, itemDefs) then
		return nil
	end
	return target
end

-- The copies a variant stands for: its merge (3 normal -> gold, 5 gold ->
-- rainbow), so a gold copy costs three normal ones' price.
function Forge.copies(variant: string, cfg): number
	local need = cfg.merge.requirements
	if variant == "gold" then
		return need[1]
	elseif variant == "rainbow" then
		return need[1] * need[2]
	end
	return 1
end

-- P(a basic egg's find is `rarity` or better), at luck 1.
function Forge.shareAtLeast(rarity: string, cfg): number
	local rank = rankOf(rarity, cfg) :: number
	local share = 0
	for index, each in cfg.eggs.rarityOrder do
		if index >= rank then
			share += cfg.eggs.chances.basic[each] or 0
		end
	end
	return share
end

-- A rarity up's price (owner's answers 15 and 17), or nil when there is
-- no step: the furthest open sea's basic egg, whatever the item's sea.
function Forge.rarityPrice(itemId: string, variant: string, data, cfg, itemDefs): number?
	local target = Forge.rarityTarget(itemId, cfg, itemDefs)
	if target == nil then
		return nil
	end
	local egg = Economy.eggPrice(data.seaUnlocked, "basic", cfg)
	local share = Forge.shareAtLeast(itemDefs[target].rarity, cfg)
	return math.floor(cfg.forge.rarityPriceEggs * egg / share * Forge.copies(variant, cfg) + 0.5)
end

-- Forge_Rarity(itemId, variant).
function Forge.upRarity(data, itemId: string, variant: string, cfg, itemDefs): (boolean, any, boolean?)
	if not Forge.isOpen(data, cfg) then
		return false, "forge_closed", true
	end
	local target = Forge.rarityTarget(itemId, cfg, itemDefs)
	if target == nil then
		return false, "no_rarity_step", true
	end
	if Items.count(data, itemId, variant) < 1 then
		return false, "not_owned", true
	end
	local price = Forge.rarityPrice(itemId, variant, data, cfg, itemDefs) :: number
	if data.coins < price then
		return false, "not_enough_coins"
	end
	data.coins -= price
	Items.remove(data, itemId, variant)
	local isNew = Items.add(data, target, variant)
	return true, { from = itemId, itemId = target, variant = variant, price = price, isNew = isNew }
end

-- Whether an item may be an input or the result of a kind change.
local function kindForgeable(itemId: string, cfg, itemDefs): boolean
	return Forge.forgeable(itemId, cfg, itemDefs) and itemDefs[itemId].kind ~= CAPTAIN
end

-- The items a kind change of copies like `itemId` may give: every item of
-- its sea and rarity but the captains, in id order; empty when it can't
-- go in at all.
function Forge.kindTargets(itemId: string, cfg, itemDefs): { string }
	local list = {}
	if not kindForgeable(itemId, cfg, itemDefs) then
		return list
	end
	local def = itemDefs[itemId]
	for otherId, other in itemDefs do
		if other.seaId == def.seaId and other.rarity == def.rarity and kindForgeable(otherId, cfg, itemDefs) then
			table.insert(list, otherId)
		end
	end
	table.sort(list)
	return list
end

-- Forge_Kind(itemA, itemB, itemC, variant, targetId).
function Forge.reforge(
	data,
	inputs: { string },
	variant: string,
	targetId: string,
	cfg,
	itemDefs
): (boolean, any, boolean?)
	if not Forge.isOpen(data, cfg) then
		return false, "forge_closed", true
	end
	if #inputs ~= cfg.forge.kindInputs then
		return false, "bad_inputs", true
	end
	if not kindForgeable(targetId, cfg, itemDefs) then
		return false, "bad_target", true
	end
	local target = itemDefs[targetId]
	local need: { [string]: number } = {}
	for _, itemId in inputs do
		local def = itemDefs[itemId]
		if not kindForgeable(itemId, cfg, itemDefs) or def.seaId ~= target.seaId or def.rarity ~= target.rarity then
			return false, "bad_inputs", true
		end
		need[itemId] = (need[itemId] or 0) + 1
	end
	for itemId, count in need do
		if Items.count(data, itemId, variant) < count then
			return false, "not_owned", true
		end
	end
	for itemId, count in need do
		Items.remove(data, itemId, variant, count)
	end
	local isNew = Items.add(data, targetId, variant)
	return true, { inputs = table.clone(inputs), itemId = targetId, variant = variant, isNew = isNew }
end

return Forge
