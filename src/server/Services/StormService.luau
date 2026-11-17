-- The server's storms (SPEC_SYSTEMS §8; stage 4 plan, S1): Storms on the
-- server's interval clock, from its start. While a storm is on, every
-- departure rolls its voyage event with the chances x eventMult
-- (StormService.eventMult -> Departures -> Ships.send); before 10:00 of a
-- player's play their departures roll nothing (FtueEvents), so the storm
-- doesn't reach them (owner, 2026-11-17; plan, reading 2).
--
-- The banner: Announce("storm", "", { secondsLeft }) to each player with
-- 10:00 of play, once a storm -- at its start, or later when they join or
-- reach 10:00 in it, with the time left then. The end of a storm comes
-- as seconds left, not as a time: the client's clock isn't trusted (§0).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Storms = require(Shared.logic.Storms)
local config = require(Shared.data.config)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)

local StormService = {}

local rng = Random.new()
local state: Storms.State
-- The storm's number, and the storm each player was told about.
local stormIndex = 0
local told: { [Player]: number } = {}
-- Less than this left: no banner ("ещё 0:00" would tell nothing).
local MIN_SECONDS_LEFT = 3

local function now(): number
	return os.clock()
end

-- The departures' event multiplier now (1 outside a storm).
function StormService.eventMult(): number
	return Storms.eventMult(state, now(), config)
end

function StormService.active(): boolean
	return Storms.active(state, now())
end

function StormService.secondsLeft(): number
	return Storms.secondsLeft(state, now())
end

local function quietOver(player: Player): boolean
	local data = PlayerData.get(player)
	return data ~= nil and data.stats.playSeconds >= config.ftue.quietEvents.untilSeconds
end

-- Tells every player with 10:00 of play about the storm going on, once.
local function tell()
	if not StormService.active() then
		return
	end
	local secondsLeft = math.floor(StormService.secondsLeft())
	if secondsLeft < MIN_SECONDS_LEFT then
		return
	end
	for _, player in Players:GetPlayers() do
		if told[player] ~= stormIndex and quietOver(player) then
			told[player] = stormIndex
			Remotes.fire(player, "Announce", "storm", "", { secondsLeft = secondsLeft })
		end
	end
end

local function start()
	stormIndex += 1
	print(`[StormService] storm {stormIndex} for {config.storms.durationMinutes} min`)
	tell()
end

-- Studio-only (DevService): a storm starts now; the next is scheduled
-- from it.
function StormService.forceStorm()
	state.nextAt = now()
	if Storms.advance(state, rng, now(), config) then
		start()
	end
end

function StormService.init()
	state = Storms.newState(rng, now(), config)
	Players.PlayerRemoving:Connect(function(player)
		told[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			if Storms.advance(state, rng, now(), config) then
				start()
			else
				tell()
			end
		end
	end)
end

return StormService
