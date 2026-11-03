-- Confirms the merge combinatorics (3 normal -> 1 gold, 15 normal -> 1
-- rainbow) and that cascading a whole inventory through Merge is
-- deterministic (same input always gives the same output), since Merge is
-- supposed to have no randomness at all per docs/GAME_DESIGN.md section 5.

local Merge = require("../../src/shared/logic/Merge")
local config = require("../../src/shared/data/config")

local MergeChains = {}

local SAMPLE_COUNTS = { 1, 5, 10, 100 }
local SAMPLE_INVENTORIES = {
	{ 15, 0, 0 },
	{ 100, 7, 2 },
	{ 0, 0, 0 },
	{ 1000000, 1000, 10 },
}

function MergeChains.run()
	local lines = { "## Merge: combinatorics and determinism", "" }
	local passed = true

	table.insert(lines, "### Items required for N upgraded items")
	table.insert(lines, "")
	table.insert(lines, "| Tier | Items for 1 | Items for 5 | Items for 10 | Items for 100 |")
	table.insert(lines, "| --- | --- | --- | --- | --- |")
	for tier = 1, #config.merge.tiers do
		local row = { config.merge.tiers[tier] }
		for _, n in SAMPLE_COUNTS do
			table.insert(row, tostring(Merge.itemsRequiredForN(tier, n, config)))
		end
		table.insert(lines, "| " .. table.concat(row, " | ") .. " |")
	end
	table.insert(lines, "")

	local goldRequirement = Merge.itemsRequiredForTier(2, config)
	local rainbowRequirement = Merge.itemsRequiredForTier(3, config)
	local combinatoricsOk = goldRequirement == 3 and rainbowRequirement == 15
	passed = passed and combinatoricsOk
	table.insert(
		lines,
		string.format(
			"Gold requires %d normal items, rainbow requires %d normal items -- %s",
			goldRequirement,
			rainbowRequirement,
			if combinatoricsOk then "PASS" else "FAIL"
		)
	)
	table.insert(lines, "")

	table.insert(lines, "### Determinism of applyToInventory")
	table.insert(lines, "")
	table.insert(lines, "| Input counts | Result (1st call) | Result (2nd call) | OK |")
	table.insert(lines, "| --- | --- | --- | --- |")
	for _, inventory in SAMPLE_INVENTORIES do
		local first = Merge.applyToInventory(inventory, config)
		local second = Merge.applyToInventory(inventory, config)
		local same = first[1] == second[1] and first[2] == second[2] and first[3] == second[3]
		passed = passed and same
		table.insert(
			lines,
			string.format(
				"| {%d, %d, %d} | {%d, %d, %d} | {%d, %d, %d} | %s |",
				inventory[1],
				inventory[2],
				inventory[3],
				first[1],
				first[2],
				first[3],
				second[1],
				second[2],
				second[3],
				if same then "PASS" else "FAIL"
			)
		)
	end
	table.insert(lines, "")

	return { markdown = table.concat(lines, "\n"), passed = passed }
end

local result = MergeChains.run()
print(result.markdown)
print(if result.passed then "MergeChains: PASS" else "MergeChains: FAIL")

return {
	run = function()
		return result
	end,
}
