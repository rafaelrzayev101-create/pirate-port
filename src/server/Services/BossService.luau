-- Boss_Fight over the pure Boss module. A boss opens when its conditions
-- are met (the Old Crab: 5:00 of play after the second dock); the fight
-- is decided at once and its chest goes through RewardService (keyed, so
-- it pays once). The client plays the battle from the returned script.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Boss = require(Shared.logic.Boss)
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local RewardService = require(script.Parent.RewardService)

local BossService = {}

type Listener = (player: Player, result: { [string]: any }) -> ()

local defeatedListeners: { Listener } = {}

function BossService.onDefeated(listener: Listener)
	table.insert(defeatedListeners, listener)
end

local function fight(player: Player, bossId: string)
	local ok, result, invalid = PlayerData.update(player, function(data)
		return Boss.fight(data, bossId, config, items)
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
	local _, parts = RewardService.grant(player, result.reward, "boss")
	PlayerData.pushEvent(player, {
		kind = "boss_fight",
		bossId = bossId,
		battle = result.battle,
		chest = `{bossId}_chest`,
		parts = if type(parts) == "table" then RewardService.summary(parts) else {},
	})
	for _, listener in defeatedListeners do
		task.spawn(listener, player, result)
	end
	return true
end

local function openBosses()
	for _, player in Players:GetPlayers() do
		local data = PlayerData.get(player)
		if data ~= nil then
			for bossId, def in config.bosses do
				if Boss.status(data, bossId) == "locked" and Boss.shouldOpen(data, def) then
					PlayerData.update(player, function(profile)
						profile.bosses[bossId] = "available"
					end)
					PlayerData.pushEvent(player, { kind = "boss_available", bossId = bossId })
				end
			end
		end
	end
end

function BossService.init()
	Remotes.handle("Boss_Fight", fight)
	task.spawn(function()
		while true do
			task.wait(1)
			openBosses()
		end
	end)
end

return BossService
