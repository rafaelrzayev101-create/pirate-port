-- Warehouse stock under the coin counter: one line per resource held,
-- plus the current sea's resource even when empty. Each line ends with
-- the resource's market price now and its arrow against the price a
-- minute ago (SPEC_SYSTEMS §7; stage 4 plan, reading 6): ▲ / ▼ past
-- config.market.trendDeadZone, else none. Shared resources' prices come
-- from the server's attributes on ReplicatedStorage.Market (checked as
-- finite positive numbers, for show only); fish is priced here from the
-- profile's own S, its minute-old price sampled here too.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local config = require(Shared.data.config)
local Strings = require(Shared.data.strings)
local Ships = require(Shared.logic.Ships)
local Market = require(Shared.logic.Market)
local Warehouse = require(Shared.logic.Warehouse)
local NumberFormat = require(Shared.logic.NumberFormat)
local State = require(script.Parent.Parent.State)
local Build = require(script.Parent.Build)
local Theme = require(script.Parent.Theme)
local Hud = require(script.Parent.Hud)
local Juice = require(script.Parent.Juice)

local make = Build.make

local WarehousePanel = {}

local LINE_HEIGHT = 24
local STOCK_SHARE = 0.7
local PRICE_TICK_SECONDS = 5
local TREND_SECONDS = 60

local frame: Frame
local list: Frame
local sellButton: TextButton
-- The lines' price labels by resource, and own-market price samples.
local priceLabels: { [string]: TextLabel } = {}
local ownSamples: { [string]: { Market.Sample } } = {}

local function finitePositive(value: any): number?
	if typeof(value) == "number" and value > 0 and value < math.huge then
		return value
	end
	return nil
end

-- An own market's price (fish): the profile's S, decayed to the server's
-- now (the profile's `at` is the server's os.time()).
local function ownPrice(data, sea): number
	local S = 0
	local entry = (data.market or {})[sea.resourceId]
	if entry ~= nil and typeof(entry.S) == "number" and entry.S >= 0 and typeof(entry.at) == "number" then
		S = Warehouse.ownSupply(data, sea.resourceId, State.serverNow(), config)
	end
	return Market.price(S, sea.baseValue, config.market.K)
end

