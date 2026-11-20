-- The server's market (SPEC_SYSTEMS §7): recent supply S of each resource
-- whose sea has marketScope "server", decayed lazily (5% per minute)
-- whenever it is read. One market per server, shared by every player on
-- it. Fish (marketScope "player") is priced per player from the profile
-- (Warehouse.sellOnMarket), not here.
--
-- Prices for the warehouse (stage 4 plan, reading 6, commit M1): every
-- PRICE_TICK_SECONDS and after every sale the server writes, on the
-- folder ReplicatedStorage.Market, each shared resource's price now
-- (attribute "<resourceId>") and a minute ago ("<resourceId>_before").
-- Only the server writes them; they are for show -- a sale prices itself
-- again from S. No Remote.
--
-- The market event (SPEC_SYSTEMS §7; stage 4 plan, M2, reading 5): Market's
-- clock on the server's interval clock; at each hour one shared resource of
-- a sea open to a present player with 10:00 of play (none -- the hour
-- waits) gets x multiplier to its base for durationMinutes. A sale asks
-- MarketService.eventMult (Warehouse leaves a seller before 10:00 at x1).
-- The folder gets Event (the resource or "") and EventSecondsLeft; the
-- prices and their samples stay without the event (a player before 10:00
-- sells without it), the client puts it in (Market.shownPrice). The
-- banner Announce("market_event", "", { resourceId, secondsLeft }) goes
-- once an event to each player with 10:00 of play who has its sea open --
-- at the start, or later when they join or reach 10:00 in it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Market = require(Shared.logic.Market)
local Warehouse = require(Shared.logic.Warehouse)
local config = require(Shared.data.config)
local PlayerData = require(script.Parent.PlayerData)
local Remotes = require(script.Parent.Remotes)

local MarketService = {}

-- Twice as often as a price's digits change to the eye (my number).
local PRICE_TICK_SECONDS = 5
local TREND_SECONDS = 60

local supply: { [string]: { S: number, at: number } } = {}
local folder: Folder? = nil
-- Each shared resource's price samples, oldest first, one per tick: the
-- one a minute old is the trend's "before".
local samples: { [string]: { Market.Sample } } = {}
local sharedResources: { { resourceId: string, base: number } } = {}
local rng = Random.new()
local rngLike = {
	NextNumber = function()
		return rng:NextNumber()
	end,
}
local event: Market.EventState
-- The event's number, and the event each player was told about.
local eventIndex = 0
local told: { [Player]: number } = {}
-- Less than this left: no banner.
local MIN_SECONDS_LEFT = 3

-- S for `resourceId`, decayed to now (server interval clock, §0).
function MarketService.supply(resourceId: string): number
	local now = os.clock()
	local entry = supply[resourceId]
	if entry == nil then
		return 0
	end
	entry.S = Market.decaySupply(entry.S, (now - entry.at) / 60, config.market.decayPerMinute)
	entry.at = now
	return entry.S
end

-- The price of a shared resource now (without the event).
function MarketService.price(resourceId: string, base: number): number
	return Market.price(MarketService.supply(resourceId), base, config.market.K)
end

-- The market event's x to `resourceId`'s base now (1 when it isn't on).
function MarketService.eventMult(resourceId: string): number
	if event == nil then
		return 1
	end
	return Market.eventMult(event, resourceId, os.clock(), config)
end

local function publish(resourceId: string, base: number)
	if folder == nil then
		return
	end
	local now = os.clock()
	folder:SetAttribute(resourceId, MarketService.price(resourceId, base))
	local old = Market.priceBefore(samples[resourceId] or {}, now, TREND_SECONDS)
	if old ~= nil then
		folder:SetAttribute(`{resourceId}_before`, old)
	end
end

local function tick()
	local now = os.clock()
	for _, entry in sharedResources do
		local price = MarketService.price(entry.resourceId, entry.base)
		Market.addSample(samples[entry.resourceId], now, price, TREND_SECONDS)
		publish(entry.resourceId, entry.base)
	end
end

local function quietOver(data): boolean
	return data ~= nil and data.stats.playSeconds >= config.ftue.quietEvents.untilSeconds
end

-- Tells each player with 10:00 of play and the event's sea open about the
-- event on, once an event.
local function tell()
	local resourceId, left = Market.eventNow(event, os.clock())
	if folder ~= nil then
		folder:SetAttribute("Event", resourceId or "")
		folder:SetAttribute("EventSecondsLeft", math.floor(left))
	end
	if resourceId == nil or left < MIN_SECONDS_LEFT then
		return
	end
	local seaId = Warehouse.seaOf(resourceId, config) or math.huge
	for _, player in Players:GetPlayers() do
		local data = PlayerData.get(player)
		if told[player] ~= eventIndex and quietOver(data) and (data :: any).seaUnlocked >= seaId then
			told[player] = eventIndex
			Remotes.fire(
				player,
				"Announce",
				"market_event",
				"",
				{ resourceId = resourceId, secondsLeft = math.floor(left) }
			)
		end
	end
end

local function candidates(): { string }
	local present = {}
	for _, player in Players:GetPlayers() do
		local data = PlayerData.get(player)
		if data ~= nil then
			table.insert(present, { playSeconds = data.stats.playSeconds, seaUnlocked = data.seaUnlocked })
		end
	end
	return Market.eventCandidates(present, config)
end

local function startedNow()
	eventIndex += 1
	local resourceId = Market.eventNow(event, os.clock())
	print(`[MarketService] the market event: {resourceId} x{config.market.event.multiplier}`)
	tick()
end

-- Studio-only (DevService): the event on `resourceId` now, for its length.
function MarketService.forceEvent(resourceId: string): boolean
	if not MarketService.isShared(resourceId) then
		return false
	end
	local now = os.clock()
	event.resourceId = resourceId
	event.startedAt = now
	event.endsAt = now + config.market.event.durationMinutes * 60
	startedNow()
	tell()
	return true
end

function MarketService.setSupply(resourceId: string, S: number)
	supply[resourceId] = { S = S, at = os.clock() }
	for _, entry in sharedResources do
		if entry.resourceId == resourceId then
			publish(resourceId, entry.base)
		end
	end
end

-- Whether `resourceId` has a shared market (Dev_MarketSale checks it).
function MarketService.isShared(resourceId: string): boolean
	for _, entry in sharedResources do
		if entry.resourceId == resourceId then
			return true
		end
	end
	return false
end

function MarketService.init()
	for _, sea in config.seas do
		if sea.marketScope == "server" then
			table.insert(sharedResources, { resourceId = sea.resourceId, base = sea.baseValue })
			samples[sea.resourceId] = {}
		end
	end
	local market = Instance.new("Folder")
	market.Name = "Market"
	market.Parent = ReplicatedStorage
	folder = market
	event = Market.newEventState(rngLike, os.clock(), config)
	tick()
	task.spawn(function()
		while true do
			task.wait(PRICE_TICK_SECONDS)
			tick()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			if Market.advanceEvent(event, rngLike, os.clock(), candidates(), config) then
				startedNow()
			end
			tell()
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		told[player] = nil
	end)
end

return MarketService
