-- Warehouse_Sell (SPEC_SYSTEMS §9) over the pure Warehouse module, and the
-- automatic first sale of the first minutes (SPEC_ENGAGEMENT §2, 0:30).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Warehouse = require(Shared.logic.Warehouse)
local config = require(Shared.data.config)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local MarketService = require(script.Parent.MarketService)
local VoyageService = require(script.Parent.VoyageService)

local SellService = {}

type Listener = (player: Player, result: { [string]: any }) -> ()

local soldListeners: { Listener } = {}

function SellService.onSold(listener: Listener)
	table.insert(soldListeners, listener)
end

local function sell(player: Player, resourceId: string, amount: number | string, automatic: boolean)
	if Warehouse.seaOf(resourceId, config) == nil then
		return false, "unknown_resource", true
	end
	-- The server's S for a shared market; a "player" market's S is in the
	-- profile and sellOnMarket reads and writes it inside the same update.
	local serverS = if Warehouse.marketScope(resourceId, config) == "server"
		then MarketService.supply(resourceId)
		else 0
	local ok, result, invalid = PlayerData.update(player, function(data)
		-- The market event's x to the base (M2); Warehouse leaves a seller
		-- before 10:00 of play at x1.
		return Warehouse.sellOnMarket(
			data,
			serverS,
			resourceId,
			amount,
			os.time(),
			config,
			MarketService.eventMult(resourceId)
		)
	end)
	if ok == nil then
		return false, "not_loaded"
	end
	if not ok then
		if not invalid and not automatic then
			PlayerData.pushEvent(player, { kind = "refused", reason = result })
		end
		return false, result, invalid
	end
	if result.newServerS ~= nil then
		MarketService.setSupply(resourceId, result.newServerS)
	end
	PlayerData.pushEvent(player, {
		kind = "coins",
		amount = result.coins,
		source = if automatic then "auto_sale" else "sale",
		resourceId = resourceId,
		units = result.units,
	})
	for _, listener in soldListeners do
		task.spawn(listener, player, result)
	end
	return true
end

function SellService.init()
	Remotes.handle("Warehouse_Sell", function(player, resourceId, amount)
		return sell(player, resourceId, amount, false)
	end)

	-- The very first unload sells itself once the crates reach the
	-- warehouse; every later sale is the player's. If the player left
	-- before that, the sale happens on the next join (Warehouse.firstSaleDue).
	local function sellFirstIfDue(player: Player)
		local data = PlayerData.get(player)
		local resourceId = if data ~= nil then Warehouse.firstSaleDue(data, config) else nil
		if resourceId ~= nil then
			sell(player, resourceId, "all", true)
		end
	end
	VoyageService.onClaimed(function(player)
		local data = PlayerData.get(player)
		if data == nil or data.stats.sales > 0 then
			return
		end
		task.delay(config.ftue.autoSellDelaySeconds, function()
			sellFirstIfDue(player)
		end)
	end)
	PlayerData.onLoaded(sellFirstIfDue)
end

return SellService
