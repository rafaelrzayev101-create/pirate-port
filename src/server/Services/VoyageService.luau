-- Voyage_Send / Voyage_Claim (SPEC_SYSTEMS §6, §9) over the pure Ships
-- module. The server rolls the departure event and fixes the cargo;
-- the client only says which ship.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ships = require(Shared.logic.Ships)
local VoyageRewards = require(Shared.logic.VoyageRewards)
local Departures = require(Shared.logic.Departures)
local VoyageEvents = require(Shared.logic.VoyageEvents)
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local RewardService = require(script.Parent.RewardService)
local StormService = require(script.Parent.StormService)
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

-- What every departure tells: the plot's boats (unless the caller has just
-- synced them), the event for the client, the hint of the rolled event
-- (never the event itself), the listeners.
local function announceSent(player: Player, shipId: string, result, plotSynced: boolean?)
	forcedEvents[player] = nil
	if not plotSynced then
		PlotService.syncPlot(player)
	end
	PlayerData.pushEvent(player, { kind = "voyage_sent", shipId = shipId, seaId = result.seaId })
	local data = PlayerData.get(player)
	local voyage = data and data.ships[shipId].voyage
	local hint = VoyageEvents.hintFor(voyage and voyage.event)
	if hint ~= nil then
		PlayerData.pushEvent(player, { kind = "voyage_hint", shipId = shipId, hint = hint })
	end
	for _, listener in sentListeners do
		task.spawn(listener, player, result)
	end
end

-- The Studio test event set for the player's next departure, or nil.
function VoyageService.forcedEvent(player: Player): string?
	return forcedEvents[player]
end

local function send(player: Player, shipId: string): (boolean, string?, boolean?)
	local ok, result, invalid = PlayerData.update(player, function(data)
		-- A Studio test event wins; otherwise the quiet first minutes.
		local eventMult = StormService.eventMult()
		return Departures.sendWithRules(data, shipId, os.time(), rng, config, items, forcedEvents[player], eventMult)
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
	announceSent(player, shipId, result)
	return true
end

local function claim(player: Player, shipId: string): (boolean, string?, boolean?)
	local ok, result, invalid = PlayerData.update(player, function(data)
		local now = os.time()
		local claimed, detail, bad = Ships.claim(data, shipId, now, config)
		if claimed then
			-- A ship with an engine leaves again once unloaded (owner's
			-- answer 16; Departures.afterClaim), in this same update.
			local eventMult = StormService.eventMult()
			local sent, departed =
				Departures.afterClaim(data, shipId, now, rng, config, items, forcedEvents[player], eventMult)
			if sent then
				detail.autoSent = departed
			end
		end
		return claimed, detail, bad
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
	-- Chests open with the first unload; the client shows them after the
	-- crates (SPEC_ENGAGEMENT §6.4, peak-end).
	local data = PlayerData.get(player)
	if data ~= nil then
		for _, chest in VoyageRewards.afterClaim(data, result, rng, config) do
			local grantedOk, parts = RewardService.grant(player, chest.reward, "chest", chest.seaId or result.seaId)
			if grantedOk then
				PlayerData.pushEvent(
					player,
					{ kind = "chest", chest = chest.chestId, parts = RewardService.summary(parts) }
				)
			end
		end
	end
	for _, listener in claimedListeners do
		task.spawn(listener, player, result)
	end
	-- After the crates and the chest: the engine's departure.
	if result.autoSent ~= nil then
		announceSent(player, shipId, result.autoSent, true)
	end
	return true
end

function VoyageService.init()
	Remotes.handle("Voyage_Send", send)
	Remotes.handle("Voyage_Claim", claim)
	PlayerData.onUnloading(function(player)
		forcedEvents[player] = nil
	end)
	-- As the player leaves, before the profile is saved: boats standing at
	-- their docks go out once, and the leave time is kept (Departures).
	PlayerData.beforeRelease(function(_player, data)
		Departures.beforeRelease(data, os.time(), rng, config, items, StormService.eventMult())
	end)
end

return VoyageService
