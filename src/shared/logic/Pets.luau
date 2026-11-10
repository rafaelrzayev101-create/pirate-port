-- Pets (stage 3 plan, answers 11-16, readings 1-5; owner's answer 13), no
-- Roblox API. A pet is an item of kind "pet" from the eggs of seas 3+,
-- worn by the player, not by a ship: slots pet_1 .. pet_3 open with gates
-- 3, 6 and 9 (config.pets.slotsFromSea). Its `role` is its bonus:
--   * "coins": petMult = 1 + min(sum, coinCap) multiplies every ship's
--     cargo, fixed at departure as all cargo is (SPEC_SYSTEMS §6.2);
--   * "luck": 1 + min(sum, luckCap), one more factor of the luck sources
--     (SPEC_SYSTEMS §4, capped at x10 with the rest);
--   * "openSpeed": 1 + sum divides the egg ceremony's durations, no cap.
-- Merge tiers multiply a pet's value like every item's (x3, x20). No fleet
-- power. A pet goes on and off at any time (the dock rule is a ship's).
--
-- Actions return (true, result) or (false, reason, invalid); `invalid`
-- marks a foreign or impossible request (strike).

local Pets = {}

Pets.KIND = "pet"
local TIERS = { normal = 1, gold = 2, rainbow = 3 }

-- How many pet slots are open with `seaUnlocked` the furthest open sea.
function Pets.slotCount(seaUnlocked: number, cfg): number
	local count = 0
	for _, fromSea in cfg.pets.slotsFromSea do
		if seaUnlocked >= fromSea then
			count += 1
		end
	end
	return count
end

-- The canonical slot ids of all pet slots there are ("pet_1" ..).
function Pets.slotIds(cfg): { string }
	local ids = {}
	for n = 1, #cfg.pets.slotsFromSea do
		table.insert(ids, `pet_{n}`)
	end
	return ids
end

-- The slot's number if `slotId` is a canonical pet slot open now, else nil.
function Pets.openSlot(data, slotId: any, cfg): number?
	if type(slotId) ~= "string" then
		return nil
	end
	local n = tonumber(string.match(slotId, "^pet_([1-9]%d*)$"))
	if n == nil or n > Pets.slotCount(data.seaUnlocked, cfg) then
		return nil
	end
	return n
end

-- A pet's bonus at its variant's tier.
function Pets.value(def, variant: string, cfg): number
	local tier = TIERS[variant]
	assert(tier ~= nil, `unknown variant {variant}`)
	return (def.value or 0) * cfg.merge.powerMultiplier[tier]
end

local function equippedOf(data): { [string]: { id: string, variant: string } }
	local pets = data.pets
	return if pets ~= nil and pets.equipped ~= nil then pets.equipped else {}
end

-- The raw sums of the worn pets' bonuses, by role.
function Pets.sums(data, itemDefs, cfg): { coins: number, luck: number, openSpeed: number }
	local sums = { coins = 0, luck = 0, openSpeed = 0 }
	for _, worn in equippedOf(data) do
		local def = itemDefs[worn.id]
		if def ~= nil and def.kind == Pets.KIND and sums[def.role] ~= nil then
			sums[def.role] += Pets.value(def, worn.variant, cfg)
		end
	end
	return sums
end

-- Every ship's cargo multiplier from the pets (owner's cap: x1.5).
function Pets.coinMult(data, itemDefs, cfg): number
	return 1 + math.min(Pets.sums(data, itemDefs, cfg).coins, cfg.pets.coinCap)
end

-- The pets' luck factor (owner's cap: x2).
function Pets.luckMult(data, itemDefs, cfg): number
	return 1 + math.min(Pets.sums(data, itemDefs, cfg).luck, cfg.pets.luckCap)
end

-- The pets' egg-opening speed (cosmetic, no cap): durations / (1 + it).
function Pets.openSpeed(data, itemDefs, cfg): number
	return Pets.sums(data, itemDefs, cfg).openSpeed
end

