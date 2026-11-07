-- The server's market (SPEC_SYSTEMS §7): recent supply S of each resource
-- whose sea has marketScope "server", decayed lazily (5% per minute)
-- whenever it is read. One market per server, shared by every player on
-- it. Fish (marketScope "player") is priced per player from the profile
-- (Warehouse.sellOnMarket), not here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Market = require(Shared.logic.Market)
local config = require(Shared.data.config)

local MarketService = {}

local supply: { [string]: { S: number, at: number } } = {}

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

function MarketService.setSupply(resourceId: string, S: number)
	supply[resourceId] = { S = S, at = os.clock() }
end

return MarketService
