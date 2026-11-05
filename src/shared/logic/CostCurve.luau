-- Shipyard upgrade cost/speed curves. No Roblox API. See
-- docs/GAME_DESIGN.md section 13.

local CostCurve = {}

export type UpgradeCostParams = {
	c0: number,
	growth: number,
	seaMultiplier: number,
}

-- GAME_DESIGN §13: price of a ship's next cargo or speed level,
-- c0 * growth^level * seaMultiplier^(furthestSea - 1). `level` is the
-- ship's current level on that track (levels belong to the ship and start
-- at 0 on a new class). `furthestSea` is the furthest sea the PLAYER has
-- opened, not the ship's class, so an old ship can't be levelled at
-- sea-1 prices. The only source of upgrade prices for the game and sims.
function CostCurve.upgradeCost(level: number, furthestSea: number, params: UpgradeCostParams): number
	assert(level >= 0 and level % 1 == 0, "level must be a non-negative integer")
	assert(furthestSea >= 1 and furthestSea % 1 == 0, "furthestSea must be a positive integer")
	return params.c0 * params.growth ^ level * params.seaMultiplier ^ (furthestSea - 1)
end

-- The whole-coin price actually charged: upgradeCost rounded up. A value
-- that is an integer up to floating point noise (10 * 1.15^0 * 10^k) is
-- not bumped to the next coin.
function CostCurve.upgradePrice(level: number, furthestSea: number, params: UpgradeCostParams): number
	local exact = CostCurve.upgradeCost(level, furthestSea, params)
	local nearest = math.floor(exact + 0.5)
	if math.abs(exact - nearest) <= 1e-9 * math.max(1, exact) then
		return nearest
	end
	return math.ceil(exact)
end

-- Plain geometric cost, baseCost * growth^level. Used only for the
-- disproven flat variant (config.disprovenFlatCost) in the reference
-- player's comparison run.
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
