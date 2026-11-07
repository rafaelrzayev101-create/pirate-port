-- Which world slot an asset fills and which of its required parts are
-- missing (src/shared/data/worldSlots.luau). No Roblox API: callers pass
-- the set of part names found inside the model, so PortBuilder (in Roblox)
-- and tools/validate (in Lune) share this check.

local WorldSlots = {}

export type Kind = "plot" | "boat" | "town"

-- The kind of slot an asset name fills, or nil if it fills none.
function WorldSlots.kindOf(name: string, slots): Kind?
	if slots.plot[name] ~= nil then
		return "plot"
	elseif slots.boats[name] ~= nil then
		return "boat"
	elseif string.sub(name, 1, #slots.townPrefix) == slots.townPrefix and #name > #slots.townPrefix then
		return "town"
	end
	return nil
end

-- The plot slot whose model holds the required part `partName`, or nil
-- (plot anchors such as BossSpot live in the plot's Anchors folder).
function WorldSlots.slotOf(partName: string, slots): string?
	for slot, def in slots.plot do
		if table.find(def.required, partName) ~= nil then
			return slot
		end
	end
	return nil
end

-- Required part names of a slot (empty for the town and unknown names).
function WorldSlots.requiredFor(name: string, slots): { string }
	local def = slots.plot[name] or slots.boats[name]
	return if def ~= nil then def.required else {}
end

-- Required names absent from `present` (a set of part names), sorted.
function WorldSlots.missing(name: string, present: { [string]: boolean }, slots): { string }
	local missing = {}
	for _, required in WorldSlots.requiredFor(name, slots) do
		if not present[required] then
			table.insert(missing, required)
		end
	end
	table.sort(missing)
	return missing
end

return WorldSlots
