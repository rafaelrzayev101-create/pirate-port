local Testkit = require("./testkit")
local VoyageEvents = require("../src/shared/logic/VoyageEvents")
local Chests = require("../src/shared/logic/Chests")
local config = require("../src/shared/data/config")

local t = Testkit.new("VoyageEvents")

local function queueRng(values: { number })
	local queue = table.clone(values)
	local index = 0
	return {
		NextNumber = function(_self)
			index += 1
			local value = queue[index]
			assert(value ~= nil, "rng queue exhausted")
			return value
		end,
	}
end

t:test("event chances sum to 1", function()
	local total = 0
	for _, outcome in VoyageEvents.OUTCOMES do
		total += config.voyage.eventChances[outcome]
	end
	Testkit.expectClose(total, 1, 1e-9)
end)

t:test("each chest's content chances sum to 1", function()
	for chestId, entries in config.voyage.chestContents do
		local total = 0
		for _, entry in entries do
			total += entry.chance
		end
		Testkit.expectClose(total, 1, 1e-9, chestId)
	end
end)

t:test("rollOutcome respects cumulative boundaries", function()
	local chances = config.voyage.eventChances
	Testkit.expectEqual(VoyageEvents.rollOutcome(chances, 0), "nothing")
	Testkit.expectEqual(VoyageEvents.rollOutcome(chances, 0.8999), "nothing")
	Testkit.expectEqual(VoyageEvents.rollOutcome(chances, 0.9001), "wooden_chest")
	Testkit.expectEqual(VoyageEvents.rollOutcome(chances, 0.9999), "rainbow_mutation")
end)

t:test("isSilverOrBetterChest matches the pity-relevant chest tiers only", function()
	Testkit.expectEqual(VoyageEvents.isSilverOrBetterChest("nothing"), false)
	Testkit.expectEqual(VoyageEvents.isSilverOrBetterChest("wooden_chest"), false)
	Testkit.expectEqual(VoyageEvents.isSilverOrBetterChest("golden_mutation"), false)
	Testkit.expectEqual(VoyageEvents.isSilverOrBetterChest("silver_chest"), true)
	Testkit.expectEqual(VoyageEvents.isSilverOrBetterChest("gold_chest"), true)
	Testkit.expectEqual(VoyageEvents.isSilverOrBetterChest("cursed_chest"), true)
end)

t:test("roll increments chestPity on anything below silver chest", function()
	local rng = queueRng({ 0 }) -- "nothing"
	local result = VoyageEvents.roll(rng, 5, config)
	Testkit.expectEqual(result.outcome, "nothing")
	Testkit.expectEqual(result.chestPityNext, 6)
end)

t:test("roll resets chestPity on a natural silver-or-better chest", function()
	-- cumulative: nothing 0.900, wooden_chest 0.950, silver_chest 0.970.
	local rng = queueRng({ 0.96 }) -- "silver_chest"
	local result = VoyageEvents.roll(rng, 5, config)
	Testkit.expectEqual(result.outcome, "silver_chest")
	Testkit.expectEqual(result.chestPityNext, 0)
end)

t:test("pity triggers at chestGuaranteeAfter - 1 and forces silver chest on a sub-silver roll", function()
	local guaranteeAfter = config.voyage.chestGuaranteeAfter
	local rng = queueRng({ 0 }) -- "nothing" naturally
	local result = VoyageEvents.roll(rng, guaranteeAfter - 1, config)
	Testkit.expectEqual(result.pityTriggered, true)
	Testkit.expectEqual(result.outcome, "silver_chest")
	Testkit.expectEqual(result.chestPityNext, 0)
end)

t:test("pity never downgrades a natural gold or cursed chest", function()
	-- cumulative: ... silver_chest 0.970, gold_chest 0.976.
	local guaranteeAfter = config.voyage.chestGuaranteeAfter
	local rng = queueRng({ 0.975 }) -- "gold_chest"
	local result = VoyageEvents.roll(rng, guaranteeAfter - 1, config)
	Testkit.expectEqual(result.pityTriggered, true)
	Testkit.expectEqual(result.outcome, "gold_chest")
end)

t:test("pity overrides a natural batch mutation (not a chest) with silver chest", function()
	-- cumulative: ... cursed_chest 0.977, golden_mutation 0.996, rainbow_mutation 1.000.
	local guaranteeAfter = config.voyage.chestGuaranteeAfter
	local rng = queueRng({ 0.999 }) -- "rainbow_mutation" naturally
	local result = VoyageEvents.roll(rng, guaranteeAfter - 1, config)
	Testkit.expectEqual(result.pityTriggered, true)
	Testkit.expectEqual(result.outcome, "silver_chest")
	Testkit.expectEqual(result.chestPityNext, 0)
end)

