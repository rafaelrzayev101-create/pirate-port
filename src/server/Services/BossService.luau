-- Boss_Fight over the pure Boss module. A boss opens when its conditions
-- are met (the Old Crab: 5:00 of play after the second dock; a sea's boss:
-- T(n) of play after its gate); the fight is decided at once and its chest
-- is granted in the same profile update (keyed: the first win pays once,
-- a repeat once a UTC day). The client plays the battle from the
-- returned script.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Boss = require(Shared.logic.Boss)
local Rewards = require(Shared.logic.Rewards)
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local eggs = require(Shared.data.eggs)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local RewardService = require(script.Parent.RewardService)

local BossService = {}

type Listener = (player: Player, result: { [string]: any }) -> ()

local defeatedListeners: { Listener } = {}

function BossService.onDefeated(listener: Listener)
	table.insert(defeatedListeners, listener)
end

local rng = Random.new()

-- The fight, its "defeated" or win day and its chest in one profile
-- update with no yield in between, so a fight pays once (a repeat once a
-- UTC day) whatever the timing of requests and rejoins.
local function fight(player: Player, bossId: string)
	local now = os.time()
	local ok, result, invalid = PlayerData.update(player, function(data)
		local won, outcome, bad = Boss.fight(data, bossId, config, items, now)
		if not won then
			return won, outcome, bad
		end
		local def = config.bosses[bossId]
		local _, parts = Rewards.grant(data, outcome.reward, {
			rng = rng,
			cfg = config,
			eggs = eggs,
			items = items,
			now = now,
			seaId = def.seaId or data.seaUnlocked,
		})
		outcome.parts = parts
		return true, outcome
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
		kind = "boss_fight",
		bossId = bossId,
		battle = result.battle,
		repeatWin = result.repeatWin,
		chest = if result.repeatWin then "boss_repeat_chest" else `{bossId}_chest`,
		parts = if type(result.parts) == "table" then RewardService.summary(result.parts) else {},
	})
	-- boss_defeated for the daily quests (stage 3 part 6): repeatWin says
	-- whether it was a repeat.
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
				if Boss.status(data, bossId) == "locked" and Boss.shouldOpen(data, def, config) then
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
