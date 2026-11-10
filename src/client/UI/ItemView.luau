-- How an item reads on screen: its name with the variant, rarity colour,
-- and what it does right now ("+5 к силе флота", "+25% груза").

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.logic.Items)
local NumberFormat = require(Shared.logic.NumberFormat)
local Ships = require(Shared.logic.Ships)
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local Strings = require(Shared.data.strings)
local Theme = require(script.Parent.Theme)

local ItemView = {}

function ItemView.def(itemId: string)
	return items[itemId]
end

function ItemView.title(itemId: string, variant: string): string
	local def = items[itemId]
	local name = if def then def.name else itemId
	local suffix = Strings.variant[variant]
	return if suffix ~= nil and suffix ~= "" then `{name} · {suffix}` else name
end

-- The card's effect text: the effect line when the item has an effect,
-- the fleet power line when its power is above 0, one under the other.
function ItemView.effect(itemId: string, variant: string): string
	local def = items[itemId]
	if def == nil then
		return ""
	end
	local lines = {}
	if def.effect ~= nil then
		local percent = NumberFormat.percent(Ships.variantValue(def, variant, config))
		table.insert(lines, string.format(Strings.items[def.effect], percent))
		-- A pet's coins and luck: the owner's cap on all pets together.
		local cap = if def.kind ~= "pet"
			then nil
			elseif def.role == "coins" then config.pets.coinCap
			elseif def.role == "luck" then config.pets.luckCap
			else nil
		if cap ~= nil then
			table.insert(lines, string.format(Strings.items.petCap, NumberFormat.percent(cap)))
		end
	end
	-- A legendary captain's skill (commit 5.4), one line each.
	for key in def.perks or {} do
		local skill = Strings.items.skills[key]
		if skill ~= nil then
			table.insert(lines, skill)
		end
	end
	local power = Items.power(def, variant, config)
	if power > 0 then
		table.insert(lines, string.format(Strings.items.fleetPower, NumberFormat.short(power)))
	end
	return table.concat(lines, "\n")
end

function ItemView.color(itemId: string): Color3
	local def = items[itemId]
	return if def then Theme.rarity[def.rarity] or Theme.text else Theme.text
end

function ItemView.rarityName(rarity: string): string
	return Strings.rarity[rarity] or rarity
end

return ItemView
