-- Voyage_Send / Voyage_Claim (SPEC_SYSTEMS §6, §9) over the pure Ships
-- module. The server rolls the departure event and fixes the cargo;
-- the client only says which ship.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ships = require(Shared.logic.Ships)
local Rewards = require(Shared.logic.Rewards)
local FtueEvents = require(Shared.logic.FtueEvents)
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local RewardService = require(script.Parent.RewardService)
local PlotService = require(script.Parent.Parent.World.PlotService)

local VoyageService = {}

type Listener = (player: Player, result: { [string]: any }) -> ()

local rng = Random.new()
local forcedEvents: { [Player]: string } = {}
local sentListeners: { Listener } = {}
local claimedListeners: { Listener } = {}

-- Studio test tool: the next departure of this player gets `event`.
function VoyageService.forceNextEvent(player: Player, event: string)
	forcedEvents[player] = event
end

function VoyageService.onSent(listener: Listener)
	table.insert(sentListeners, listener)
end

-- Fired after every successful unload (result from Ships.claim).
function VoyageService.onClaimed(listener: Listener)
	table.insert(claimedListeners, listener)
end

local function refused(player: Player, reason: string)
	PlayerData.pushEvent(player, { kind = "refused", reason = reason })
end

local function send(player: Player, shipId: string): (boolean, string?, boolean?)
	local ok, result, invalid = PlayerData.update(player, function(data)
		-- A Studio test event wins; otherwise the quiet first minutes.
		local forced = forcedEvents[player] or FtueEvents.forcedDeparture(data, config)
		return Ships.send(data, shipId, os.time(), rng, config, items, forced)
	end)
	if ok == nil then
		return false, "not_loaded"
	end
	if not ok then
		if not invalid then
			refused(player, result)
		end
		return false, result, invalid
	end
	forcedEvents[player] = nil
	PlotService.syncPlot(player)
	PlayerData.pushEvent(player, { kind = "voyage_sent", shipId = shipId, seaId = result.seaId })
	for _, listener in sentListeners do
		task.spawn(listener, player, result)
	end
	return true
end

local function claim(player: Player, shipId: string): (boolean, string?, boolean?)
	local ok, result, invalid = PlayerData.update(player, function(data)
		return Ships.claim(data, shipId, os.time(), config)
	end)
	if ok == nil then
		return false, "not_loaded"
	end
	if not ok then
		if not invalid then
			refused(player, result)
		end
		return false, result, invalid
	end
	PlotService.syncPlot(player)
	PlayerData.pushEvent(player, {
		kind = "cargo",
		shipId = shipId,
		resourceId = result.resourceId,
		units = result.moved,
		mutation = result.mutation,
	})
	-- A chest opens with the first unload; the client shows it after the
	-- crates (SPEC_ENGAGEMENT §6.4, peak-end).
	local V = (result.moved + result.remaining) * config.seas[result.seaId].baseValue
	if result.firstUnload then
		local data = PlayerData.get(player)
		local chestId, scripted = nil, nil
		if data ~= nil then
			chestId, scripted = FtueEvents.scriptedChest(data, V, config)
		end
		if chestId ~= nil and scripted ~= nil then
			local grantedOk, parts = RewardService.grant(player, scripted, "chest", result.seaId)
			if grantedOk then
				PlayerData.pushEvent(player, { kind = "chest", chest = chestId, parts = RewardService.summary(parts) })
			end
		end
	end
	if result.firstUnload and config.voyage.chestContents[result.event] ~= nil then
		local reward = Rewards.fromChest(result.event, V, rng, config)
		local grantedOk, parts = RewardService.grant(player, reward, "chest", result.seaId)
		if grantedOk then
			PlayerData.pushEvent(player, { kind = "chest", chest = result.event, parts = RewardService.summary(parts) })
		end
	end
	for _, listener in claimedListeners do
		task.spawn(listener, player, result)
	end
	return true
end

function VoyageService.init()
	Remotes.handle("Voyage_Send", send)
	Remotes.handle("Voyage_Claim", claim)
	PlayerData.onUnloading(function(player)
		forcedEvents[player] = nil
	end)
end

return VoyageService
