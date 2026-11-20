-- Barrels and wreckage in the harbour (SPEC_SYSTEMS §8; GAME_DESIGN §12;
-- stage 4 plan, S3, reading 7): when the next one comes, what it gives,
-- and whether a click takes it. Pure: time, the generator and positions
-- ({ x, y, z }) come in as arguments; BarrelService is the thin layer.
--
-- A click is refused (no strike) when the barrel is gone, expired or
-- taken, when the player is before 10:00 of play, when the character is
-- farther than maxDistance from the barrel's spot, and when its path since
-- the barrel came (or since its own spawn, if later) runs faster than
-- walking anywhere along it: the character's position comes from its
-- client, so the distance alone proves nothing. The path is the server's
-- own record of the character (a ring of historySeconds, Barrels.record)
-- plus the last step to where the character is at the click -- a jump to
-- the barrel, a click and a jump back within one server frame would leave
-- only "home" points in the ring. Over every stretch of it, from any
-- record to any later one (the click's point the last), the path across
-- the ground (x and z: jumps and falls go up and down) is at most walkSpeed
-- x speedSlack x the stretch's time + pathSlackStuds (Barrels.plausible).
-- One stretch is a teleport and the wait after it, another a dash over a
-- few frames; a network stall that hands the server a bunch of positions
-- at once is a short stretch the slack covers.

local Economy = require("./Economy")

local Barrels = {}

export type Point = { x: number, y: number, z: number }

export type Barrel = {
	id: number,
	at: number,
	point: Point,
	look: string,
	-- The player at whose dock it came (UserId).
	owner: number,
	taken: boolean,
}

export type State = {
	barrels: { [number]: Barrel },
	nextId: number,
}

-- The server's record of one character: positions by time, oldest first;
-- `since` -- when our code last put the character somewhere (its spawn on
-- its plot), the earliest a path may start.
export type Ring = {
	times: { number },
	points: { Point },
	since: number,
}

-- What BarrelService knows about the clicking player at the click.
export type Check = {
	quietOver: boolean,
	point: Point,
	ring: Ring,
	walkSpeed: number,
}

type RNGLike = { NextNumber: (self: any) -> number }

-- One of two looks, half and half; the reward is the same.
Barrels.LOOKS = { "barrel", "wreck" }

local function uniform(rng: RNGLike, low: number, high: number): number
	return low + (high - low) * rng:NextNumber()
end

local function distance(a: Point, b: Point): number
	local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end
Barrels.distance = distance

function Barrels.newState(): State
	return { barrels = {}, nextId = 0 }
end

-- Seconds until the next barrel.
function Barrels.nextDelay(rng: RNGLike, cfg): number
	return uniform(rng, cfg.barrels.everyMinSeconds, cfg.barrels.everyMaxSeconds)
end

local function isAlive(barrel: Barrel, now: number, cfg): boolean
	return not barrel.taken and now < barrel.at + cfg.barrels.lifeSeconds
end

-- Barrels still there (not taken, not expired), by id.
function Barrels.alive(state: State, now: number, cfg): { Barrel }
	local list = {}
	for _, barrel in state.barrels do
		if isAlive(barrel, now, cfg) then
			table.insert(list, barrel)
		end
	end
	table.sort(list, function(a, b)
		return a.id < b.id
	end)
	return list
end

-- A new barrel at `point` before `owner`'s dock, or nil while maxAlive
-- are there. Its look is rolled here.
function Barrels.spawn(state: State, now: number, point: Point, owner: number, rng: RNGLike, cfg): Barrel?
	if #Barrels.alive(state, now, cfg) >= cfg.barrels.maxAlive then
		return nil
	end
	state.nextId += 1
	local look = if rng:NextNumber() < 0.5 then Barrels.LOOKS[1] else Barrels.LOOKS[2]
	local barrel = { id = state.nextId, at = now, point = point, look = look, owner = owner, taken = false }
	state.barrels[barrel.id] = barrel
	return barrel
end

-- Forgets barrels that are taken or expired; returns their ids (to take
-- them out of the world).
function Barrels.expire(state: State, now: number, cfg): { number }
	local gone = {}
	for id, barrel in state.barrels do
		if not isAlive(barrel, now, cfg) then
			table.insert(gone, id)
		end
	end
	table.sort(gone)
	for _, id in gone do
		state.barrels[id] = nil
	end
	return gone
end

-- What a barrel gives the player who takes it, rolled at the click: in
-- eggChance a basic egg of `seaId` (their furthest sea), else coins
-- uniform(coinsMinM, coinsMaxM) x M(seaId). A reward for Rewards.grant.
function Barrels.roll(rng: RNGLike, seaId: number, cfg): { [string]: any }
	local barrels = cfg.barrels
	if rng:NextNumber() < barrels.eggChance then
		return { kind = "egg", tier = "basic" }
	end
	return {
		kind = "coins",
		amount = uniform(rng, barrels.coinsMinM, barrels.coinsMaxM) * Economy.incomePerMinute(seaId, cfg),
	}
end

-- The character's record.

local COMPACT_AT = 60

function Barrels.newRing(t: number, point: Point): Ring
	return { times = { t }, points = { point }, since = t }
end

-- A position the server saw at `t`; records older than historySeconds go.
function Barrels.record(ring: Ring, t: number, point: Point, cfg)
	table.insert(ring.times, t)
	table.insert(ring.points, point)
	local keepFrom = t - cfg.barrels.historySeconds
	local drop = 0
	-- Keep the last record before keepFrom: a path from keepFrom starts there.
	while drop + 2 <= #ring.times and ring.times[drop + 2] <= keepFrom do
		drop += 1
	end
	-- Shifted in bunches (a second at 60 a second), not every Heartbeat;
	-- a path finds its start by time, so a few stale records are harmless.
	if drop >= COMPACT_AT then
		ring.times = table.move(ring.times, drop + 1, #ring.times, 1, {})
		ring.points = table.move(ring.points, drop + 1, #ring.points, 1, {})
	end
end

-- Our code put the character at `point` (its spawn on its plot): the
-- record starts again there, and no path reaches back past it.
function Barrels.reset(ring: Ring, t: number, point: Point)
	ring.times = { t }
	ring.points = { point }
	ring.since = t
end

-- The index of the last record at or before `from` (else the first):
-- where a path from `from` starts.
local function startIndex(ring: Ring, from: number): number
	for index = #ring.times, 1, -1 do
		if ring.times[index] <= from then
			return index
		end
	end
	return 1
end

local function ground(a: Point, b: Point): number
	local dx, dz = a.x - b.x, a.z - b.z
	return math.sqrt(dx * dx + dz * dz)
end

-- The path's length across the ground (x, z) from `from` to the click at
-- `point`: from the last record at or before `from`, through every later
-- one, to `point`.
function Barrels.pathLength(ring: Ring, from: number, point: Point): number
	local length = 0
	for index = startIndex(ring, from) + 1, #ring.points do
		length += ground(ring.points[index - 1], ring.points[index])
	end
	return length + ground(ring.points[#ring.points], point)
end

-- Whether the path from `from` to the click (at `now`, at `point`) could
-- be walked: over every stretch [t_i, t_j] of it, the length across the
-- ground L_j - L_i <= v (t_j - t_i) + pathSlackStuds, v = walkSpeed x
-- speedSlack. In one pass: L_j - v t_j against the least L_i - v t_i so far.
function Barrels.plausible(ring: Ring, from: number, now: number, point: Point, walkSpeed: number, cfg): boolean
	local barrels = cfg.barrels
	local v = walkSpeed * barrels.speedSlack
	local first = startIndex(ring, from)
	local length = 0
	local least = -v * ring.times[first]
	local function reach(at: number): boolean
		local value = length - v * at
		if value - least > barrels.pathSlackStuds then
			return false
		end
		least = math.min(least, value)
		return true
	end
	for index = first + 1, #ring.points do
		length += ground(ring.points[index - 1], ring.points[index])
		if not reach(ring.times[index]) then
			return false
		end
	end
	length += ground(ring.points[#ring.points], point)
	return reach(math.max(now, ring.times[#ring.times]))
end

-- Whether `userId` takes barrel `barrelId` at `now`. Returns (true, the
-- barrel) and marks it taken, or (false, reason): "gone", "quiet",
-- "far", "implausible" -- none of them a strike (a race lost, a slow
-- tap, a player before 10:00).
function Barrels.claim(state: State, barrelId: number, now: number, check: Check, cfg): (boolean, any)
	local barrel = state.barrels[barrelId]
	if barrel == nil or not isAlive(barrel, now, cfg) then
		return false, "gone"
	end
	if not check.quietOver then
		return false, "quiet"
	end
	local barrels = cfg.barrels
	if distance(check.point, barrel.point) > barrels.maxDistance then
		return false, "far"
	end
	local from = math.max(barrel.at, check.ring.since)
	if not Barrels.plausible(check.ring, from, now, check.point, check.walkSpeed, cfg) then
		return false, "implausible"
	end
	barrel.taken = true
	return true, barrel
end

return Barrels
