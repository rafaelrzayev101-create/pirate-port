-- Voyage gate timing and timestamp-based progress. No os.time() here: the
-- departure/now timestamps are always passed in by the caller, so this
-- module stays pure and the server-side service can call Voyage.resolve
-- with os.time() at login per CLAUDE.md's "store departure time, compute
-- the result on login" rule. See docs/GAME_DESIGN.md sections 6 and 13.

local CostCurve = require("./CostCurve")

local Voyage = {}

-- seaIndex is 1-based (1 = starting sea, no entry gate). Returns the
-- cost to enter seaIndex from the sea before it.
function Voyage.gateCost(seaIndex: number, config): number
	local sea = config.seas[seaIndex]
	assert(sea, "sea index out of range")
	assert(sea.gateCostToEnter ~= nil, "sea has no entry gate")
	return sea.gateCostToEnter
end

-- How much more valuable this sea's resource is versus the first sea's.
-- This is also SPEC_SYSTEMS §1/§7's market base(n) = 5^(n-1), i.e. the
-- resource's price on an empty market (S=0) -- Market.price/revenueForSale
-- take it as their `base` argument, one value per sea's resource.
function Voyage.resourceValueMultiplier(seaIndex: number, config): number
	assert(config.seas[seaIndex] ~= nil, "sea index out of range")
	return 5 ^ (seaIndex - 1)
end

-- Expected time (seconds) to earn enough to afford the gate into seaIndex,
-- given a flat baseIncomePerSecond scaled by the PREVIOUS sea's resource
-- value (that's the income the player actually has while grinding toward
-- the gate). Gate cost grows x10 and resource value x5 per sea, so this
-- doubles from sea to sea for any baseIncomePerSecond > 0.
function Voyage.timeToGateSeconds(seaIndex: number, baseIncomePerSecond: number, config): number
	assert(baseIncomePerSecond > 0, "baseIncomePerSecond must be positive")
	local cost = Voyage.gateCost(seaIndex, config)
	local incomeRate = baseIncomePerSecond * Voyage.resourceValueMultiplier(seaIndex - 1, config)
	return cost / incomeRate
end

function Voyage.progress(departureTime: number, now: number, durationSeconds: number): number
	assert(durationSeconds > 0, "durationSeconds must be positive")
	return math.clamp((now - departureTime) / durationSeconds, 0, 1)
end

function Voyage.isComplete(departureTime: number, now: number, durationSeconds: number): boolean
	return now - departureTime >= durationSeconds
end

function Voyage.remainingSeconds(departureTime: number, now: number, durationSeconds: number): number
	return math.max(0, durationSeconds - (now - departureTime))
end

-- A voyage either has fully arrived (and yields its cargo) or hasn't
-- (cargo is 0) -- there is no partial cargo, matching "no losing" design.
function Voyage.resolve(
	departureTime: number,
	now: number,
	durationSeconds: number,
	cargoAmount: number
): { complete: boolean, cargo: number, remainingSeconds: number }
	local complete = Voyage.isComplete(departureTime, now, durationSeconds)
	return {
		complete = complete,
		cargo = if complete then cargoAmount else 0,
		remainingSeconds = Voyage.remainingSeconds(departureTime, now, durationSeconds),
	}
end

-- Voyage duration itself benefits from the same diminishing-returns speed
-- curve as shipyard upgrades (engine level), per CostCurve.time.
function Voyage.duration(baseDurationSeconds: number, engineLevel: number, timeDecay: number): number
	return CostCurve.time(baseDurationSeconds, engineLevel, timeDecay)
end

return Voyage
