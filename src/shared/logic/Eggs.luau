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

-- SPEC_SYSTEMS §0: common=1, uncommon=2, rare=3, epic=4, legendary=5,
-- mythic=6, secret=7. Used only to compare a rolled rarity against
-- legendary for the pity override below.
local RARITY_RANK = {
	common = 1,
	uncommon = 2,
	rare = 3,
	epic = 4,
	legendary = 5,
	mythic = 6,
	secret = 7,
}

-- SPEC_SYSTEMS §4: luck multiplies the weight of every rarity ranked rare or
-- above, then everything is renormalized so the result always sums to 1.
-- The same function builds both the actual roll distribution and the
-- player-facing odds window, so the displayed percentages can never drift
-- from what the roll actually uses. `luck` is the caller's already-combined
-- and already-capped (<=10) product of luck sources (§4); this function
-- does not clamp it.
function Eggs.rarityProbabilities(weights: { [string]: number }, luck: number, order: { string }): { [string]: number }
	assert(luck > 0, "luck must be positive")
	local weighted = {}
	local total = 0
	for _, rarity in order do
		local boosted = RARITY_RANK[rarity] >= RARITY_RANK.rare
		local w = weights[rarity] * (if boosted then luck else 1)
		weighted[rarity] = w
		total += w
	end
	local probabilities = {}
	for _, rarity in order do
		probabilities[rarity] = weighted[rarity] / total
	end
	return probabilities
end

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
--
-- SPEC_SYSTEMS §4: the guarantee fires on the pityN-th open in a row without
-- legendary-or-rarer (profile.pity >= pityN - 1), and only replaces a roll
-- that came out BELOW legendary -- a natural mythic or secret on that same
-- open is left alone, never downgraded to legendary.
function Eggs.open(tier: string, rng: RNGLike, pityCount: number, config, luck: number?): EggResult
	local eggsConfig = config.eggs
	local chances = eggsConfig.chances[tier]
	assert(chances, `unknown egg tier: {tier}`)
	local pityConfig = eggsConfig.pity[tier]
	assert(pityCount >= 0, "pityCount must be non-negative")

	local secretRoll = rng:NextNumber()
	local isSecret = secretRoll < eggsConfig.secretChance

	local probabilities = Eggs.rarityProbabilities(chances, luck or 1, eggsConfig.rarityOrder)
	local rarityRoll = rng:NextNumber()
	local rarity = Eggs.rollRarity(eggsConfig.rarityOrder, probabilities, rarityRoll)

	local pityTriggered = pityCount >= pityConfig.guaranteeAfter - 1
	if pityTriggered and RARITY_RANK[rarity] < RARITY_RANK.legendary then
		rarity = "legendary"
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
