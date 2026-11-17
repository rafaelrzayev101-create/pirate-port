-- The server's storms (SPEC_SYSTEMS §8; stage 4 plan, S1, reading 3): the
-- next storm starts uniform(everyMin, everyMax) minutes after the start
-- of the previous one (GAME_DESIGN §7: "once every 15-20 minutes"; the
-- first after the server's start), lasts durationMinutes, and multiplies
-- the chances of every voyage event but "nothing" by eventMult
-- (VoyageEvents.chances). A player's departures before 10:00 of play roll
-- nothing at all (FtueEvents), so a storm doesn't reach them. Times are
-- seconds of one clock the caller picks. No Roblox API.

local Storms = {}

export type RNGLike = { NextNumber: (self: any) -> number }
export type State = { startedAt: number?, endsAt: number?, nextAt: number }

-- When the storm after one that started (or a server that started) at
-- `previousStart` begins.
function Storms.nextAt(rng: RNGLike, previousStart: number, cfg): number
	local storms = cfg.storms
	local minutes = storms.everyMinMinutes + rng:NextNumber() * (storms.everyMaxMinutes - storms.everyMinMinutes)
	return previousStart + minutes * 60
end

-- A new server: no storm yet, the first one due.
function Storms.newState(rng: RNGLike, serverStart: number, cfg): State
	return { startedAt = nil, endsAt = nil, nextAt = Storms.nextAt(rng, serverStart, cfg) }
end

-- Moves `state` to `now`: starts the storm that is due (and schedules the
-- next from its start). Returns true if a storm started. A storm whose
-- start is long past (a stalled loop) still starts at its own time.
function Storms.advance(state: State, rng: RNGLike, now: number, cfg): boolean
	if now < state.nextAt then
		return false
	end
	local startedAt = state.nextAt
	state.startedAt = startedAt
	state.endsAt = startedAt + cfg.storms.durationMinutes * 60
	state.nextAt = Storms.nextAt(rng, startedAt, cfg)
	return true
end

function Storms.active(state: State, now: number): boolean
	return state.startedAt ~= nil and state.endsAt ~= nil and now >= state.startedAt and now < state.endsAt
end

-- Seconds left of the storm going on now; 0 when there is none.
function Storms.secondsLeft(state: State, now: number): number
	if not Storms.active(state, now) then
		return 0
	end
	return (state.endsAt :: number) - now
end

-- The departures' event multiplier now: cfg.storms.eventMult in a storm.
function Storms.eventMult(state: State, now: number, cfg): number
	return if Storms.active(state, now) then cfg.storms.eventMult else 1
end

return Storms
