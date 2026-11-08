-- The inventory window: fleet power, what each boat wears, and the hold
-- with a "Надеть" button on items that would improve a slot. Merging
-- arrives with the merge commit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.logic.Items)
local Slots = require(Shared.logic.Slots)
local Ships = require(Shared.logic.Ships)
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

local InventoryPanel = {}

local panel: Panel.PanelHandle
local rowBuilders: { (parent: Instance, order: number) -> () } = {}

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

-- Lets the merge commit add a button to each hold row.
function InventoryPanel.addRowButton(builder: (row: Frame, itemId: string, variant: string, count: number) -> ())
	table.insert(rowBuilders, builder :: any)
end

local function itemRow(
	order: number,
	itemId: string,
	variant: string,
	count: number?,
	buttons: { TextButton }?,
	ship: { [string]: any }?
)
	-- The effect and power lines, plus "без паруса..." under a mast whose
	-- ship has no sail with speed; the row grows with them, 21 px a line.
	local effect = ItemView.effect(itemId, variant)
	local def = ItemView.def(itemId)
	if
		ship ~= nil
		and def ~= nil
		and def.effect == "sailBoost"
		and Ships.effectSum(ship, "sailSpeed", items, config) <= 0
	then
		effect = if effect == "" then Strings.items.mastIdle else effect .. "\n" .. Strings.items.mastIdle
	end
	local _, breaks = string.gsub(effect, "\n", "")
	local effectHeight = if breaks == 0 then 22 else 21 * (breaks + 1)
	local row = make("Frame", {
		LayoutOrder = order,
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
			Position = UDim2.fromOffset(28, 6),
			Size = UDim2.new(1, -250, 0, 28),
			Text = ItemView.title(itemId, variant)
				.. (if count and count > 1 then "  " .. string.format(Strings.inventory.count, count) else ""),
		}),
		text({
			Name = "Effect",
			Position = UDim2.fromOffset(28, 36),
			Size = UDim2.new(1, -250, 0, effectHeight),
			Font = Theme.fontBody,
			TextColor3 = Theme.textDim,
			Text = effect,
		}),
	})
	local buttonList: { TextButton } = buttons or {}
	for index, button in buttonList do
		button.AnchorPoint = Vector2.new(1, 0.5)
		button.Position = UDim2.new(1, -10 - (index - 1) * 116, 0.5, 0)
		button.Size = UDim2.fromOffset(108, 48)
		button.Parent = row
	end
	return row
end

function InventoryPanel.refresh()
	if not panel.isOpen() then
		return
	end
	for _, child in panel.content:GetChildren() do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
	local data = State.data
	if data == nil then
		return
	end
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	text({
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, -8, 0, 34),
		TextColor3 = Theme.gold,
		Text = string.format(Strings.inventory.fleetPower, Items.fleetPower(data, items, config)),
		Parent = panel.content,
	})

	text({
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, -8, 0, 28),
		TextColor3 = Theme.textDim,
		Text = Strings.inventory.onShips,
		Parent = panel.content,
	})
	for index, shipId in Slots.shipOrder(data.ships) do
		local ship = data.ships[shipId]
		text({
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, -8, 0, 26),
			Text = string.format(Strings.inventory.shipName, index),
			Parent = panel.content,
		})
		for _, slotId in Slots.ids(ship.class, config) do
			local equipped = ship.equipped[slotId]
			if equipped ~= nil then
				itemRow(nextOrder(), equipped.id, equipped.variant, nil, nil, ship)
			end
		end
	end

	text({
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, -8, 0, 28),
		TextColor3 = Theme.textDim,
		Text = Strings.inventory.inHold,
		Parent = panel.content,
	})
	local ids = {}
	for itemId in data.inventory or {} do
		table.insert(ids, itemId)
	end
	table.sort(ids)
	local any = false
	for _, itemId in ids do
		for _, variant in Items.VARIANTS do
			local count = Items.count(data, itemId, variant)
			if count > 0 and items[itemId] ~= nil then
				any = true
				local buttons = {}
				local shipId, slotId = Items.bestSlot(data, itemId, variant, config, items)
				if shipId ~= nil then
					local equip = Hud.button({ Text = Strings.inventory.equip, BackgroundColor3 = Theme.green })
					equip.Activated:Connect(function()
						Juice.play("click")
						State.send("Ship_Equip", shipId, slotId, itemId, variant)
					end)
					table.insert(buttons, equip)
				end
				local row = itemRow(nextOrder(), itemId, variant, count, buttons)
				for _, builder in rowBuilders do
					(builder :: any)(row, itemId, variant, count)
				end
			end
		end
	end
	if not any then
		text({
			LayoutOrder = nextOrder(),
			Size = UDim2.new(1, -8, 0, 28),
			Font = Theme.fontBody,
			TextColor3 = Theme.textDim,
			Text = Strings.inventory.empty,
			Parent = panel.content,
		})
	end
end

function InventoryPanel.open()
	panel.open()
	InventoryPanel.refresh()
	Juice.play("whoosh")
end

function InventoryPanel.init()
	panel = Panel.create("Inventory", Strings.inventory.title, Strings.inventory.close)
	Hud.addButton("Inventory", Strings.inventory.title, 3, function()
		if panel.isOpen() then
			panel.close()
		else
			InventoryPanel.open()
		end
	end, Theme.icons.inventory)
	State.onChanged(function()
		InventoryPanel.refresh()
	end)
	State.onEvent(function(event)
		if event.kind == "equipped" then
			Juice.play("chime", 1.1)
			Juice.flash(Theme.green, 0.2)
			Juice.toast(string.format(Strings.eggs.equipped, event.fleetPower or 0))
		end
	end)
end

return InventoryPanel
