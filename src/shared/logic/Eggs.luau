-- Egg opening: rarity roll, secret/golden bonus rolls, and the pity
-- (guarantee) counter. No Roblox API; RNG is injected by the caller as any
-- object with a :NextNumber(): number method returning a value in [0, 1),
-- which Roblox's Random.new() already satisfies. The caller (server) owns
-- the seed; this module never creates its own randomness. See
-- docs/GAME_DESIGN.md sections 3-4.

export type RNGLike = {
	NextNumber: (self: RNGLike) -> number,
}

export type EggResult = {
	rarity: string,
	isSecret: boolean,
	isGolden: boolean,
	pityTriggered: boolean,
	pityCountNext: number,
}

local Eggs = {}

-- Picks a rarity from a cumulative distribution over `order`. `roll` must
-- be in [0, 1). The last rarity in `order` is returned as a fallback for
-- floating point rounding at the very top of the range.
function Eggs.rollRarity(order: { string }, chances: { [string]: number }, roll: number): string
	local cumulative = 0
	for _, rarity in order do
		cumulative += chances[rarity]
		if roll < cumulative then
			return rarity
		end
	end
	return order[#order]
end

-- Opens one egg of the given tier. Always consumes exactly 3 rng:NextNumber()
-- calls, in this order: secret roll, rarity roll, golden-item bonus roll.
-- A fixed call count keeps opens deterministic to test against a queue of
-- pre-seeded numbers, regardless of which branch (pity / secret) is taken.
function Eggs.open(tier: string, rng: RNGLike, pityCount: number, config): EggResult
	local eggsConfig = config.eggs
	local chances = eggsConfig.chances[tier]
	assert(chances, `unknown egg tier: {tier}`)
	local pityConfig = eggsConfig.pity[tier]
	assert(pityCount >= 0, "pityCount must be non-negative")

	local secretRoll = rng:NextNumber()
	local isSecret = secretRoll < eggsConfig.secretChance

	local pityTriggered = pityCount >= pityConfig.guaranteeAfter

	local rarityRoll = rng:NextNumber()
	local rarity: string
	if pityTriggered then
		-- Guarantee at least legendary, but keep mythic's relative share
		-- instead of flattening every pity hit to legendary.
		local legendaryWeight = chances.legendary
		local mythicWeight = chances.mythic
		local total = legendaryWeight + mythicWeight
		if rarityRoll < legendaryWeight / total then
			rarity = "legendary"
		else
			rarity = "mythic"
		end
	else
		rarity = Eggs.rollRarity(eggsConfig.rarityOrder, chances, rarityRoll)
	end

	local goldenRoll = rng:NextNumber()
	local isGolden = goldenRoll < eggsConfig.goldenItemChance

	if isSecret then
		rarity = "secret"
	end

	local gotLegendaryOrAbove = rarity == "legendary" or rarity == "mythic" or rarity == "secret"
	local pityCountNext = if gotLegendaryOrAbove then 0 else pityCount + 1

	return {
		rarity = rarity,
		isSecret = isSecret,
		isGolden = isGolden,
		pityTriggered = pityTriggered,
		pityCountNext = pityCountNext,
	}
end

return Eggs
