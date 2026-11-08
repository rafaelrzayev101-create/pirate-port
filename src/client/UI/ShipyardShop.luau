-- The shipyard shop: boards (goods) and, from sea 2, the class cargo and
-- speed levels. Every card shows what the purchase gives right now
-- ("+25% груза · +7 за рейс", "рейс 45 → 41 с"); prices come from the
-- same shared modules the server charges with (Shipyard, CostCurve).

local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ships = require(Shared.logic.Ships)
local Shipyard = require(Shared.logic.Shipyard)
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

local make = Build.make

local ShipyardShop = {}

local panel: Panel.PanelHandle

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

local function firstShipId(data): string?
	return Shipyard.shipOrder(data.ships)[1]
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

local function levelCards(data, order: number)
	local shipId = firstShipId(data)
	if shipId == nil then
		return
	end
	local ship = data.ships[shipId]
	local levels = data.upgrades[ship.class] or { cargo = 0, speed = 0 }
	header(order, Strings.shipyard.levelsTitle)

	local cargoPrice = Shipyard.upgradePrice(data, ship.class, "cargo", config)
	local nowCargo = cargoWith(data, ship, nil)
	local nextData = table.clone(data)
	nextData.upgrades = { [ship.class] = { cargo = levels.cargo + 1, speed = levels.speed } }
	local route = Ships.routeSea(data, ship, config)
	local nextCargo = Ships.cargoUnits(nextData, ship, route, config, items)
	local interval = config.costCurve.milestoneInterval
	local milestone = (levels.cargo + 1) % interval == 0
	card(order + 1, {
		name = "Cargo",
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
		name = "Speed",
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
	if Shipyard.upgradesUnlocked(data, config) then
		levelCards(data, 10)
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
	State.onEvent(function(event)
		if event.kind ~= "purchase" then
			return
		end
		Juice.play("chime")
		Juice.flash(Theme.gold, 0.25)
		Juice.toast(if event.what == "goods" then Strings.shipyard.boughtBoard else Strings.shipyard.upgraded)
	end)
end

return ShipyardShop