t:test("a generator that never rolls silver+ hits the guarantee exactly on the 30th voyage", function()
	local guaranteeAfter = config.voyage.chestGuaranteeAfter
	local chestPity = 0
	for voyageIndex = 1, guaranteeAfter do
		local rng = queueRng({ 0 }) -- always "nothing" naturally
		local result = VoyageEvents.roll(rng, chestPity, config)
		if voyageIndex < guaranteeAfter then
			Testkit.expectEqual(result.outcome, "nothing", `voyage {voyageIndex}`)
		else
			Testkit.expectEqual(result.outcome, "silver_chest", `voyage {voyageIndex} (guaranteeAfter)`)
			Testkit.expectEqual(result.chestPityNext, 0)
		end
		chestPity = result.chestPityNext
	end
end)

t:test("Chests.open returns coins within [min, max] x V for a coin roll", function()
	local rng = queueRng({ 0, 0.5 }) -- first entry (coins, 70% share), midpoint of the range
	local result = Chests.open("wooden_chest", 100, rng, config)
	Testkit.expectEqual(result.kind, "coins")
	Testkit.expectClose(result.coins, 100, 1e-9) -- min=0.5,max=1.5 -> midpoint 1.0 * V
end)

t:test("Chests.open returns the symbolic entry as-is for non-coin rolls", function()
	local rng = queueRng({ 0.99 }) -- wooden_chest's third entry: luck_boost
	local result = Chests.open("wooden_chest", 100, rng, config)
	Testkit.expectEqual(result.kind, "luck_boost")
	Testkit.expectEqual(result.multiplier, 2)
end)

t:test("hintFor: chest for any chest, mutation for golden and rainbow, nothing otherwise", function()
	for _, chest in { "wooden_chest", "silver_chest", "gold_chest", "cursed_chest" } do
		Testkit.expectEqual(VoyageEvents.hintFor(chest), "chest", chest)
	end
	Testkit.expectEqual(VoyageEvents.hintFor("golden_mutation"), "mutation")
	Testkit.expectEqual(VoyageEvents.hintFor("rainbow_mutation"), "mutation")
	Testkit.expectEqual(VoyageEvents.hintFor("nothing"), nil)
	Testkit.expectEqual(VoyageEvents.hintFor(nil), nil)
	for _, outcome in VoyageEvents.OUTCOMES do
		Testkit.expectTrue(outcome == "nothing" or VoyageEvents.hintFor(outcome) ~= nil, `{outcome} has a hint`)
	end
end)

-- Stage 4 plan, commit S1's table: a storm multiplies every outcome but
-- "nothing" by 3 (SPEC_SYSTEMS §8), on top of the aurora's x2 to the
-- mutations; "nothing" takes the difference.
t:test("a storm x3, alone and with the aurora: the plan's table", function()
	local expected = {
		storm = {
			nothing = 0.700,
			wooden_chest = 0.150,
			silver_chest = 0.060,
			gold_chest = 0.018,
			cursed_chest = 0.003,
			golden_mutation = 0.057,
			rainbow_mutation = 0.012,
		},
		stormAurora = {
			nothing = 0.631,
			wooden_chest = 0.150,
			silver_chest = 0.060,
			gold_chest = 0.018,
			cursed_chest = 0.003,
			golden_mutation = 0.114,
			rainbow_mutation = 0.024,
		},
	}
	local got = {
		storm = VoyageEvents.chances(config, 1, 3),
		stormAurora = VoyageEvents.chances(config, 2, 3),
	}
	for case, want in expected do
		local total = 0
		for _, outcome in VoyageEvents.OUTCOMES do
			Testkit.expectClose(got[case][outcome], want[outcome], 1e-9, `{case} {outcome}`)
			total += got[case][outcome]
		end
		Testkit.expectClose(total, 1, 1e-9, `{case} sums to 1`)
	end
	-- No storm: the very table of the config (the reference's draws stay
	-- the same).
	Testkit.expectEqual(VoyageEvents.chances(config, 1, 1), config.voyage.eventChances)
	Testkit.expectEqual(VoyageEvents.chances(config), config.voyage.eventChances)
end)

return t
