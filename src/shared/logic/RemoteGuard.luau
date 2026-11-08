-- Per-player Remote protection (SPEC_SYSTEMS §9), no Roblox API:
-- argument validation, a token bucket per Remote, and a temporary block
-- after a series of strikes.
--
-- Strikes come only from garbage or foreign requests: wrong types, NaN,
-- fractions, extra arguments, someone else's ship, a step that isn't
-- available. Game refusals ("not enough coins", "ship at sea") and calls
-- dropped by the token bucket never strike: a real client hits them
-- through ordinary double-taps and lag.

local Numbers = require("./Numbers")

local RemoteGuard = {}

export type Params = {
	bucketCapacity: number,
	refillPerSecond: number,
	strikesToBlock: number,
	strikeWindowSeconds: number,
	blockSeconds: number,
}

export type Bucket = { tokens: number, updatedAt: number }

export type State = {
	buckets: { [string]: Bucket },
	strikes: { [string]: { number } },
	blockedUntil: { [string]: number },
}

export type Validator = (value: unknown) -> boolean

export type Verdict = "ok" | "blocked" | "throttled" | "invalid"

function RemoteGuard.newState(): State
	return { buckets = {}, strikes = {}, blockedUntil = {} }
end

-- Validators -----------------------------------------------------------

local MAX_ID_LENGTH = 64

-- snake_case-ish ids (SPEC_SYSTEMS §0): letters, digits, underscores.
function RemoteGuard.id(value: unknown): boolean
	return typeof(value) == "string"
		and #(value :: string) >= 1
		and #(value :: string) <= MAX_ID_LENGTH
		and string.match(value :: string, "^[%w_]+$") ~= nil
end

RemoteGuard.positiveInteger = Numbers.isPositiveFiniteInteger

function RemoteGuard.literal(expected: string): Validator
	return function(value)
		return value == expected
	end
end

function RemoteGuard.oneOf(...: Validator): Validator
	local options = { ... }
	return function(value)
		for _, option in options do
			if option(value) then
				return true
			end
		end
		return false
	end
end

function RemoteGuard.enum(values: { string }): Validator
	local set = {}
	for _, value in values do
		set[value] = true
	end
	return function(value)
		return typeof(value) == "string" and set[value :: string] == true
	end
end

RemoteGuard.variant = RemoteGuard.enum({ "normal", "gold", "rainbow" })

function RemoteGuard.boolean(value: unknown): boolean
	return typeof(value) == "boolean"
end

-- True if `args` (packed with table.pack) matches `schema` exactly: one
-- validator per argument, no extra arguments.
function RemoteGuard.validate(schema: { Validator }, args: { n: number, [number]: unknown }): boolean
	if args.n ~= #schema then
		return false
	end
	for index, validator in schema do
		if not validator(args[index]) then
			return false
		end
	end
	return true
end

-- Rate limiting ----------------------------------------------------------

-- Takes one token from the bucket of `remote`; false if it is empty.
function RemoteGuard.takeToken(state: State, remote: string, now: number, params: Params): boolean
	local bucket = state.buckets[remote]
	if bucket == nil then
		bucket = { tokens = params.bucketCapacity, updatedAt = now }
		state.buckets[remote] = bucket
	end
	local elapsed = math.max(0, now - bucket.updatedAt)
	bucket.tokens = math.min(params.bucketCapacity, bucket.tokens + elapsed * params.refillPerSecond)
	bucket.updatedAt = now
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

function RemoteGuard.isBlocked(state: State, remote: string, now: number): boolean
	local untilTime = state.blockedUntil[remote]
	return untilTime ~= nil and now < untilTime
end

-- Records a strike; returns true if this strike started a block.
function RemoteGuard.strike(state: State, remote: string, now: number, params: Params): boolean
	local times = state.strikes[remote] or {}
	local recent = {}
	for _, time in times do
		if now - time < params.strikeWindowSeconds then
			table.insert(recent, time)
		end
	end
	table.insert(recent, now)
	if #recent >= params.strikesToBlock then
		state.blockedUntil[remote] = now + params.blockSeconds
		state.strikes[remote] = {}
		return true
	end
	state.strikes[remote] = recent
	return false
end

-- The whole gate for one incoming call: blocked -> throttled -> invalid.
-- An "invalid" verdict has already recorded its strike.
function RemoteGuard.check(
	state: State,
	remote: string,
	now: number,
	schema: { Validator },
	args: { n: number, [number]: unknown },
	params: Params
): Verdict
	if RemoteGuard.isBlocked(state, remote, now) then
		return "blocked"
	end
	if not RemoteGuard.takeToken(state, remote, now, params) then
		return "throttled"
	end
	if not RemoteGuard.validate(schema, args) then
		RemoteGuard.strike(state, remote, now, params)
		return "invalid"
	end
	return "ok"
end

return RemoteGuard
