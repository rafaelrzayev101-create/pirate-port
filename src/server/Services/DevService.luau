-- Studio-only test tools. Outside Studio nothing here is created, so a
-- live client has no Remote to call. The start-up require check lives next
-- to it as its own scripts (src/server/RequireCheck.server.luau and
-- src/client/RequireCheck.client.luau): it has to run even when this
-- service's own requires, or Main's, are broken.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VoyageEvents = require(Shared.logic.VoyageEvents)
local Departures = require(Shared.logic.Departures)
local Items = require(Shared.logic.Items)
local items = require(Shared.data.items)
local config = require(Shared.data.config)
local PlayerData = require(script.Parent.PlayerData)
local VoyageService = require(script.Parent.VoyageService)
local MarketService = require(script.Parent.MarketService)
local StormService = require(script.Parent.StormService)
local BarrelService = require(script.Parent.BarrelService)

local DevService = {}

local function remote(folder: Folder, name: string, handler: (player: Player, ...any) -> ())
	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.OnServerEvent:Connect(handler)
	event.Parent = folder
end

function DevService.init()
	if not RunService:IsStudio() then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "DevRemotes"

	remote(folder, "Dev_ResetProfile", function(player)
		PlayerData.resetForStudio(player)
		print(`[Dev] profile of {player.Name} reset to a new player`)
	end)

	-- A full State_Sync on request, for Play checks through MCP that connect
	-- after the join's own (tools/play). Changes no data.
	remote(folder, "Dev_Resync", function(player)
		PlayerData.resyncForStudio(player)
	end)

	-- The next departure gets this outcome (chests and mutations are rare).
	remote(folder, "Dev_ForceEvent", function(player, outcome)
		if typeof(outcome) == "string" and table.find(VoyageEvents.OUTCOMES, outcome) ~= nil then
			VoyageService.forceNextEvent(player, outcome)
			print(`[Dev] next voyage of {player.Name}: {outcome}`)
		end
	end)

	-- One copy of an item into the hold, for Play checks that need a find
	-- the scripted pass doesn't have (an epic to sell, stage 3 part 4).
	remote(folder, "Dev_GrantItem", function(player, itemId, variant)
		if typeof(itemId) ~= "string" or items[itemId] == nil then
			return
		end
		local v = if variant == "gold" or variant == "rainbow" then variant else "normal"
		PlayerData.update(player, function(data)
			Items.add(data, itemId, v)
			return true
		end)
		print(`[Dev] {player.Name} got {itemId} ({v})`)
	end)

	-- The cost of a profile flush (stage 3 plan, commit M): `count` flushes
	-- of each case, a whole number 1..1000, else nothing; the result as one
	-- Output line for get_console_output.
	remote(folder, "Dev_MeasureFlush", function(player, count)
		if typeof(count) ~= "number" or count ~= count or count < 1 or count > 1000 or count % 1 ~= 0 then
			return
		end
		local result = PlayerData.measureFlushForStudio(player, count)
		if result == nil then
			return
		end
		local parts = {}
		for _, name in { "full", "delta", "catalog" } do
			local entry = result[name]
			table.insert(
				parts,
				string.format("%s median %.3f p90 %.3f max %.3f ms", name, entry.median, entry.p90, entry.max)
			)
		end
		print(
			string.format(
				"[Dev] flush x%d: %s; profile keys %d, catalog rows %d",
				count,
				table.concat(parts, "; "),
				result.keys,
				result.rows
			)
		)
	end)

	-- A sale into a shared market from "another player" without a profile
	-- (stage 4 plan, M1): the price and its arrow move for everyone; fish
	-- (an own market per player) has no shared S and is refused.
	remote(folder, "Dev_MarketSale", function(_player, resourceId, units)
		if typeof(resourceId) ~= "string" or not MarketService.isShared(resourceId) then
			return
		end
		if typeof(units) ~= "number" or units ~= units or units <= 0 or units > 1e7 or units % 1 ~= 0 then
			return
		end
		MarketService.setSupply(resourceId, MarketService.supply(resourceId) + units)
		print(`[Dev] market sale: {units} {resourceId}`)
	end)

	-- A server event now (stage 4 plan, S1): "storm" starts a storm; "barrel"
	-- (S3) puts a barrel before the caller's dock, whatever the clock says;
	-- "market" (M2) the market event on `resourceId` now.
	remote(folder, "Dev_ForceServerEvent", function(player, kind, resourceId)
		if kind == "storm" then
			StormService.forceStorm()
		elseif kind == "market" then
			local ok = typeof(resourceId) == "string" and MarketService.forceEvent(resourceId)
			print(`[Dev] market event on {tostring(resourceId)}: {if ok then "on" else "not a shared resource"}`)
		elseif kind == "barrel" then
			local id = BarrelService.forceFor(player)
			print(
				`[Dev] barrel {id or "none (3 already)"} for {player.Name}; eligible now: {#BarrelService.eligible()}`
			)
		end
	end)

	-- Units of a resource into the warehouse (stage 4 plan, M2): a Play
	-- check sells them with and without the market event. Whole 1..10^6.
	remote(folder, "Dev_GrantStock", function(player, resourceId, units)
		if typeof(resourceId) ~= "string" or config.seas[1] == nil then
			return
		end
		local known = false
		for _, sea in config.seas do
			known = known or sea.resourceId == resourceId
		end
		if not known or typeof(units) ~= "number" or units ~= units or units < 1 or units > 1e6 or units % 1 ~= 0 then
			return
		end
		PlayerData.update(player, function(data)
			local entry = data.warehouse[resourceId]
			if entry == nil then
				entry = { units = 0, goldUnits = 0, rainbowUnits = 0 }
				data.warehouse[resourceId] = entry
			end
			entry.units = (entry.units or 0) + units
			return true
		end)
		print(`[Dev] {player.Name} got {units} {resourceId} in the warehouse`)
	end)

	-- A click on barrel `id` as the server gets it, past the ClickDetector's
	-- distance (stage 4 plan, S3): the Play check of the server's refusals
	-- (too far, before 10:00) that a real click can't reach.
	remote(folder, "Dev_BarrelClick", function(player, id)
		if typeof(id) ~= "number" or id ~= id then
			return
		end
		local ok, reason = BarrelService.click(player, id)
		print(`[Dev] barrel click {id} by {player.Name}: {if ok then "taken" else "refused"} ({reason})`)
	end)

	-- The profile's last storm egg forgotten (stage 4 plan, S2): a Play
	-- check of the goal can run again within the storms' interval.
	remote(folder, "Dev_ResetStormEgg", function(player)
		PlayerData.update(player, function(data)
			data.storms.lastEggStormAt = 0
			return true
		end)
		print(`[Dev] storm egg of {player.Name} forgotten`)
	end)

	-- A share of the storm's goal from "another player" without a profile
	-- (stage 4 plan, S2): fills the bar, makes no participant.
	remote(folder, "Dev_StormGoalFill", function(_player, coins)
		if typeof(coins) ~= "number" or coins ~= coins or coins <= 0 or coins > 1e15 then
			return
		end
		StormService.devFill(coins)
		print(`[Dev] storm goal fill: {coins}`)
	end)

	-- The player's play time (stage 4 plan, S1): a Play check puts a
	-- profile before or past 10:00 of play and back, without resetting it.
	remote(folder, "Dev_SetPlaySeconds", function(player, seconds)
		if typeof(seconds) ~= "number" or seconds ~= seconds or seconds < 0 or seconds > 1e7 or seconds % 1 ~= 0 then
			return
		end
		PlayerData.update(player, function(data)
			data.stats.playSeconds = seconds
			return true
		end)
		print(`[Dev] play seconds of {player.Name}: {seconds}`)
	end)

	-- What a departure of this player would get now (stage 4 plan, S1),
	-- by the departure's own rules (Departures.chancesNow): a set outcome
	-- (a test event, the quiet first minutes) or the chances it rolls with
	-- the storm's multiplier and the aurora's; printed for the Play check.
	remote(folder, "Dev_PrintChances", function(player)
		local data = PlayerData.get(player)
		if data == nil then
			return
		end
		local eventMult = StormService.eventMult()
		local forced, chances = Departures.chancesNow(data, config, eventMult, VoyageService.forcedEvent(player))
		if forced ~= nil then
			print(`[Dev] chances of {player.Name}: storm x{eventMult} forced {forced}`)
			return
		end
		local parts = {}
		for _, outcome in VoyageEvents.OUTCOMES do
			table.insert(parts, string.format("%s=%.4f", outcome, (chances :: any)[outcome]))
		end
		print(`[Dev] chances of {player.Name}: storm x{eventMult} {table.concat(parts, " ")}`)
	end)

	-- Coins for Play checks that open many eggs (auto-sell, stage 3 part 4).
	remote(folder, "Dev_GrantCoins", function(player, amount)
		if typeof(amount) ~= "number" or amount ~= amount or amount <= 0 or amount > 1e12 or amount % 1 ~= 0 then
			return
		end
		PlayerData.update(player, function(data)
			data.coins += amount
			return true
		end)
		print(`[Dev] {player.Name} got {amount} coins`)
	end)

	folder.Parent = ReplicatedStorage
end

return DevService
