-- The inventory window: fleet power, what each boat wears, and the hold
-- with a "Надеть" button on items that would improve a slot, "Слить" (the
-- merge view) and "Продать" on items "Надеть" has no slot for (stage 3
-- plan, part 4, decision 1: from 10:00 of play, one copy a press, a second
-- press within 3 s for epic and up, gold and rainbow).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.logic.Items)
local Pets = require(Shared.logic.Pets)
local NumberFormat = require(Shared.logic.NumberFormat)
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
local PetsPanel = require(script.Parent.PetsPanel)

local make = Build.make

local InventoryPanel = {}

local petsButton: TextButton? = nil

local panel: Panel.PanelHandle
local rowBuilders: { (parent: Instance, order: number) -> () } = {}

-- Seconds a "Точно?" press stays armed.
local CONFIRM_SECONDS = 3
local CONFIRM_RANK = { epic = true, legendary = true, mythic = true }
-- The armed sale: "<itemId>:<variant>" and until when (os.clock()).
local armed: { key: string, untilAt: number }? = nil

-- A sale that needs the second press.
local function needsConfirm(itemId: string, variant: string): boolean
	local def = items[itemId]
	return variant ~= "normal" or (def ~= nil and CONFIRM_RANK[def.rarity] == true)
end

-- Sales, auto-sell and "Снять" open at 10:00 of play.
local function canSellYet(data): boolean
	return data.stats ~= nil and data.stats.playSeconds >= config.ftue.quietEvents.untilSeconds
end

-- Whether the hold shows "Продать" for this item at all.
local function canSell(data, itemId: string): boolean
	return canSellYet(data) and Items.sellable(itemId, config, items)
end

local function text(props: { [string]: any }, children: { Instance }?): TextLabel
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
	return make("TextLabel", base, children)
end

-- The copies of one item -- normal, gold, rainbow -- show their names in
-- one size (stage 4 plan, V2; found in L2 at a wider window): TextScaled
-- fits each title alone, and the copy with "  ×2" meets the width while
-- the others meet the height. The smallest size an item's titles fit to
-- caps them all. Again when the panel's width changes.
local equalizeRound = 0
local function equalizeTitles()
	if panel == nil then
		return
	end
	equalizeRound += 1
	local round = equalizeRound
	local groups: { [string]: { TextLabel } } = {}
	for _, row in panel.content:GetChildren() do
		local title = row:FindFirstChild("Title")
		local cap = title and title:FindFirstChild("SameSize")
		local itemId = title and title:GetAttribute("ItemId")
		if title ~= nil and cap ~= nil and typeof(itemId) == "string" then
			(cap :: UITextSizeConstraint).MaxTextSize = 100
			groups[itemId] = groups[itemId] or {}
			table.insert(groups[itemId], title :: TextLabel)
		end
	end
	task.defer(function()
		-- TextScaled fits on the next frame.
		RunService.Heartbeat:Wait()
		if round ~= equalizeRound then
			return
		end
		for _, titles in groups do
			if #titles > 1 then
				local smallest = math.huge
				for _, title in titles do
					smallest = math.min(smallest, title.TextBounds.Y)
				end
				for _, title in titles do
					local cap = title:FindFirstChild("SameSize") :: UITextSizeConstraint?
					if cap ~= nil then
						cap.MaxTextSize = math.max(1, math.floor(smallest))
					end
				end
			end
		end
	end)
end

-- Lets the merge commit add a button to each hold row.
function InventoryPanel.addRowButton(builder: (row: Frame, itemId: string, variant: string, count: number) -> ())
	table.insert(rowBuilders, builder :: any)
end

