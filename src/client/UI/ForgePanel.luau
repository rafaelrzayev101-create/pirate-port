-- The forge window (stage 3 plan, commit 5.5; owner's answers 15 and 17):
-- two tabs. «Редкость» lists the hold's copies that can go one rarity up
-- -- the copy, the item it becomes with its effect, and the price on the
-- button. «Вид» lists the groups of three or more copies of one sea,
-- rarity and variant (no captains) and, for the group picked, every item
-- it may become, free; the three copies given are named on the group (the
-- most numerous first, the chosen item's own copies last). Opened by the
-- «Кузница» prompt on the anvil (the building stands from gate 5).

local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Forge = require(Shared.logic.Forge)
local NumberFormat = require(Shared.logic.NumberFormat)
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local Strings = require(Shared.data.strings)
local State = require(script.Parent.Parent.State)
local Build = require(script.Parent.Build)
local Theme = require(script.Parent.Theme)
local Hud = require(script.Parent.Hud)
local Juice = require(script.Parent.Juice)
local Panel = require(script.Parent.Panel)
local ItemView = require(script.Parent.ItemView)

local make = Build.make

local ForgePanel = {}

local panel: Panel.PanelHandle
local tab = "rarity"
-- The kind group picked: "<sea>_<rarity>_<variant>" (no dots: a row's
-- name is a path step for the Play checks).
local picked: string? = nil
local order = 0

local VARIANTS = { "normal", "gold", "rainbow" }

local function nextOrder(): number
	order += 1
	return order
end

local function text(props: { [string]: any }): TextLabel
	local base = {
		BackgroundTransparency = 1,
		Font = Theme.font,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.text,
	}
	for key, value in props do
		base[key] = value
	end
	return make("TextLabel", base)
end

local function line(name: string, value: string, dim: boolean?)
	text({
		Name = name,
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, -8, 0, 28),
		TextColor3 = if dim then Theme.textDim else Theme.text,
		Text = value,
		Parent = panel.content,
	})
end

local function tabs()
	local row = make("Frame", {
		Name = "Tabs",
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, -8, 0, 48),
		BackgroundTransparency = 1,
		Parent = panel.content,
	}, {
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
		}),
	})
	for index, entry in { { "rarity", Strings.forge.tabRarity }, { "kind", Strings.forge.tabKind } } do
		local id, label = entry[1], entry[2]
		local button = Hud.button({
			Name = `Tab_{id}`,
			LayoutOrder = index,
			Size = UDim2.fromOffset(150, 48),
			BackgroundColor3 = if tab == id then Theme.gold else Theme.panelLight,
			TextColor3 = if tab == id then Theme.textOnGold else Theme.text,
			Text = label,
		})
		button.Parent = row
		button.Activated:Connect(function()
			if tab ~= id then
				Juice.play("click")
				tab = id
				picked = nil
				ForgePanel.refresh()
			end
		end)
	end
end

-- A row: a rarity strip, a title, an arrow line, an effect, a button.
local function itemRow(name: string, title: string, arrow: string?, effect: string, buttonText: string, active: boolean)
	local _, breaks = string.gsub(effect, "\n", "")
	local effectHeight = if effect == "" then 0 else 21 * (breaks + 1)
	local arrowHeight = if arrow then 24 else 0
	local row = make("Frame", {
		Name = name,
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, -8, 0, math.max(64, 40 + arrowHeight + effectHeight)),
		BackgroundColor3 = Theme.panelLight,
		Parent = panel.content,
	}, {
		Build.corner(10),
		text({
			Name = "Title",
			Position = UDim2.fromOffset(14, 6),
			Size = UDim2.new(1, -170, 0, 28),
			Text = title,
		}),
	})
	if arrow then
		text({
			Name = "Arrow",
			Position = UDim2.fromOffset(14, 36),
			Size = UDim2.new(1, -170, 0, 22),
			TextColor3 = Theme.gold,
			Text = arrow,
			Parent = row,
		})
	end
	if effect ~= "" then
		text({
			Name = "Effect",
			Position = UDim2.fromOffset(14, 36 + arrowHeight),
			Size = UDim2.new(1, -170, 0, effectHeight),
			Font = Theme.fontBody,
			TextColor3 = Theme.textDim,
			Text = effect,
			Parent = row,
		})
	end
	local button = Hud.button({
		Name = "Action",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(130, 52),
		BackgroundColor3 = if active then Theme.gold else Theme.disabled,
		TextColor3 = if active then Theme.textOnGold else Theme.text,
		Text = buttonText,
	})
	button.Parent = row
	return button
