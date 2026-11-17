-- Voyage event roll at departure, and the chest pity (guarantee) counter.
-- No Roblox API; RNG is injected the same way as Eggs.luau. See
-- docs/SPEC_SYSTEMS.md §6.3.

export type RNGLike = {
	NextNumber: (self: RNGLike) -> number,
}

export type EventResult = {
	outcome: string,
	pityTriggered: boolean,
	chestPityNext: number,
}

local VoyageEvents = {}

VoyageEvents.OUTCOMES = {
	"nothing",
	"wooden_chest",
	"silver_chest",
	"gold_chest",
	"cursed_chest",
	"golden_mutation",
	"rainbow_mutation",
}

-- Rank used only to decide "silver chest or better" for the pity guarantee:
-- wooden < silver < gold < cursed. "nothing" and the batch mutations are
-- not chests and never count toward resetting the counter.
local CHEST_RANK = { wooden_chest = 1, silver_chest = 2, gold_chest = 3, cursed_chest = 4 }

-- The hint shown as a boat leaves (owner, stage 2½): "chest" for any
-- chest, "mutation" for a golden or rainbow batch, nil for nothing. It
-- says that something will come back, never which chest or how much: the
-- reveal stays on the return (SPEC_ENGAGEMENT §6.4).
function VoyageEvents.hintFor(outcome: string?): ("chest" | "mutation")?
	if outcome ~= nil and CHEST_RANK[outcome] ~= nil then
		return "chest"
	elseif outcome == "golden_mutation" or outcome == "rainbow_mutation" then
		return "mutation"
	end
	return nil
end

function VoyageEvents.isSilverOrBetterChest(outcome: string): boolean
	local rank = CHEST_RANK[outcome]
	return rank ~= nil and rank >= CHEST_RANK.silver_chest
end

-- Picks an outcome from the cumulative distribution in `chances`, in
-- VoyageEvents.OUTCOMES order. `roll` must be in [0, 1).
function VoyageEvents.rollOutcome(chances: { [string]: number }, roll: number): string
	local cumulative = 0
	for _, outcome in VoyageEvents.OUTCOMES do
		cumulative += chances[outcome]
		if roll < cumulative then
			return outcome
		end
	end
	return VoyageEvents.OUTCOMES[#VoyageEvents.OUTCOMES]
end

-- The departure chances with the mutation chances x `mutationMult` (the
-- aurora boost, a first-entry event) and then every outcome but "nothing"
-- x `eventMult` (a storm, SPEC_SYSTEMS §8): "nothing" takes the
-- difference.
function VoyageEvents.chances(config, mutationMult: number?, eventMult: number?): { [string]: number }
	local base = config.voyage.eventChances
	local mult = mutationMult or 1
	local storm = eventMult or 1
	if mult == 1 and storm == 1 then
		return base
	end
	local chances = table.clone(base)
	for _, outcome in { "golden_mutation", "rainbow_mutation" } do
		chances.nothing -= base[outcome] * (mult - 1)
		chances[outcome] = base[outcome] * mult
	end
	if storm ~= 1 then
		for outcome, chance in chances do
			if outcome ~= "nothing" then
				chances.nothing -= chance * (storm - 1)
				chances[outcome] = chance * storm
			end
		end
	end
	assert(chances.nothing >= 0, "the event multipliers leave no room for nothing")
	return chances
end

-- Rolls the event for one voyage's departure. Mirrors Eggs.open's pity
-- rule exactly (SPEC_SYSTEMS §4/§6.3): the guarantee fires on the
-- chestGuaranteeAfter-th voyage in a row without silver-or-better
-- (chestPity >= guaranteeAfter - 1), and only replaces a roll that came
-- out below silver -- a natural gold or cursed chest on the same voyage is
-- kept, never downgraded.
function VoyageEvents.roll(
	rng: RNGLike,
	chestPity: number,
	config,
	mutationMult: number?,
	eventMult: number?
): EventResult
	assert(chestPity >= 0, "chestPity must be non-negative")
	local guaranteeAfter = config.voyage.chestGuaranteeAfter

	local roll = rng:NextNumber()
	local outcome = VoyageEvents.rollOutcome(VoyageEvents.chances(config, mutationMult, eventMult), roll)

	local pityTriggered = chestPity >= guaranteeAfter - 1
	if pityTriggered and not VoyageEvents.isSilverOrBetterChest(outcome) then
		outcome = "silver_chest"
	end

	local chestPityNext = if VoyageEvents.isSilverOrBetterChest(outcome) then 0 else chestPity + 1

	return {
		outcome = outcome,
		pityTriggered = pityTriggered,
		chestPityNext = chestPityNext,
	}
end

return VoyageEvents
