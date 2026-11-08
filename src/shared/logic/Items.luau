-- Inventory, catalog, equipment and fleet power, no Roblox API.
-- Inventory counts are per variant (normal/gold/rainbow, SPEC_SYSTEMS §3).
-- An equipped item is not in the inventory: equipping moves one copy into
-- the slot and returns the replaced one.
-- Actions return (true, result) or (false, reason, invalid).

local Slots = require("./Slots")
local Ships = require("./Ships")

local Items = {}

Items.VARIANTS = { "normal", "gold", "rainbow" }

local function entryFor(data, itemId: string)
	local entry = data.inventory[itemId]
	if entry == nil then
		entry = { normal = 0, gold = 0, rainbow = 0 }
		data.inventory[itemId] = entry
	end
	return entry
end

function Items.count(data, itemId: string, variant: string): number
	local entry = data.inventory[itemId]
	return if entry then entry[variant] or 0 else 0
end

-- Adds copies and marks the catalog; true if this item/variant is new.
function Items.add(data, itemId: string, variant: string, n: number?): boolean
	local entry = entryFor(data, itemId)
	entry[variant] += n or 1
	local catalog = data.catalog[itemId]
	if catalog == nil then
		catalog = { normal = false, gold = false, rainbow = false }
		data.catalog[itemId] = catalog
	end
	local isNew = not catalog[variant]
	catalog[variant] = true
	return isNew
end

function Items.remove(data, itemId: string, variant: string, n: number?): boolean
	local amount = n or 1
	local entry = data.inventory[itemId]
	if entry == nil or (entry[variant] or 0) < amount then
		return false
	end
	entry[variant] -= amount
	return true
end

-- Item power at its variant's tier (normal x1, gold x3, rainbow x20).
function Items.power(def, variant: string, cfg): number
	return Ships.variantPower(def, variant, cfg)
end

-- Fleet power: the power of every equipped item of every ship (boards
-- have 0; SPEC_SYSTEMS §9, Boss_Fight).
function Items.fleetPower(data, itemDefs, cfg): number
	local total = 0
	for _, ship in data.ships do
		for _, equipped in ship.equipped do
			local def = itemDefs[equipped.id]
			if def ~= nil then
				total += Items.power(def, equipped.variant, cfg)
			end
		end
	end
	return total
end

-- How good an item is in its slot, for "Надень" (stage 3 plan, part 2,
-- decision 8): the value of its effect first (a missing effect counts as 0
-- of the same type), then its power. Items of one kind (and one crew role)
-- share an effect type, so the values compare like with like.
local function better(aValue: number, aPower: number, bValue: number, bPower: number): boolean
	-- Tolerance: 0.1 x 3 is 0.30000000000000004, and rounding noise must not
	-- swap an item for one that only looks better.
	if math.abs(aValue - bValue) > 1e-9 then
		return aValue > bValue
	end
	return aPower > bPower
end

function Items.equip(data, shipId: string, slotId: string, itemId: string, variant: string, cfg, itemDefs)
	local ship = data.ships[shipId]
	if ship == nil then
		return false, "no_ship", true
	end
	local def = itemDefs[itemId]
	if def == nil then
		return false, "unknown_item", true
	end
	local slotKind = Slots.kindOf(ship.class, slotId, cfg)
	if slotKind == nil or slotKind ~= def.kind then
		return false, "wrong_slot", true
	end
	if not Items.remove(data, itemId, variant) then
		return false, "not_owned", true
	end
	local previous = ship.equipped[slotId]
	if previous ~= nil then
		entryFor(data, previous.id)[previous.variant] += 1
	end
	ship.equipped[slotId] = { id = itemId, variant = variant }
	return true, { shipId = shipId, slotId = slotId, replaced = previous }
end

-- The first equipped copy of itemId/variant in dock order, if any.
function Items.firstEquipped(data, itemId: string, variant: string, cfg): (string?, string?)
	for _, shipId in Slots.shipOrder(data.ships) do
		local ship = data.ships[shipId]
		for _, slotId in Slots.ids(ship.class, cfg) do
			local equipped = ship.equipped[slotId]
			if equipped ~= nil and equipped.id == itemId and equipped.variant == variant then
				return shipId, slotId
			end
		end
	end
	return nil, nil
end

