-- Progress between seas: Gate_Unlock (SPEC_SYSTEMS §9) over Gates, and
-- the second dock, which is built on the plot from the gate into sea 2
-- and finishes by itself at 4:00 of play with a second boat.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NumberFormat = require(Shared.logic.NumberFormat)
local Gates = require(Shared.logic.Gates)
local SeaEvents = require(Shared.logic.SeaEvents)
local config = require(Shared.data.config)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local RewardService = require(script.Parent.RewardService)
local PlotService = require(script.Parent.Parent.World.PlotService)

local ProgressService = {}

type Listener = (player: Player, result: { [string]: any }) -> ()

local gateListeners: { Listener } = {}
local dockListeners: { Listener } = {}

function ProgressService.onGateUnlocked(listener: Listener)
	table.insert(gateListeners, listener)
end

function ProgressService.onDockBuilt(listener: Listener)
	table.insert(dockListeners, listener)
end

local function unlock(player: Player, seaId: number)
	local ok, result, invalid = PlayerData.update(player, function(data)
		return Gates.unlock(data, seaId, config)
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
	PlotService.syncPlot(player)
	PlayerData.pushEvent(player, { kind = "gate_unlocked", seaId = result.seaId })
	-- A waiting first-entry event comes now once the first ten minutes are
	-- over (before that, with the first claims after them): its card
	-- follows the gate's fanfare through the chest queue.
	local data = PlayerData.get(player)
	local due = data and SeaEvents.due(data, config)
	if due ~= nil then
		local grantedOk, parts = RewardService.grant(player, SeaEvents.reward(due, config), "chest", due)
		if grantedOk then
			PlayerData.pushEvent(player, {
				kind = "chest",
				chest = SeaEvents.eventOf(due, config),
				parts = RewardService.summary(parts),
			})
		end
	end
	-- Studio only: play time at each gate (SPEC_ENGAGEMENT §2 timeline).
	if RunService:IsStudio() then
		data = PlayerData.get(player)
		local played = if data ~= nil then NumberFormat.clock(data.stats.playSeconds) else "?"
		print(`[Gates] sea {result.seaId} · play {played}`)
	end
	for _, listener in gateListeners do
		task.spawn(listener, player, result)
	end
	return true
end

local function tickDocks()
	for _, player in Players:GetPlayers() do
		local data = PlayerData.get(player)
		if data ~= nil and Gates.dock2Status(data, config) == "ready" then
			local ok, result = PlayerData.update(player, function(profile)
				return Gates.completeDock2(profile, config)
			end)
			if ok then
				PlotService.syncPlot(player)
				PlayerData.pushEvent(player, { kind = "dock_built", shipId = result.shipId })
				for _, listener in dockListeners do
					task.spawn(listener, player, result)
				end
			end
		end
	end
end

function ProgressService.init()
	Remotes.handle("Gate_Unlock", unlock)
	task.spawn(function()
		while true do
			task.wait(1)
			tickDocks()
		end
	end)
end

return ProgressService
