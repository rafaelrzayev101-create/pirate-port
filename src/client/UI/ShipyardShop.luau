-- The shipyard shop: boards (goods), from sea 3 the rebuild into the sea's
-- class, and from sea 2 the cargo and speed levels of every class in the
-- fleet (the furthest sea's class first). Every card shows what the
-- purchase gives right now ("+25% груза · +7 за рейс", "рейс 45 → 41 с",
-- "доход 420 → 2.7K монет/мин"); prices come from the same shared modules
-- the server charges with (Shipyard, CostCurve).

local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ships = require(Shared.logic.Ships)
local Shipyard = require(Shared.logic.Shipyard)
local Slots = require(Shared.logic.Slots)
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

local ShipyardShop = {}

local panel: Panel.PanelHandle
-- A rebuild was asked for and the server has not answered yet: the button
-- takes no second press (two boats below the class would both be rebuilt).
-- The server's answer clears it -- the purchase, or a refusal of a rebuild
-- -- and, if no answer comes (a throttled request), so does a 3 s timeout.
local rebuildPending = false
local pendingToken = 0
local REBUILD_REFUSALS = { ship_at_sea = true, already_class = true, class_outdated = true, not_enough_coins = true }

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

-- One shop row: swatch, title, effect line, price button.
local function card(order: number, spec: { [string]: any })
	local buy = Hud.button({
		Name = "Buy",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(130, 52),
		BackgroundColor3 = if spec.enabled then Theme.gold else Theme.disabled,
		TextColor3 = if spec.enabled then Theme.textOnGold else Theme.text,
		Text = spec.buttonText,
	})
	buy.Activated:Connect(function()
		if spec.enabled then
			spec.onBuy()
			Juice.play("click")
		elseif spec.reason ~= nil then
			Juice.toast(spec.reason)
		end
	end)
	make("Frame", {
		Name = spec.name,
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, 84),
		BackgroundColor3 = Theme.panelLight,
		Parent = panel.content,
	}, {
		Build.corner(12),
		make("UIStroke", {
			Thickness = if spec.highlight then 3 else 0,
			Color = Theme.gold,
		}),
		make("Frame", {
			Name = "Swatch",
			Position = UDim2.fromOffset(10, 12),
			Size = UDim2.fromOffset(60, 60),
			BackgroundColor3 = spec.color,
		}, { Build.corner(10) }),
		text({ Position = UDim2.fromOffset(82, 10), Size = UDim2.new(1, -230, 0, 30), Text = spec.title }),
		text({
			Position = UDim2.fromOffset(82, 44),
			Size = UDim2.new(1, -230, 0, 26),
			Font = Theme.fontBody,
			TextColor3 = if spec.highlight then Theme.gold else Theme.textDim,
			Text = spec.effect,
		}),
		buy,
	})
end

local function header(order: number, title: string)
	text({
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, 30),
		TextColor3 = Theme.textDim,
		Text = title,
		Parent = panel.content,
	})
end

-- The rebuild into the furthest sea's class (stage 3 plan, part 1,
-- decision 4): the ship's coins a minute now and after, at the empty-market
-- price; inactive with "в рейсе" while every ship it could rebuild is at
-- sea (a ship back with its cargo stands at its dock, commit 5.6a).
local function rebuildCard(data, order: number)
	local offer = Shipyard.rebuildOffer(data, config, State.gameNow())
	if offer == nil then
		return
	end
	local before, after = Shipyard.rebuildIncome(data, offer, config, items)
	local index = table.find(Shipyard.shipOrder(data.ships), offer.shipId) or 1
	local effect = string.format(Strings.shipyard.rebuildEffect, NumberFormat.short(before), NumberFormat.short(after))
	if offer.blocker == "ship_at_sea" then
		effect ..= " · " .. Strings.shipyard.rebuildAtSea
	end
	card(order, {
		name = "Rebuild",
		title = string.format(Strings.shipyard.rebuildTitle, index, Strings.shipClassesInto[offer.classId] or ""),
		effect = effect,
		color = Theme.shipyard.cargo,
		buttonText = NumberFormat.short(offer.price),
		enabled = offer.blocker == nil and not rebuildPending,
		-- While the answer is on its way a press says nothing.
		reason = if rebuildPending
			then nil
			else Strings.refused[offer.blocker or ""] or Strings.refused.not_enough_coins,
		onBuy = function()
			rebuildPending = true
			pendingToken += 1
			local token = pendingToken
			State.send("Shipyard_Buy", offer.classId)
			task.delay(3, function()
				if rebuildPending and pendingToken == token then
					rebuildPending = false
					ShipyardShop.refresh()
				end
			end)
		end,
	})