-- How a merge of itemId/variant would be paid: copies from the inventory
-- first, at most one equipped copy (SPEC_SYSTEMS §9). Returns
-- (fromInventory, shipId, slotId) or nil when there aren't enough copies.
function Items.mergePlan(data, itemId: string, variant: string, cfg): (number?, string?, string?)
	local tier = Ships.VARIANT_TIER[variant]
	local needed = if tier then cfg.merge.requirements[tier] else nil
	if needed == nil then
		return nil
	end
	local held = Items.count(data, itemId, variant)
	if held >= needed then
		return needed, nil, nil
	end
	if held == needed - 1 then
		local shipId, slotId = Items.firstEquipped(data, itemId, variant, cfg)
		if shipId ~= nil then
			return held, shipId, slotId
		end
	end
	return nil
end

-- Item_Merge: always succeeds when there are enough copies (no randomness,
-- CLAUDE.md). 3 normal -> 1 gold, 5 gold -> 1 rainbow. If an equipped copy
-- was used, the result goes into its slot; otherwise to the inventory.
function Items.merge(data, itemId: string, variant: string, cfg, itemDefs)
	if itemDefs[itemId] == nil then
		return false, "unknown_item", true
	end
	local tier = Ships.VARIANT_TIER[variant]
	if tier == nil or cfg.merge.requirements[tier] == nil then
		return false, "top_tier", true
	end
	local fromInventory, shipId, slotId = Items.mergePlan(data, itemId, variant, cfg)
	if fromInventory == nil then
		return false, "not_enough_copies"
	end
	local result = Items.VARIANTS[tier + 1]
	Items.remove(data, itemId, variant, fromInventory)
	local isNew
	if shipId ~= nil then
		data.ships[shipId].equipped[slotId :: string] = { id = itemId, variant = result }
		local catalog = data.catalog[itemId]
		isNew = catalog == nil or not catalog[result]
		Items.add(data, itemId, result, 0)
	else
		isNew = Items.add(data, itemId, result)
	end
	data.stats.merges += 1
	return true, { itemId = itemId, from = variant, to = result, shipId = shipId, slotId = slotId, isNew = isNew }
end

-- Where "Надень" puts an item: the first empty slot of its kind in dock
-- order, else the slot holding the weakest item of that kind (for crew, of
-- the same role) if the new one is better. nil when no slot would improve.
function Items.bestSlot(data, itemId: string, variant: string, cfg, itemDefs): (string?, string?)
	local def = itemDefs[itemId]
	if def == nil then
		return nil, nil
	end
	-- While these copies can merge, offer only the merge: equipping one of
	-- them (say, a crab board onto boat 2's empty hull) would leave two
	-- equipped copies, and a merge takes at most one, so it could never
	-- happen again.
	if Items.mergePlan(data, itemId, variant, cfg) ~= nil then
		return nil, nil
	end
	-- Shipyard goods (boards) also install themselves when bought
	-- (Shipyard.buyGoods), as normal copies. With one normal copy short of
	-- a merge, equipping one now would send the next purchase to another
	-- hull -- again two equipped copies, no merge -- so keep them in the
	-- hold: the next purchase completes the merge instead.
	local soldAtShipyard = false
	for _, goods in cfg.shipyard.goods do
		soldAtShipyard = soldAtShipyard or goods.itemId == itemId
	end
	local needed = cfg.merge.requirements[Ships.VARIANT_TIER.normal]
	if soldAtShipyard and variant == "normal" and Items.count(data, itemId, variant) >= needed - 1 then
		return nil, nil
	end
	local newValue, newPower = Ships.variantValue(def, variant, cfg), Items.power(def, variant, cfg)
	local weakestShip, weakestSlot = nil, nil
	local weakestValue, weakestPower = math.huge, math.huge
	for _, shipId in Slots.shipOrder(data.ships) do
		local ship = data.ships[shipId]
		for _, slotId in Slots.ids(ship.class, cfg) do
			if Slots.kindOf(ship.class, slotId, cfg) == def.kind then
				local current = ship.equipped[slotId]
				if current == nil then
					return shipId, slotId
				end
				local currentDef = itemDefs[current.id]
				-- Crew of another role is never replaced, only joined.
				if currentDef == nil or currentDef.role == def.role then
					local value = if currentDef then Ships.variantValue(currentDef, current.variant, cfg) else 0
					local power = if currentDef then Items.power(currentDef, current.variant, cfg) else 0
					if better(weakestValue, weakestPower, value, power) then
						weakestShip, weakestSlot, weakestValue, weakestPower = shipId, slotId, value, power
					end
				end
			end
		end
	end
	if weakestSlot ~= nil and better(newValue, newPower, weakestValue, weakestPower) then
		return weakestShip, weakestSlot
	end
	return nil, nil
end

return Items
