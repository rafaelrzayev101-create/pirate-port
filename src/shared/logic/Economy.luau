-- Reference economy formulas from docs/SPEC_SYSTEMS.md §1 (income/egg
-- price curve) and §5 (item sell value). No Roblox API.

local Economy = {}

-- income(n) = referenceIncomePerMinuteAtSea1 * 5^(n-1) coins/minute for a
-- reference player at sea n.
function Economy.incomePerMinute(seaIndex: number, config): number
	assert(config.seas[seaIndex] ~= nil, "sea index out of range")
	return config.economy.referenceIncomePerMinuteAtSea1 * 5 ^ (seaIndex - 1)
end

-- eggPrice(n, tier) = income(n) * simpleEggEffortSeconds/60 (a basic egg
-- costs that many seconds of reference income), scaled by the tier's
-- price multiplier (silver x3, gold x10).
function Economy.eggPrice(seaIndex: number, tier: string, config): number
	local multiplier = config.eggs.tierPriceMultiplier[tier]
	assert(multiplier, `unknown egg tier: {tier}`)
	return Economy.incomePerMinute(seaIndex, config) * config.economy.simpleEggEffortSeconds / 60 * multiplier
end

-- Sell value of one item: sellFrac(rarity) * eggPrice(seaId, basic tier) *
-- the variant's sell multiplier (normal x1, gold x3, rainbow x15 -- not
-- merge's x20 power multiplier, so merging never creates money).
function Economy.sellValue(rarity: string, variant: string, seaIndex: number, config): number
	local frac = config.items.sellFrac[rarity]
	assert(frac, `unknown rarity: {rarity}`)
	local variantMultiplier = config.items.sellVariantMultiplier[variant]
	assert(variantMultiplier, `unknown variant: {variant}`)
	local basicEggPrice = Economy.eggPrice(seaIndex, "basic", config)
	return frac * basicEggPrice * variantMultiplier
end

return Economy
