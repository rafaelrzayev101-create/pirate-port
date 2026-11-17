-- The storm's shared goal (SPEC_SYSTEMS §8; stage 4 plan, S2, reading 4):
-- every player's resource sales during a storm fill one bar; the goal is
-- goalMinutes x the sum of the reference income of every player present
-- with 10:00 of play (Economy.incomePerMinute of their furthest sea),
-- recounted as they come and go -- what's filled never burns, and a goal
-- recounted down to what's filled is reached right then. When it is
-- reached, every participant (a UserId that sold at least one unit in
-- this storm before that) present then gets a silver egg; one who left
-- before and comes back before the storm ends gets it on coming back. A
-- first sale after the goal is reached makes no participant: one unit
-- sold into a full bar would be an egg for nothing. Reaching is a single
-- change "not reached -> reached"; `granted` keeps who got theirs, so a
-- UserId never gets two in one storm. After `close` (the storm's end)
-- nothing more is owed. Across servers the profile's `storms` keeps the
-- start of the storm of the last egg (claimEgg). No Roblox API.

local Economy = require("./Economy")

local StormGoal = {}

export type State = {
	goal: number,
	filled: number,
	reached: boolean,
	closed: boolean,
	participants: { [number]: boolean },
	present: { [number]: boolean },
	granted: { [number]: boolean },
}

function StormGoal.new(): State
	return {
		goal = 0,
		filled = 0,
		reached = false,
		closed = false,
		participants = {},
		present = {},
		granted = {},
	}
end

-- The present players' incomes: `entries` maps UserIds to
-- { playSeconds, seaUnlocked }; a player before 10:00 of play is left
-- out -- in neither the goal nor the present.
function StormGoal.incomes(
	entries: { [number]: { playSeconds: number, seaUnlocked: number } },
	cfg
): { [number]: number }
	local incomes = {}
	for userId, entry in entries do
		if entry.playSeconds >= cfg.ftue.quietEvents.untilSeconds then
			incomes[userId] = Economy.incomePerMinute(entry.seaUnlocked, cfg)
		end
	end
	return incomes
end

-- UserIds owed an egg now: participants present, not granted yet; each
-- is marked granted.
local function owed(state: State): { number }
	local list = {}
	for userId in state.participants do
		if state.present[userId] and not state.granted[userId] then
			state.granted[userId] = true
			table.insert(list, userId)
		end
	end
	table.sort(list)
	return list
end

-- Reached when the filled meets a goal above zero: the eggs owed then.
local function checkReached(state: State): { number }
	if not state.reached and state.goal > 0 and state.filled >= state.goal then
		state.reached = true
		return owed(state)
	end
	return {}
end

-- The players present, `incomes` from StormGoal.incomes. The goal is
-- recounted while not reached (once reached it stays: the bar shows
-- 100%); recounted down to what's filled, it is reached now. Returns the
-- UserIds owed an egg: everyone owed at reaching, or a participant back
-- after it.
function StormGoal.setPresent(state: State, incomes: { [number]: number }, cfg): { number }
	if state.closed then
		return {}
	end
	local total = 0
	table.clear(state.present)
	for userId, income in incomes do
		state.present[userId] = true
		total += income
	end
	if not state.reached then
		state.goal = cfg.storms.goalMinutes * total
		return checkReached(state)
	end
	-- Reached before: participants present and not granted yet came back.
	return owed(state)
end

-- A player left the server: no longer present (their egg, if owed later,
-- waits for their return).
function StormGoal.leave(state: State, userId: number)
	state.present[userId] = nil
end

-- A resource sale of `coins` by `userId` (present, with 10:00 of play)
-- during the storm. Returns the UserIds to give an egg now: everyone owed
-- one when this sale reaches the goal; nothing otherwise. After the goal
-- is reached a sale changes nothing.
function StormGoal.addSale(state: State, userId: number, coins: number): { number }
	if state.closed or state.reached or not (coins > 0 and coins < math.huge) or not state.present[userId] then
		return {}
	end
	state.participants[userId] = true
	state.filled += coins
	return checkReached(state)
end

-- A share of the bar from no player (Studio's Play check: "another
-- player" without a profile): counts toward the goal, makes no
-- participant. Returns the UserIds owed an egg if it reaches the goal.
function StormGoal.addFill(state: State, coins: number): { number }
	if state.closed or state.reached or not (coins > 0 and coins < math.huge) then
		return {}
	end
	state.filled += coins
	return checkReached(state)
end

-- An egg owed to `userId` could not be given (they left in the same
-- second, their profile was gone): owed again, so their return gets it.
function StormGoal.ungrant(state: State, userId: number)
	state.granted[userId] = nil
end

-- The storm ended: nothing more is owed.
function StormGoal.close(state: State)
	state.closed = true
end

-- The bar: filled / goal, at most 1 (reached); 0 with no goal.
function StormGoal.progress(state: State): number
	if state.reached then
		return 1
	end
	if state.goal <= 0 then
		return 0
	end
	return math.min(1, state.filled / state.goal)
end

-- Across servers (changing servers mid-storm): the profile's `storms`
-- gives an egg for a storm that started at `startedAt` (os.time()) only
-- if it started at least the storms' shortest interval, less the clocks'
-- slack, after the storm of the last egg; then keeps it. On one server
-- the starts are never that close, so an honest player gets every egg.
function StormGoal.claimEgg(storms: { lastEggStormAt: number }, startedAt: number, cfg): boolean
	local gap = cfg.storms.everyMinMinutes * 60 - cfg.storms.eggGapSlackSeconds
	if startedAt - storms.lastEggStormAt < gap then
		return false
	end
	storms.lastEggStormAt = startedAt
	return true
end

return StormGoal