-- `name`: Hold_<itemId>_<variant> or Ship_<shipId>_<slotId>, stable across
-- refreshes (Play checks press buttons by path).
local function itemRow(
	name: string,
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
		Name = name,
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
			Name = "Title",
			Position = UDim2.fromOffset(28, 6),
			Size = UDim2.new(1, -250, 0, 28),
			Text = ItemView.name(itemId)
				.. (if count and count > 1 then "  " .. string.format(Strings.inventory.count, count) else ""),
		}, { make("UITextSizeConstraint", { Name = "SameSize", MaxTextSize = 100 }) }),
		text({
			Name = "Effect",
			Position = UDim2.fromOffset(28, 36),
			Size = UDim2.new(1, -250, 0, effectHeight),
			Font = Theme.fontBody,
			TextColor3 = Theme.textDim,
			Text = effect,
		}),
	})
	local title = row:FindFirstChild("Title") :: TextLabel
	title:SetAttribute("ItemId", itemId)
	ItemView.paintVariant(title, itemId, variant)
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
	if petsButton ~= nil then
		petsButton.Visible = State.data ~= nil and PetsPanel.hasPets(State.data)
	end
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
		Text = string.format(Strings.inventory.fleetPower, NumberFormat.short(Items.fleetPower(data, items, config))),
		Parent = panel.content,
	})

	-- The auto-sell checkboxes (stage 3 plan, part 4, decision 2), from
	-- 10:00 of play like "Продать".
	if data.settings ~= nil and data.settings.autoSell ~= nil and canSellYet(data) then
		for _, rarity in { "common", "uncommon" } do
			local on = data.settings.autoSell[rarity] == true
			local toggle = Hud.button({
				Name = `AutoSell_{rarity}`,
				LayoutOrder = nextOrder(),
				Size = UDim2.new(1, -8, 0, 44),
				BackgroundColor3 = if on then Theme.green else Theme.panel,
				Text = string.format(
					if on then Strings.inventory.autoSellOn else Strings.inventory.autoSellOff,
					Strings.inventory.autoSell[rarity]
				),
				Parent = panel.content,
			})
			toggle.Activated:Connect(function()
				Juice.play("click")
				State.send("Item_AutoSell", rarity, not on)
			end)
		end
	end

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
				-- "Снять" at the dock (back with its cargo too, commit 5.6a),
				-- from 10:00 (stage 3 plan, part 4, decision 3); a ship at
				-- sea keeps what it sailed with.
				local buttons = nil
				if Ships.atDock(ship, State.gameNow()) and canSellYet(data) then
					local unequip = Hud.button({ Name = "Unequip", Text = Strings.inventory.unequip })
					local sent = false
					unequip.Activated:Connect(function()
						if sent then
							return
						end
						sent = true
						Juice.play("click")
						State.send("Ship_Unequip", shipId, slotId)
					end)
					buttons = { unequip }
				end
				itemRow(`Ship_{shipId}_{slotId}`, nextOrder(), equipped.id, equipped.variant, nil, buttons, ship)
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
				local isPet = items[itemId].kind == Pets.KIND
				-- A pet goes on the player (commit 5.3), anything else on a ship.
				local petSlot = if isPet and Items.mergePlan(data, itemId, variant, config) == nil
					then Pets.bestSlot(data, itemId, variant, config, items)
					else nil
				local shipId, slotId = nil, nil
				if not isPet then
					shipId, slotId = Items.bestSlotAtDock(data, itemId, variant, config, items, State.gameNow())
				end
				if petSlot ~= nil then
					local equip =
						Hud.button({ Name = "Equip", Text = Strings.inventory.equip, BackgroundColor3 = Theme.green })
					local sent = false
					equip.Activated:Connect(function()
						if sent then
							return
						end
						sent = true
						Juice.play("click")
						State.send("Pet_Equip", petSlot, itemId, variant)
					end)
					table.insert(buttons, equip)
				elseif shipId ~= nil then
					local equip =
						Hud.button({ Name = "Equip", Text = Strings.inventory.equip, BackgroundColor3 = Theme.green })
					equip.Activated:Connect(function()
						Juice.play("click")
						State.send("Ship_Equip", shipId, slotId, itemId, variant)
					end)
					table.insert(buttons, equip)
				elseif
					canSell(data, itemId)
					and (not isPet or petSlot == nil)
					and Items.bestSlot(data, itemId, variant, config, items) == nil
					and Items.mergePlan(data, itemId, variant, config) == nil
				then
					-- Only what "Надеть" has no slot for on any ship (an upgrade
					-- for a ship at sea waits for its return) and no merge is
					-- ready for: an upgrade is not for sale, copies merge first.
					local key = `{itemId}:{variant}`
					local price = NumberFormat.short(math.floor(Items.sellValue(itemId, variant, config, items)))
					local isArmed = armed ~= nil and armed.key == key and os.clock() < armed.untilAt
					local sell = Hud.button({
						Name = "Sell",
						Text = string.format(
							if isArmed then Strings.inventory.sellConfirm else Strings.inventory.sell,
							price
						),
						BackgroundColor3 = if isArmed then Theme.red else Theme.panel,
					})
					local sent = false
					sell.Activated:Connect(function()
						Juice.play("click")
						local current = armed
						if
							needsConfirm(itemId, variant)
							and not (current ~= nil and current.key == key and os.clock() < current.untilAt)
						then
							armed = { key = key, untilAt = os.clock() + CONFIRM_SECONDS }
							InventoryPanel.refresh()
							task.delay(CONFIRM_SECONDS, InventoryPanel.refresh)
							return
						end
						armed = nil
						-- Until the next sync rebuilds the row, this button sends nothing more.
						if sent then
							return
						end
						sent = true
						sell.AutoButtonColor = false
						State.send("Item_Sell", itemId, variant, 1)
					end)
					table.insert(buttons, sell)
				end
				local row = itemRow(`Hold_{itemId}_{variant}`, nextOrder(), itemId, variant, count, buttons)
				for _, builder in rowBuilders do
					(builder :: any)(row, itemId, variant, count)
				end
			end
		end
	end
	equalizeTitles()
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
	panel.content:GetPropertyChangedSignal("AbsoluteSize"):Connect(equalizeTitles)
	-- «Питомцы» from the first pet (commit G: the menu holds «Каталог»).
	local pets = Panel.headerButton(panel, "Pets", Strings.pets.title, 130)
	petsButton = pets
	pets.Visible = false
	pets.Activated:Connect(function()
		Juice.play("click")
		PetsPanel.open()
	end)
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
	State.onDockChanged(InventoryPanel.refresh)
	State.onEvent(function(event)
		if event.kind == "equipped" then
			Juice.play("chime", 1.1)
			Juice.flash(Theme.green, 0.2)
			Juice.toast(string.format(Strings.eggs.equipped, NumberFormat.short(event.fleetPower or 0)))
		elseif event.kind == "unequipped" then
			Juice.play("click")
			Juice.toast(
				string.format(Strings.inventory.unequipped, ItemView.title(event.itemId, event.variant or "normal"))
			)
		elseif event.kind == "item_sold" then
			Juice.play("chime")
			Juice.coins(event.coins or 0)
			Juice.toast(
				string.format(
					Strings.inventory.sold,
					ItemView.title(event.itemId, event.variant or "normal"),
					NumberFormat.short(event.coins or 0)
				)
			)
		end
	end)
end

return InventoryPanel