end

-- The hold's copies, in a stable order: furthest sea first, then rarity,
-- then id, then variant.
local function holdCopies(data): { { itemId: string, variant: string, count: number } }
	local rank = {}
	for index, rarity in config.eggs.rarityOrder do
		rank[rarity] = index
	end
	local list = {}
	for itemId, entry in data.inventory or {} do
		local def = items[itemId]
		if def ~= nil then
			for _, variant in VARIANTS do
				local count = entry[variant] or 0
				if count > 0 then
					table.insert(list, { itemId = itemId, variant = variant, count = count })
				end
			end
		end
	end
	table.sort(list, function(a, b)
		local da, db = items[a.itemId], items[b.itemId]
		if da.seaId ~= db.seaId then
			return da.seaId > db.seaId
		end
		if rank[da.rarity] ~= rank[db.rarity] then
			return (rank[da.rarity] or 0) < (rank[db.rarity] or 0)
		end
		if a.itemId ~= b.itemId then
			return a.itemId < b.itemId
		end
		local va: number = table.find(VARIANTS, a.variant) or 0
		local vb: number = table.find(VARIANTS, b.variant) or 0
		return va < vb
	end)
	return list
end

local function rarityTab(data)
	line("Hint", Strings.forge.rarityHint, true)
	local any = false
	for _, copy in holdCopies(data) do
		local target = Forge.rarityTarget(copy.itemId, config, items)
		if target ~= nil then
			any = true
			local price = Forge.rarityPrice(copy.itemId, copy.variant, data, config, items) :: number
			local affordable = data.coins >= price
			local button = itemRow(
				`Up_{copy.itemId}_{copy.variant}`,
				`{ItemView.title(copy.itemId, copy.variant)} ×{copy.count}`,
				string.format(Strings.forge.arrow, ItemView.title(target, copy.variant)),
				ItemView.effect(target, copy.variant),
				NumberFormat.short(price),
				affordable
			)
			local sent = false
			button.Activated:Connect(function()
				if sent then
					return
				end
				if not affordable then
					Juice.toast(Strings.refused.not_enough_coins)
					return
				end
				sent = true
				Juice.play("click")
				State.send("Forge_Rarity", copy.itemId, copy.variant)
			end)
		end
	end
	if not any then
		line("None", Strings.forge.noneRarity, true)
	end
end

-- The groups of kind-forgeable copies: "<sea>_<rarity>_<variant>" -> the
-- copies, the most numerous first.
local function kindGroups(data)
	local groups, keys = {}, {}
	for _, copy in holdCopies(data) do
		if #Forge.kindTargets(copy.itemId, config, items) > 0 then
			local def = items[copy.itemId]
			local key = `{def.seaId}_{def.rarity}_{copy.variant}`
			local group = groups[key]
			if group == nil then
				group = { seaId = def.seaId, rarity = def.rarity, variant = copy.variant, copies = {}, total = 0 }
				groups[key] = group
				table.insert(keys, key)
			end
			table.insert(group.copies, copy)
			group.total += copy.count
		end
	end
	local list = {}
	for _, key in keys do
		local group = groups[key]
		if group.total >= config.forge.kindInputs then
			table.sort(group.copies, function(a, b)
				if a.count ~= b.count then
					return a.count > b.count
				end
				return a.itemId < b.itemId
			end)
			group.key = key
			table.insert(list, group)
		end
	end
	return list
end