-- The market event on `resourceId` for this player (M2): its seconds left,
-- or nil -- none, or the player is before 10:00 of play (it doesn't reach
-- them: the price is shown without it and there's no tag).
local function eventLeft(data, resourceId: string): number?
	local market = ReplicatedStorage:FindFirstChild("Market")
	if market == nil or market:GetAttribute("Event") ~= resourceId then
		return nil
	end
	local left = market:GetAttribute("EventSecondsLeft")
	if typeof(left) ~= "number" or left <= 0 then
		return nil
	end
	return if data.stats.playSeconds >= config.ftue.quietEvents.untilSeconds then left else nil
end

-- (price now, price a minute ago) of a sea's resource, or nil.
local function prices(data, sea): (number?, number?)
	if sea.marketScope == "player" then
		return ownPrice(data, sea), Market.priceBefore(ownSamples[sea.resourceId] or {}, os.clock(), TREND_SECONDS)
	end
	local market = ReplicatedStorage:FindFirstChild("Market")
	if market == nil then
		return nil, nil
	end
	-- Without the event from the server; with it for a player past 10:00.
	local event = market:GetAttribute("Event")
	return Market.shownPrice(
		finitePositive(market:GetAttribute(sea.resourceId)),
		finitePositive(market:GetAttribute(`{sea.resourceId}_before`)),
		if typeof(event) == "string" then event else nil,
		sea.resourceId,
		data.stats.playSeconds >= config.ftue.quietEvents.untilSeconds,
		config
	)
end

local function refreshPrices()
	local data = State.data
	if data == nil then
		return
	end
	for _, sea in config.seas do
		local label = priceLabels[sea.resourceId]
		if label ~= nil then
			local now, old = prices(data, sea)
			if now == nil then
				label.Text = ""
			else
				local trend = if old ~= nil then Market.trend(now, old, config.market.trendDeadZone) else "flat"
				local arrow = if trend == "up" then " ▲" elseif trend == "down" then " ▼" else ""
				local left = eventLeft(data, sea.resourceId)
				label.Text = NumberFormat.price(now) .. arrow
				-- The market event's "x2": a pill of its own just outside the
				-- panel's right edge, by the price -- inside, a long price
				-- (156K from sea 5) leaves it no room but over the stock's
				-- text, and in the same text it would shrink the price's font.
				local pill = label:FindFirstChild("EventTag") :: TextLabel?
				if pill ~= nil then
					pill.Visible = left ~= nil
				end
				label.TextColor3 = if left ~= nil
					then Theme.gold
					elseif trend == "up" then Theme.priceUp
					elseif trend == "down" then Theme.priceDown
					else Theme.textDim
			end
		end
	end
end

-- Own markets: a price sample a tick (Market.addSample).
local function sampleOwn()
	local data = State.data
	if data == nil then
		return
	end
	local now = os.clock()
	for _, sea in config.seas do
		if sea.marketScope == "player" then
			local own = ownSamples[sea.resourceId] or {}
			ownSamples[sea.resourceId] = own
			Market.addSample(own, now, ownPrice(data, sea), TREND_SECONDS)
		end
	end
end

local function total(entry): number
	return (entry.units or 0) + (entry.goldUnits or 0) + (entry.rainbowUnits or 0)
end

local function refresh(data: { [string]: any })
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	table.clear(priceLabels)
	local warehouse = data.warehouse or {}
	local lines = 0
	local anyStock = false
	-- An empty line stays for the furthest open sea and for every sea a
	-- ship sails to (Ships.routeSea): after gate 3 the boats still bring
	-- bananas.
	local shown = { [data.seaUnlocked] = true }
	for _, ship in data.ships or {} do
		shown[Ships.routeSea(data, ship, config)] = true
	end
	for seaId, sea in config.seas do
		local entry = warehouse[sea.resourceId]
		local held = if entry then total(entry) else 0
		local capacity = Ships.capacity(data.seaUnlocked, config)
		anyStock = anyStock or held > 0
		if held > 0 or shown[seaId] then
			lines += 1
			local name = Strings.resources[sea.resourceId] or sea.resourceId
			local text = string.format(
				Strings.voyage.warehouseLine,
				name,
				NumberFormat.short(held),
				NumberFormat.short(capacity)
			)
			local price = make("TextLabel", {
				Name = "Price",
				Position = UDim2.fromScale(STOCK_SHARE, 0),
				Size = UDim2.fromScale(1 - STOCK_SHARE, 1),
				BackgroundTransparency = 1,
				Font = Theme.font,
				TextScaled = true,
				TextXAlignment = Enum.TextXAlignment.Right,
				TextColor3 = Theme.textDim,
				Text = "",
			})
			make("TextLabel", {
				Name = "EventTag",
				Size = UDim2.new(0, 30, 0.7, 0),
				Position = UDim2.new(1, 6, 0.15, 0),
				BackgroundColor3 = Theme.gold,
				Font = Theme.font,
				TextScaled = true,
				TextColor3 = Theme.panel,
				Text = string.format(Strings.announce.marketTag, config.market.event.multiplier),
				Visible = false,
				Parent = price,
			}, { make("UICorner", { CornerRadius = UDim.new(0.3, 0) }) })
			priceLabels[sea.resourceId] = price
			make("Frame", {
				Name = sea.resourceId,
				LayoutOrder = seaId,
				Size = UDim2.new(1, 0, 0, LINE_HEIGHT),
				BackgroundTransparency = 1,
				Parent = list,
			}, {
				make("TextLabel", {
					Name = "Stock",
					Size = UDim2.fromScale(STOCK_SHARE, 1),
					BackgroundTransparency = 1,
					Font = Theme.font,
					TextScaled = true,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextColor3 = if held >= capacity then Theme.red else Theme.text,
					Text = text,
				}),
				price,
			})
		end
	end
	frame.Size = UDim2.fromOffset(Theme.coinPanelWidth, 34 + lines * LINE_HEIGHT)
	sellButton.Visible = anyStock
	refreshPrices()
end

-- "Продать всё": every resource, in sea order (fish first), so fish
-- brought before the gate still sells with ftueBoost.
local function sellAll()
	local data = State.data
	if data == nil then
		return
	end
	for _, sea in config.seas do
		local entry = (data.warehouse or {})[sea.resourceId]
		if entry ~= nil and total(entry) > 0 then
			State.send("Warehouse_Sell", sea.resourceId, "all")
		end
	end
	Juice.play("click")
end

function WarehousePanel.init()
	list = make("Frame", {
		Name = "Lines",
		Position = UDim2.fromOffset(10, 30),
		Size = UDim2.new(1, -20, 1, -34),
		BackgroundTransparency = 1,
	}, {
		make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	frame = make("Frame", {
		Name = "Warehouse",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(Theme.coinPanelWidth, 58),
		BackgroundColor3 = Theme.panel,
		BackgroundTransparency = Theme.panelTransparency,
		Parent = Hud.leftColumn,
	}, {
		Build.corner(12),
		make("TextLabel", {
			Name = "Title",
			Position = UDim2.fromOffset(10, 4),
			Size = UDim2.new(1, -20, 0, 24),
			BackgroundTransparency = 1,
			Font = Theme.font,
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = Theme.textDim,
			Text = Strings.voyage.warehouse,
		}),
		list,
	})
	WarehousePanel.frame = frame
	sellButton = Hud.addAction("SellAll", Strings.voyage.sellAll, 3, sellAll)
	sellButton.BackgroundColor3 = Theme.blue
	sellButton.Visible = false
	State.onChanged(function(data, keys, full)
		if full or keys.warehouse or keys.seaUnlocked or keys.ships then
			refresh(data)
		elseif keys.market then
			refreshPrices()
		end
	end)
	task.spawn(function()
		local market = ReplicatedStorage:WaitForChild("Market")
		market.AttributeChanged:Connect(refreshPrices)
		refreshPrices()
	end)
	task.spawn(function()
		while true do
			sampleOwn()
			refreshPrices()
			task.wait(PRICE_TICK_SECONDS)
		end
	end)
end

return WarehousePanel
