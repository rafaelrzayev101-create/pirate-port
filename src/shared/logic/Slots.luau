-- Equipment slots of a ship class (config.shipClasses[class].slots), no Roblox
-- API. Slot ids are "<kind>_<n>": plank_1, mast_1, cannon_1, cannon_2...

local Slots = {}

-- Built ids and kinds by a class's slot table, checked against a copy of
-- its counts on every use, so a changed table (tests, a hot config) is
-- built again. Item rules ask these in tight loops (Items.slotFor, the
-- reference player's egg estimate).
local built: { [any]: { counts: { [string]: number }, ids: { string }, kinds: { [string]: string } } } = setmetatable(
	{},
	{ __mode = "k" }
) :: any

local function layout(slots: { [string]: number })
	local entry = built[slots]
	if entry ~= nil then
		local same = true
		for kind, count in slots do
			if entry.counts[kind] ~= count then
				same = false
				break
			end
		end
		if same then
			for kind in entry.counts do
				if slots[kind] == nil then
					same = false
					break
				end
			end
		end
		if same then
			return entry
		end
	end
	local kinds = {}
	for kind in slots do
		table.insert(kinds, kind)
	end
	table.sort(kinds)
	local ids, byId, counts = {}, {}, {}
	for _, kind in kinds do
		counts[kind] = slots[kind]
		for n = 1, slots[kind] do
			local id = `{kind}_{n}`
			table.insert(ids, id)
			byId[id] = kind
		end
	end
	entry = { counts = counts, ids = table.freeze(ids), kinds = byId }
	built[slots] = entry
	return entry
end

-- Slot ids of a class in a stable order (kinds alphabetically, then n).
-- The list is shared and frozen: copy it before changing it.
function Slots.ids(class: string, cfg): { string }
	local def = cfg.shipClasses[class]
	assert(def ~= nil, `unknown ship class {class}`)
	return layout(def.slots).ids
end

-- The item kind a slot holds, or nil if the class has no such slot.
function Slots.kindOf(class: string, slotId: string, cfg): string?
	local def = cfg.shipClasses[class]
	if def == nil or type(slotId) ~= "string" then
		return nil
	end
	return layout(def.slots).kinds[slotId]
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