end

-- Cargo the next voyage of `ship` would carry, with an optional board
-- swapped into its hull.
local function cargoWith(data, ship, board: { id: string, variant: string }?): number
	local probe = { class = ship.class, equipped = table.clone(ship.equipped) }
	if board ~= nil then
		probe.equipped.plank_1 = board
	end
	return Ships.cargoUnits(data, probe, Ships.routeSea(data, ship, config), config, items)
end

local function boardCard(data, order: number)
	local goods = config.shipyard.goods.plank_pine
	local def = items[goods.itemId]
	local blocker = Shipyard.boardBlocker(data, config)
	local shipId = Shipyard.emptyHull(data, config)
	local gain = 0
	if shipId ~= nil then
		local ship = data.ships[shipId]
		gain = cargoWith(data, ship, { id = def.id, variant = "normal" }) - cargoWith(data, ship, nil)
	end
	local affordable = data.coins >= goods.price
	card(order, {
		name = "Board",
		title = def.name,
		effect = if blocker == "board_limit" or blocker == "no_empty_hull"
			then Strings.shipyard.boardLimit
			else string.format(Strings.shipyard.boardEffect, math.floor((def.value or 0) * 100 + 0.5), gain),
		color = Theme.shipyard.board,
		buttonText = NumberFormat.short(goods.price),
		enabled = blocker == nil and affordable,
		reason = if blocker ~= nil then Strings.refused[blocker] else Strings.refused.not_enough_coins,
		onBuy = function()
			State.send("Shipyard_Buy", "plank_pine")
		end,
	})
end

-- The common engine of sea 7 (stage 3 plan, commit 5.6b): one a ship's
-- engine slot in the fleet; shown once the fleet has an engine slot.
local function engineCard(data, order: number)
	local slots = Slots.fleetCount(data, "engine", config)
	local goods = config.shipyard.goods.engine_s7_common
	if slots == 0 or goods == nil then
		return
	end
	local def = items[goods.itemId]
	local blocker = Shipyard.goodsBlocker(data, goods, config, items)
	local price = Shipyard.goodsPrice(goods, data, config)
	card(order, {
		name = "Engine",
		title = def.name,
		effect = string.format(Strings.shipyard.engineEffect, Shipyard.bought(data, "engine"), slots),
		color = Theme.shipyard.board,
		buttonText = NumberFormat.short(price),
		enabled = blocker == nil and data.coins >= price,
		reason = if blocker ~= nil then Strings.refused[blocker] else Strings.refused.not_enough_coins,
		onBuy = function()
			State.send("Shipyard_Buy", "engine_s7_common")
		end,
	})
end

