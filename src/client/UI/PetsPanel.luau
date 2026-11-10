-- The pets window (stage 3 plan, answers 11-16, readings 3 and 5; commit
-- 5.3): the bonus sums with the owner's caps, the slots -- what each wears
-- with «Снять», an empty one, a closed one «с ворот N» -- and the hold's
-- pets with «Надеть» where Pets.bestSlot finds a slot. The menu button
-- shows from the first pet found.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Pets = require(Shared.logic.Pets)
local Items = require(Shared.logic.Items)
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

local PetsPanel = {}

local panel: Panel.PanelHandle
local menuButton: TextButton?

-- Whether the player has ever found a pet (the catalog keeps it: the
-- button stays after every pet is sold).
local function hasPets(data): boolean
	for itemId in data.catalog or {} do
		local def = items[itemId]
		if def ~= nil and def.kind == Pets.KIND then
			return true
		end
	end
	return false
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

local order = 0
local function nextOrder(): number
	order += 1
	return order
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

-- One row: rarity stripe, title, effect lines, an optional button.
local function petRow(name: string, itemId: string, variant: string, count: number?, button: TextButton?)
	local effect = ItemView.effect(itemId, variant)
	local _, breaks = string.gsub(effect, "\n", "")
	local effectHeight = 21 * (breaks + 1)
	local row = make("Frame", {
		Name = name,
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, -8, 0, 42 + effectHeight),
		BackgroundColor3 = Theme.panelLight,
		Parent = panel.content,
	}, {
		Build.corner(10),
		make("Frame", {
			Name = "Rarity",
			Position = UDim2.fromOffset(8, 8),
			Size = UDim2.fromOffset(10, 48),
			BackgroundColor3 = ItemView.color(itemId),
		}, { Build.corner(4) }),
		text({
			Name = "Title",
			Position = UDim2.fromOffset(28, 6),
			Size = UDim2.new(1, -150, 0, 28),
			Text = ItemView.title(itemId, variant)
				.. (if count and count > 1 then "  " .. string.format(Strings.inventory.count, count) else ""),
		}),
		text({
			Name = "Effect",
			Position = UDim2.fromOffset(28, 36),
			Size = UDim2.new(1, -150, 0, effectHeight),
			Font = Theme.fontBody,
			TextColor3 = Theme.textDim,
			Text = effect,
		}),
	})
	if button ~= nil then
		button.AnchorPoint = Vector2.new(1, 0.5)
		button.Position = UDim2.new(1, -10, 0.5, 0)
		button.Size = UDim2.fromOffset(108, 48)
		button.Parent = row
	end
end

function PetsPanel.refresh()
	local data = State.data
	if menuButton ~= nil then
		menuButton.Visible = data ~= nil and hasPets(data)
	end
	if not panel.isOpen() or data == nil then
		return
	end
	for _, child in panel.content:GetChildren() do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
	order = 0
	-- The bonuses, with the owner's caps (reading 3).
	local sums = Pets.sums(data, items, config)
	line(
		"Coins",
		string.format(
			Strings.pets.coins,
			NumberFormat.percent(math.min(sums.coins, config.pets.coinCap)),
			NumberFormat.percent(config.pets.coinCap)
		)
	)
	line(
		"Luck",
		string.format(
			Strings.pets.luck,
			NumberFormat.percent(math.min(sums.luck, config.pets.luckCap)),
			NumberFormat.percent(config.pets.luckCap)
		)
	)
	line("OpenSpeed", string.format(Strings.pets.openSpeed, NumberFormat.percent(sums.openSpeed)))
	-- The slots.
	for n, fromSea in config.pets.slotsFromSea do
		local slotId = `pet_{n}`
		local worn = data.pets and data.pets.equipped[slotId]
		if data.seaUnlocked < fromSea then
			line(`Slot_{n}`, string.format(Strings.pets.locked, n, fromSea), true)
		elseif worn == nil then
			line(`Slot_{n}`, string.format(Strings.pets.empty, n), true)
		else
			local off = Hud.button({ Name = "Unequip", Text = Strings.pets.unequip })
			local sent = false
			off.Activated:Connect(function()
				if sent then
					return
				end
				sent = true
				Juice.play("click")
				State.send("Pet_Unequip", slotId)
			end)
			petRow(`Slot_{n}`, worn.id, worn.variant, nil, off)
		end
	end
	-- The hold's pets.
	line("InHold", Strings.pets.inHold, true)
	local ids = {}
	for itemId in data.inventory or {} do
		local def = items[itemId]
		if def ~= nil and def.kind == Pets.KIND then
			table.insert(ids, itemId)
		end
	end
	table.sort(ids)
	local any = false
	for _, itemId in ids do
		for _, variant in Items.VARIANTS do
			local count = Items.count(data, itemId, variant)
			if count > 0 then
				any = true
				-- A merge first, as for every item: no «Надеть» while one is ready.
				local slotId = if Items.mergePlan(data, itemId, variant, config) == nil
					then Pets.bestSlot(data, itemId, variant, config, items)
					else nil
				local on = nil
				if slotId ~= nil then
					on = Hud.button({ Name = "Equip", Text = Strings.pets.equip, BackgroundColor3 = Theme.green })
					local sent = false
					on.Activated:Connect(function()
						if sent then
							return
						end
						sent = true
						Juice.play("click")
						State.send("Pet_Equip", slotId, itemId, variant)
					end)
				end
				petRow(`Hold_{itemId}_{variant}`, itemId, variant, count, on)
			end
		end
	end
	if not any then
		line("None", Strings.pets.none, true)
	end
end

function PetsPanel.open()
	panel.open()
	PetsPanel.refresh()
	Juice.play("whoosh")
end

function PetsPanel.init()
	panel = Panel.create("Pets", Strings.pets.title, Strings.pets.close)
	menuButton = Hud.addButton("Pets", Strings.pets.title, 4, function()
		if panel.isOpen() then
			panel.close()
		else
			PetsPanel.open()
		end
	end, Theme.icons.inventory);
	(menuButton :: TextButton).Visible = false
	State.onChanged(function()
		PetsPanel.refresh()
	end)
	State.onEvent(function(event)
		if event.kind == "pet_equipped" then
			Juice.play("chime", 1.1)
			Juice.toast(string.format(Strings.pets.equipped, ItemView.title(event.itemId, event.variant or "normal")))
		elseif event.kind == "pet_unequipped" then
			Juice.play("click")
			Juice.toast(string.format(Strings.pets.unequipped, ItemView.title(event.itemId, event.variant or "normal")))
		end
	end)
end

return PetsPanel
