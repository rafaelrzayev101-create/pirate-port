-- The tavern (stage 3 plan, reading 10; commit 5.4): Tavern_Buy(window,
-- slot) over the pure Tavern module; each loaded player's offers rolled
-- when they join and, in a tick, when the window turns (the profile's
-- `tavern` reaches the client by State_Sync); the tavern building on the
-- owner's plot from gate 4 (PlotService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tavern = require(Shared.logic.Tavern)
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)

local TavernService = {}

local rng = Random.new()
local TICK_SECONDS = 2

-- Rolls the window's offers if it turned (a read first: no update when
-- nothing changes).
local function refresh(player: Player)
	local data = PlayerData.get(player)
	if data == nil or not Tavern.isOpen(data, config) then
		return
	end
	if not Tavern.isNewWindow(data, os.time(), config) then
		return
	end
	PlayerData.update(player, function(profile)
		Tavern.refresh(profile, os.time(), rng, config)
		return true
	end)
end

local function buy(player: Player, window: number, slot: number)
	local ok, result, invalid = PlayerData.update(player, function(data)
		return Tavern.buy(data, window, slot, os.time(), config, items)
	end)
	if ok == nil then
		return false, "not_loaded"
	end
	if not ok then
		if not invalid then
			PlayerData.pushEvent(player, { kind = "refused", reason = result })
		end
		return false, result, invalid
	end
	PlayerData.pushEvent(player, {
		kind = "tavern_bought",
		itemId = result.itemId,
		price = result.price,
		isNew = result.isNew,
	})
	return true
end

function TavernService.init()
	Remotes.handle("Tavern_Buy", buy)
	PlayerData.onLoaded(refresh)
	PlayerData.onReset(refresh)
	task.spawn(function()
		while true do
			task.wait(TICK_SECONDS)
			for _, player in Players:GetPlayers() do
				refresh(player)
			end
		end
	end)
end

return TavernService
