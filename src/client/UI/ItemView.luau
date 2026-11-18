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
local Tags = require(Shared.util.Tags)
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

-- An item's name label in its variant's look (docs/STYLE.md; stage 4 plan,
-- L1): a golden copy's name in the gold gradient with its shine
-- (Theme.goldGradient), a rainbow copy's -- and any secret item's, the
-- rainbow rarity of SPEC_ENGAGEMENT §6.1 -- turning round the hues
-- (RainbowCosmetics, Tags.RAINBOW); a normal copy in `normalColor` (the
-- label's usual colour, Theme.text by default). Safe on a reused label: it
-- undoes the last call's look first.
local GRADIENT = "VariantGradient"
function ItemView.paintVariant(label: TextLabel, itemId: string, variant: string, normalColor: Color3?)
	local old = label:FindFirstChild(GRADIENT)
	if old ~= nil then
		old:Destroy()
	end
	label:RemoveTag(Tags.RAINBOW)
	local def = items[itemId]
	if variant == "rainbow" or (def ~= nil and def.rarity == "secret") then
		label:AddTag(Tags.RAINBOW)
	elseif variant == "gold" then
		label.TextColor3 = Theme.white
		local gradient = Instance.new("UIGradient")
		gradient.Name = GRADIENT
		gradient.Color = Theme.goldGradient
		gradient.Rotation = 90
		gradient.Parent = label
	else
		label.TextColor3 = normalColor or Theme.text
	end
end

return ItemView
