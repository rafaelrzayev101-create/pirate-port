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
--
-- The shared goal (S2, StormGoal): the players present with 10:00 of play
-- each second, their resource sales (StormService.onSold, which Main hands
-- to SellService.onSold: SellService needs VoyageService, which needs this
-- module), a silver egg of
-- their furthest sea to each participant at reaching (RewardService) --
-- unless their profile's last storm egg came from a storm that started
-- less than the storms' interval (less a minute) before this one: one on
-- another server, changing servers mid-storm. The HUD reads the folder
-- ReplicatedStorage.Storm: Active, SecondsLeft, GoalProgress (0..1).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Storms = require(Shared.logic.Storms)
local StormGoal = require(Shared.logic.StormGoal)
local config = require(Shared.data.config)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local RewardService = require(script.Parent.RewardService)

local StormService = {}

local rng = Random.new()
local state: Storms.State
-- The storm's number, and the storm each player was told about.
local stormIndex = 0
local told: { [Player]: number } = {}
-- Less than this left: no banner ("ещё 0:00" would tell nothing).
local MIN_SECONDS_LEFT = 3
-- The current storm's goal and os.time() of its scheduled start.
local goal: StormGoal.State? = nil
local goalStartedAt = 0
local folder: Folder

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

-- A silver egg of the player's furthest sea for this storm's goal, once
-- (StormGoal.granted) and not twice within the interval across servers
-- (StormGoal.claimEgg on the profile's `storms`, in one update). A player
-- or profile gone in the same second: owed again (StormGoal.ungrant), so
-- their return before the storm ends gets it.
local function grantEgg(userId: number)
	local player = Players:GetPlayerByUserId(userId)
	local allowed, seaId = nil, nil
	if player ~= nil then
		allowed, seaId = PlayerData.update(player, function(data)
			if not StormGoal.claimEgg(data.storms, goalStartedAt, config) then
				return false
			end
			return true, data.seaUnlocked
		end)
	end
	if allowed == nil then
		if goal ~= nil then
			StormGoal.ungrant(goal, userId)
		end
		return
	end
	if allowed and player ~= nil then
		RewardService.grant(player, { kind = "egg", tier = "silver" }, "storm_goal", seaId)
		print(`[StormService] storm egg for {player.Name}`)
	end
end

local function grantAll(userIds: { number })
	for _, userId in userIds do
		grantEgg(userId)
	end
end

local function publish()
	local active = StormService.active()
	folder:SetAttribute("Active", active)
	folder:SetAttribute("SecondsLeft", math.floor(StormService.secondsLeft()))
	folder:SetAttribute("GoalProgress", if active and goal ~= nil then StormGoal.progress(goal) else 0)
end

-- The present players (StormGoal.incomes: those with 10:00 of play): the
-- goal recounted -- reached if it comes down to what's filled -- and an
-- egg for a participant back after it was reached. At the storm's end
-- the goal is closed: nothing more is owed.
local function updatePresent()
	if goal == nil then
		return
	end
	if not StormService.active() then
		StormGoal.close(goal)
		return
	end
	local entries = {}
	for _, player in Players:GetPlayers() do
		local data = PlayerData.get(player)
		if data ~= nil then
			entries[player.UserId] = { playSeconds = data.stats.playSeconds, seaUnlocked = data.seaUnlocked }
		end
	end
	grantAll(StormGoal.setPresent(goal, StormGoal.incomes(entries, config), config))
end

-- A resource sale (SellService.onSold; Main connects them). The present
-- are counted first: a player who reached 10:00 or came this second.
function StormService.onSold(player: Player, result)
	if goal == nil or not StormService.active() or type(result) ~= "table" then
		return
	end
	updatePresent()
	grantAll(StormGoal.addSale(goal, player.UserId, result.coins))
	publish()
end

-- Studio-only (DevService): a share of the goal from "another player".
function StormService.devFill(coins: number)
	if goal ~= nil and StormService.active() then
		updatePresent()
		grantAll(StormGoal.addFill(goal, coins))
		publish()
	end
end

-- Studio-only (DevMultiClient, stage 4 plan, P5): the goal now -- its coins,
-- how much is filled, reached -- and the storm's scheduled start, or nil.
function StormService.devGoal(): { goal: number, filled: number, reached: boolean, startedAt: number }?
	if goal == nil or not StormService.active() then
		return nil
	end
	updatePresent()
	return { goal = goal.goal, filled = goal.filled, reached = goal.reached, startedAt = goalStartedAt }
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
	if goal ~= nil then
		StormGoal.close(goal)
	end
	goal = StormGoal.new()
	-- The scheduled start on os.time(): a stalled loop doesn't move it, so
	-- two storms of one server are never closer than the interval.
	goalStartedAt = math.floor(os.time() - (now() - (state.startedAt :: number)))
	print(`[StormService] storm {stormIndex} for {config.storms.durationMinutes} min`)
	updatePresent()
	tell()
	publish()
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
	local storm = Instance.new("Folder")
	storm.Name = "Storm"
	storm.Parent = ReplicatedStorage
	folder = storm
	publish()
	Players.PlayerRemoving:Connect(function(player)
		told[player] = nil
		if goal ~= nil then
			StormGoal.leave(goal, player.UserId)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			if Storms.advance(state, rng, now(), config) then
				start()
			else
				updatePresent()
				tell()
				publish()
			end
		end
	end)
end

return StormService
