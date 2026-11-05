-- Confirms SPEC_SYSTEMS §11 simulation 6: the share of voyage sequences
-- that reach the chestGuaranteeAfter-th voyage without a natural
-- silver-or-better chest should land around 45% -- with P(silver+) =
-- 2.7% and guaranteeAfter = 30, (1 - 0.027)^29 ~= 45.2%, so this is a
-- sizeable source of silver chests, not a rare backstop (GAME_DESIGN §12
-- says that's intentional).

local VoyageEvents = require("../../src/shared/logic/VoyageEvents")
local config = require("../../src/shared/data/config")

local ChestPity = {}

local PLAYER_COUNT = 100000
local TARGET = 0.45
local TOLERANCE = 0.03

local function makeRng(seed: number)
	math.randomseed(seed)
	return {
		NextNumber = function(_self)
			return math.random()
		end,
	}
end

function ChestPity.run()
	local guaranteeAfter = config.voyage.chestGuaranteeAfter
	local rng = makeRng(777)
	local reached = 0

	for _ = 1, PLAYER_COUNT do
		local chestPity = 0
		local hitSilverPlus = false
		for _ = 1, guaranteeAfter - 1 do
			local result = VoyageEvents.roll(rng, chestPity, config)
			chestPity = result.chestPityNext
			if VoyageEvents.isSilverOrBetterChest(result.outcome) then
				hitSilverPlus = true
			end
		end
		if not hitSilverPlus then
			reached += 1
		end
	end

	local rate = reached / PLAYER_COUNT
	local ok = math.abs(rate - TARGET) <= TOLERANCE

	local lines = {
		"## Voyage: chest pity guarantee",
		"",
		`Sequences reaching voyage {guaranteeAfter} without a natural silver-or-better chest (N = {PLAYER_COUNT}):`,
		"",
		"| guaranteeAfter | Measured | Target | OK |",
		"| --- | --- | --- | --- |",
		string.format(
			"| %d | %.2f%% | %.0f%% +/- %.0fpp | %s |",
			guaranteeAfter,
			rate * 100,
			TARGET * 100,
			TOLERANCE * 100,
			if ok then "PASS" else "FAIL"
		),
		"",
	}

	return { markdown = table.concat(lines, "\n"), passed = ok }
end

local result = ChestPity.run()
print(result.markdown)
print(if result.passed then "ChestPity: PASS" else "ChestPity: FAIL")

return {
	run = function()
		return result
	end,
}
