-- Resolves one chest's single content roll (SPEC_SYSTEMS §6.3). Coin
-- entries are rolled uniformly in [min, max] x V, where V is this voyage's
-- value (cargo x base price on an empty market). Egg/item/boost entries
-- are returned as-is -- the actual item pools are stage 3 content, not
-- stage 1 logic, so this module stays symbolic about what they contain.

export type RNGLike = {
	NextNumber: (self: RNGLike) -> number,
}

local Chests = {}

function Chests.open(chestId: string, V: number, rng: RNGLike, config): { [string]: any }
	assert(V >= 0, "V must be non-negative")
	local entries = config.voyage.chestContents[chestId]
	assert(entries, `unknown chest: {chestId}`)

	local roll = rng:NextNumber()
	local cumulative = 0
	local entry = entries[#entries]
	for _, candidate in entries do
		cumulative += candidate.chance
		if roll < cumulative then
			entry = candidate
			break
		end
	end

	if entry.kind == "coins" then
		local span = entry.max - entry.min
		return { kind = "coins", coins = (entry.min + rng:NextNumber() * span) * V }
	end
	return entry
end

return Chests
