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

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Market = require(Shared.logic.Market)
local config = require(Shared.data.config)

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

-- The price of a shared resource now.
function MarketService.price(resourceId: string, base: number): number
	return Market.price(MarketService.supply(resourceId), base, config.market.K)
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
	tick()
	task.spawn(function()
		while true do
			task.wait(PRICE_TICK_SECONDS)
			tick()
		end
	end)
end

return MarketService
