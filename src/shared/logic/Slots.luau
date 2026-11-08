-- Equipment slots of a ship class (config.shipClasses[class].slots), no Roblox
-- API. Slot ids are "<kind>_<n>": plank_1, mast_1, cannon_1, cannon_2...

local Slots = {}

-- Slot ids of a class in a stable order (kinds alphabetically, then n).
function Slots.ids(class: string, cfg): { string }
	local def = cfg.shipClasses[class]
	assert(def ~= nil, `unknown ship class {class}`)
	local kinds = {}
	for kind in def.slots do
		table.insert(kinds, kind)
	end
	table.sort(kinds)
	local ids = {}
	for _, kind in kinds do
		for n = 1, def.slots[kind] do
			table.insert(ids, `{kind}_{n}`)
		end
	end
	return ids
end

-- The item kind a slot holds, or nil if the class has no such slot.
function Slots.kindOf(class: string, slotId: string, cfg): string?
	local def = cfg.shipClasses[class]
	if def == nil then
		return nil
	end
	local kind, n = string.match(slotId, "^(%a+)_(%d+)$")
	if kind == nil then
		return nil
	end
	local count = def.slots[kind]
	local index = tonumber(n) :: number
	if count == nil or index < 1 or index > count then
		return nil
	end
	return kind
end

-- Ship ids in dock order: ship_1, ship_2, ... (by the trailing number).
function Slots.shipOrder(ships: { [string]: any }): { string }
	local ids = {}
	for shipId in ships do
		table.insert(ids, shipId)
	end
	table.sort(ids, function(a, b)
		local na, nb = tonumber(string.match(a, "%d+$")), tonumber(string.match(b, "%d+$"))
		if na and nb and na ~= nb then
			return na < nb
		end
		return a < b
	end)
	return ids
end

-- Total slots of `kind` across the player's fleet.
function Slots.fleetCount(data, kind: string, cfg): number
	local total = 0
	for _, ship in data.ships do
		local def = cfg.shipClasses[ship.class]
		total += if def then def.slots[kind] or 0 else 0
	end
	return total
end

return Slots
