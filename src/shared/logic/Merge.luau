-- Merge is always deterministic and always succeeds: no RNG here. See
-- docs/GAME_DESIGN.md section 5. config.merge.requirements[tier] is the
-- number of tier-`tier` items needed to produce one tier-`tier+1` item
-- (tier 1 = normal->gold, tier 2 = gold->rainbow).

local Merge = {}

local function tierCount(config): number
	return #config.merge.tiers
end

-- How many base (tier 1 / "normal") items are needed for one item at the
-- given tier (tier 1 = already a normal item, costs 1).
function Merge.itemsRequiredForTier(tier: number, config): number
	assert(tier >= 1 and tier <= tierCount(config), "tier out of range")
	local total = 1
	for upgrade = 1, tier - 1 do
		total *= config.merge.requirements[upgrade]
	end
	return total
end

function Merge.itemsRequiredForN(tier: number, n: number, config): number
	return Merge.itemsRequiredForTier(tier, config) * n
end

function Merge.powerMultiplier(tier: number, config): number
	assert(tier >= 1 and tier <= tierCount(config), "tier out of range")
	return config.merge.powerMultiplier[tier]
end

-- Merges as many groups of `count` tier-`tier` items as possible into the
-- next tier up. Returns 0 merged (and the full count as remainder) if
-- `tier` is already the top tier (no upgrade target exists).
function Merge.applyMerges(count: number, tier: number, config): (number, number)
	assert(count >= 0, "count must be non-negative")
	local requirement = config.merge.requirements[tier]
	if requirement == nil then
		return 0, count
	end
	local merged = math.floor(count / requirement)
	local remainder = count % requirement
	return merged, remainder
end

-- Cascades merges upward from the lowest tier. Does not mutate `counts`;
-- returns a new counts array plus a log of {tier, merged} entries.
function Merge.applyToInventory(counts: { number }, config): ({ number }, { { tier: number, merged: number } })
	local newCounts = table.clone(counts)
	local log = {}
	for tier = 1, tierCount(config) do
		local merged, remainder = Merge.applyMerges(newCounts[tier] or 0, tier, config)
		newCounts[tier] = remainder
		if merged > 0 then
			table.insert(log, { tier = tier, merged = merged })
			newCounts[tier + 1] = (newCounts[tier + 1] or 0) + merged
		end
	end
	return newCounts, log
end

return Merge
