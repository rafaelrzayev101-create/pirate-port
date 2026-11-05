-- How an item reads on screen: its name with the variant, rarity colour,
-- and what it does right now ("+5 к силе флота", "+25% груза").

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.logic.Items)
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

function ItemView.effect(itemId: string, variant: string): string
	local def = items[itemId]
	if def == nil then
		return ""
	end
	local power = Items.power(def, variant, config)
	if def.effect == "cargo" then
		return string.format(Strings.items.cargo, math.floor(power * 100 + 0.5))
	end
	return string.format(Strings.items.fleetPower, power)
end

function ItemView.color(itemId: string): Color3
	local def = items[itemId]
	return if def then Theme.rarity[def.rarity] or Theme.text else Theme.text
end

function ItemView.rarityName(rarity: string): string
	return Strings.rarity[rarity] or rarity
end

return ItemView