-- The capped bonus a role gives with `worn` (a slot -> pet map).
local function cappedOf(role: string, worn, itemDefs, cfg): number
	local sum = 0
	for _, each in worn do
		local def = itemDefs[each.id]
		if def ~= nil and def.role == role then
			sum += Pets.value(def, each.variant, cfg)
		end
	end
	if role == "coins" then
		return math.min(sum, cfg.pets.coinCap)
	elseif role == "luck" then
		return math.min(sum, cfg.pets.luckCap)
	end
	return sum
end

-- Where «Надеть» puts a pet (reading 3 and 5): the first empty open slot,
-- else, of the pets of the same bonus the new one beats, the weakest -- a
-- pet of another bonus is never replaced. Nil when the pet would add
-- nothing: its bonus is at the owner's cap already. The callers offer a
-- merge first, as for every item (no «Надеть» while Items.mergePlan finds
-- one; Pets can't ask Items, which requires Pets).
function Pets.bestSlot(data, itemId: string, variant: string, cfg, itemDefs): string?
	local def = itemDefs[itemId]
	if def == nil or def.kind ~= Pets.KIND then
		return nil
	end
	local worn = equippedOf(data)
	local before = cappedOf(def.role, worn, itemDefs, cfg)
	local newValue = Pets.value(def, variant, cfg)
	local pick, pickValue = nil, math.huge
	for n = 1, Pets.slotCount(data.seaUnlocked, cfg) do
		local slotId = `pet_{n}`
		local current = worn[slotId]
		if current == nil then
			pick = slotId
			break
		end
		local currentDef = itemDefs[current.id]
		if currentDef ~= nil and currentDef.role == def.role then
			local value = Pets.value(currentDef, current.variant, cfg)
			if newValue > value + 1e-9 and value < pickValue then
				pick, pickValue = slotId, value
			end
		end
	end
	if pick == nil then
		return nil
	end
	local trial = table.clone(worn)
	trial[pick] = { id = itemId, variant = variant }
	if cappedOf(def.role, trial, itemDefs, cfg) <= before + 1e-9 then
		return nil
	end
	return pick
end

local function holdEntry(data, itemId: string)
	local entry = data.inventory[itemId]
	if entry == nil then
		entry = { normal = 0, gold = 0, rainbow = 0 }
		data.inventory[itemId] = entry
	end
	return entry
end

-- Pet_Equip: a pet from the hold into an open slot; the one it replaces
-- goes back to the hold.
function Pets.equip(data, slotId: any, itemId: any, variant: any, cfg, itemDefs): (boolean, any, boolean?)
	local n = Pets.openSlot(data, slotId, cfg)
	if n == nil then
		return false, "wrong_slot", true
	end
	local def = itemDefs[itemId]
	if def == nil or def.kind ~= Pets.KIND then
		return false, "not_a_pet", true
	end
	local entry = data.inventory[itemId]
	if TIERS[variant] == nil or entry == nil or (entry[variant] or 0) < 1 then
		return false, "not_owned", true
	end
	data.pets = data.pets or { equipped = {} }
	local previous = data.pets.equipped[slotId]
	entry[variant] -= 1
	if previous ~= nil then
		holdEntry(data, previous.id)[previous.variant] += 1
	end
	data.pets.equipped[slotId] = { id = itemId, variant = variant }
	return true, { slotId = slotId, itemId = itemId, variant = variant, replaced = previous }
end

-- Pet_Unequip: the pet in a slot back to the hold.
function Pets.unequip(data, slotId: any, cfg): (boolean, any, boolean?)
	if Pets.openSlot(data, slotId, cfg) == nil then
		return false, "wrong_slot", true
	end
	local worn = data.pets and data.pets.equipped[slotId]
	if worn == nil then
		return false, "slot_empty"
	end
	data.pets.equipped[slotId] = nil
	holdEntry(data, worn.id)[worn.variant] += 1
	return true, { slotId = slotId, itemId = worn.id, variant = worn.variant }
end

-- The first worn copy of itemId/variant (for a merge: at most one worn
-- copy goes in, the result takes its slot), or nil.
function Pets.firstWorn(data, itemId: string, variant: string, cfg): string?
	local worn = equippedOf(data)
	for _, slotId in Pets.slotIds(cfg) do
		local each = worn[slotId]
		if each ~= nil and each.id == itemId and each.variant == variant then
			return slotId
		end
	end
	return nil
end

return Pets