-- Cargo and speed levels of the class of `shipId` (levels belong to the
-- class and act on all its ships).
local function levelCards(data, shipId: string, order: number)
	local ship = data.ships[shipId]
	local levels = data.upgrades[ship.class] or { cargo = 0, speed = 0 }
	header(
		order,
		if ship.class == "boat"
			then Strings.shipyard.levelsTitle
			else string.format(Strings.shipyard.levelsTitleClass, Strings.shipClasses[ship.class] or ship.class)
	)

	local cargoPrice = Shipyard.upgradePrice(data, ship.class, "cargo", config)
	local nowCargo = cargoWith(data, ship, nil)
	local nextData = table.clone(data)
	nextData.upgrades = { [ship.class] = { cargo = levels.cargo + 1, speed = levels.speed } }
	local route = Ships.routeSea(data, ship, config)
	local nextCargo = Ships.cargoUnits(nextData, ship, route, config, items)
	local interval = config.costCurve.milestoneInterval
	local milestone = (levels.cargo + 1) % interval == 0
	card(order + 1, {
		name = "Cargo_" .. ship.class,
		title = string.format(Strings.shipyard.cargo, levels.cargo),
		effect = string.format(Strings.shipyard.cargoEffect, nowCargo, nextCargo) .. " · " .. (if milestone
			then Strings.shipyard.milestone
			else string.format(Strings.shipyard.milestoneIn, interval - levels.cargo % interval)),
		color = Theme.shipyard.cargo,
		buttonText = NumberFormat.short(cargoPrice),
		enabled = data.coins >= cargoPrice,
		reason = Strings.refused.not_enough_coins,
		highlight = milestone,
		onBuy = function()
			State.send("Ship_Upgrade", shipId, "cargo")
		end,
	})

	local speedPrice = Shipyard.upgradePrice(data, ship.class, "speed", config)
	local nowDuration = Ships.duration(data, ship, route, config, items)
	nextData.upgrades = { [ship.class] = { cargo = levels.cargo, speed = levels.speed + 1 } }
	local nextDuration = Ships.duration(nextData, ship, route, config, items)
	card(order + 2, {
		name = "Speed_" .. ship.class,
		title = string.format(Strings.shipyard.speed, levels.speed),
		effect = string.format(
			Strings.shipyard.speedEffect,
			string.format("%.1f", nowDuration),
			string.format("%.1f", nextDuration)
		),
		color = Theme.shipyard.speed,
		buttonText = NumberFormat.short(speedPrice),
		enabled = data.coins >= speedPrice,
		reason = Strings.refused.not_enough_coins,
		onBuy = function()
			State.send("Ship_Upgrade", shipId, "speed")
		end,
	})
end

function ShipyardShop.refresh()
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
	boardCard(data, 1)
	rebuildCard(data, 2)
	engineCard(data, 3)
	if Shipyard.upgradesUnlocked(data, config) then
		-- One block per class in the fleet, the furthest sea's class first,
		-- through the first ship of that class in dock order.
		local byClass, classes = {}, {}
		for _, shipId in Shipyard.shipOrder(data.ships) do
			local class = data.ships[shipId].class
			if byClass[class] == nil then
				byClass[class] = shipId
				table.insert(classes, class)
			end
		end
		table.sort(classes, function(a, b)
			return config.shipClasses[a].seaId > config.shipClasses[b].seaId
		end)
		for index, class in classes do
			levelCards(data, byClass[class], 10 * index)
		end
	end
end

function ShipyardShop.open()
	panel.open()
	ShipyardShop.refresh()
	Juice.play("whoosh")
end

function ShipyardShop.isOpen(): boolean
	return panel.isOpen()
end

function ShipyardShop.init()
	panel = Panel.create("Shipyard", Strings.shipyard.title, Strings.shipyard.close)
	Hud.addButton("Shipyard", Strings.shipyard.title, 1, function()
		if panel.isOpen() then
			panel.close()
		else
			ShipyardShop.open()
		end
	end, Theme.icons.shipyard)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt:GetAttribute("OpensShop") then
			ShipyardShop.open()
		end
	end)
	State.onChanged(function()
		ShipyardShop.refresh()
	end)
	State.onDockChanged(ShipyardShop.refresh)
	State.onEvent(function(event)
		if event.kind == "refused" and rebuildPending and REBUILD_REFUSALS[event.reason] then
			-- The server refused the rebuild: the button works again.
			rebuildPending = false
			ShipyardShop.refresh()
			return
		end
		if event.kind ~= "purchase" then
			return
		end
		Juice.play("chime")
		Juice.flash(Theme.gold, 0.25)
		if event.what == "class" then
			-- The state listeners ran before this event, while the flag was
			-- still up: draw the window again for the next ship's row.
			rebuildPending = false
			ShipyardShop.refresh()
			Juice.toast(string.format(Strings.shipyard.rebuilt, Strings.shipClassesInto[event.classId] or ""))
			return
		end
		if event.what == "goods" and not Items.shipyardOnly(event.itemId, config) then
			Juice.toast(string.format(Strings.shipyard.boughtGoods, ItemView.title(event.itemId, "normal")))
			return
		end
		Juice.toast(if event.what == "goods" then Strings.shipyard.boughtBoard else Strings.shipyard.upgraded)
	end)
end

return ShipyardShop
