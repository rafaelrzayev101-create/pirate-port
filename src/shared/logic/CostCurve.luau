-- Shipyard upgrade cost/speed curves. No Roblox API. See
-- docs/GAME_DESIGN.md section 13.

local CostCurve = {}

function CostCurve.cost(level: number, baseCost: number, growth: number): number
	assert(level >= 0, "level must be non-negative")
	return baseCost * growth ^ level
end

function CostCurve.totalCost(fromLevel: number, toLevel: number, baseCost: number, growth: number): number
	assert(fromLevel <= toLevel, "fromLevel must not exceed toLevel")
	local total = 0
	for level = fromLevel, toLevel - 1 do
		total += CostCurve.cost(level, baseCost, growth)
	end
	return total
end

-- Every `interval` levels multiplies yield by `factor` (multiplicatively,
-- so level 50 with interval 25 is factor^2, not factor*2).
function CostCurve.milestoneMultiplier(level: number, interval: number, factor: number): number
	assert(interval > 0, "interval must be positive")
	return factor ^ math.floor(level / interval)
end

function CostCurve.effectiveRate(baseRate: number, level: number, interval: number, factor: number): number
	return baseRate * CostCurve.milestoneMultiplier(level, interval, factor)
end

-- Continuous ("smoothed") version of the same doubling-every-`interval`-
-- levels shape, without milestoneMultiplier's flat plateau between
-- milestones. A greedy "only buy if it helps right now" purchase rule
-- never buys a level that yields zero marginal benefit, so a stepwise
-- curve effectively locks it out of every level that isn't itself a
-- milestone; this spreads the same total growth evenly across levels.
function CostCurve.smoothMilestoneMultiplier(level: number, interval: number, factor: number): number
	assert(interval > 0, "interval must be positive")
	return factor ^ (level / interval)
end

-- Diminishing-returns speedup that never reaches zero time.
function CostCurve.time(baseTime: number, level: number, decay: number): number
	assert(level >= 0, "level must be non-negative")
	return baseTime / (1 + decay * level)
end

return CostCurve