-- The three copies given for `targetId`: the most numerous first, the
-- target's own copies only when nothing else is left.
local function inputsFor(group, targetId: string?): { string }
	local inputs = {}
	for pass = 1, 2 do
		for _, copy in group.copies do
			local own = copy.itemId == targetId
			if (pass == 1 and not own) or (pass == 2 and own) then
				local taken = 0
				for _, id in inputs do
					if id == copy.itemId then
						taken += 1
					end
				end
				while taken < copy.count and #inputs < config.forge.kindInputs do
					table.insert(inputs, copy.itemId)
					taken += 1
				end
			end
		end
	end
	return inputs
end

-- The copies given, one line a distinct item with its count («×2»); the
-- variant is on the group's title already.
local function namesOf(inputs: { string }): string
	local distinct, counts = {}, {}
	for _, itemId in inputs do
		if counts[itemId] == nil then
			counts[itemId] = 0
			table.insert(distinct, itemId)
		end
		counts[itemId] += 1
	end
	local names = {}
	for _, itemId in distinct do
		local name = ItemView.title(itemId, "normal")
		table.insert(names, if counts[itemId] > 1 then `{name} ×{counts[itemId]}` else name)
	end
	return table.concat(names, "\n")
end

local function kindTab(data)
	line("Hint", Strings.forge.kindHint, true)
	local groups = kindGroups(data)
	if #groups == 0 then
		line("None", Strings.forge.noneKind, true)
		return
	end
	for _, group in groups do
		local suffix = if group.variant == "normal" then "" else ` · {Strings.variant[group.variant]}`
		local button = itemRow(
			`Group_{group.key}`,
			string.format(Strings.forge.group, group.seaId, ItemView.rarityName(group.rarity), suffix, group.total),
			nil,
			string.format(Strings.forge.give, namesOf(inputsFor(group, nil))),
			if picked == group.key then "▲" else "▼",
			true
		)
		button.Activated:Connect(function()
			Juice.play("click")
			picked = if picked == group.key then nil else group.key
			ForgePanel.refresh()
		end)
		if picked == group.key then
			for _, targetId in Forge.kindTargets(group.copies[1].itemId, config, items) do
				local inputs = inputsFor(group, targetId)
				-- Three of its own copies into one of them only burns two.
				local own = 0
				for _, itemId in inputs do
					own += if itemId == targetId then 1 else 0
				end
				if own == #inputs then
					continue
				end
				local effect = ItemView.effect(targetId, group.variant)
				local give = string.format(Strings.forge.give, namesOf(inputs))
				local target = itemRow(
					`Kind_{targetId}`,
					ItemView.title(targetId, group.variant),
					nil,
					if effect == "" then give else `{effect}\n{give}`,
					Strings.forge.reforge,
					true
				)
				local sent = false
				target.Activated:Connect(function()
					if sent then
						return
					end
					sent = true
					Juice.play("click")
					State.send("Forge_Kind", inputs[1], inputs[2], inputs[3], group.variant, targetId)
				end)
			end
		end
	end
end

function ForgePanel.refresh()
	if not panel.isOpen() then
		return
	end
	for _, child in panel.content:GetChildren() do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
	order = 0
	local data = State.data
	if data == nil then
		return
	end
	if not Forge.isOpen(data, config) then
		line("Closed", string.format(Strings.forge.closed, config.forge.opensAtSea))
		return
	end
	tabs()
	if tab == "rarity" then
		rarityTab(data)
	else
		kindTab(data)
	end
end

function ForgePanel.open()
	panel.open()
	ForgePanel.refresh()
	Juice.play("whoosh")
end

function ForgePanel.init()
	panel = Panel.create("Forge", Strings.forge.title, Strings.forge.close, function()
		picked = nil
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt:GetAttribute("OpensForge") then
			ForgePanel.open()
		end
	end)
	State.onChanged(function(_, keys, full)
		if full or keys.inventory or keys.coins or keys.seaUnlocked then
			ForgePanel.refresh()
		end
	end)
	State.onEvent(function(event)
		if event.kind == "forge_rarity" or event.kind == "forge_kind" then
			Juice.play("chime", 1.05)
			Juice.toast(string.format(Strings.forge.done, ItemView.title(event.itemId, event.variant)))
		end
	end)
end

return ForgePanel
