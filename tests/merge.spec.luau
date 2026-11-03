local Testkit = require("./testkit")
local Merge = require("../src/shared/logic/Merge")
local config = require("../src/shared/data/config")

local t = Testkit.new("Merge")

t:test("1 normal item requires 1 normal item", function()
	Testkit.expectEqual(Merge.itemsRequiredForTier(1, config), 1)
end)

t:test("1 gold item requires 3 normal items", function()
	Testkit.expectEqual(Merge.itemsRequiredForTier(2, config), 3)
end)

t:test("1 rainbow item requires 15 normal items", function()
	Testkit.expectEqual(Merge.itemsRequiredForTier(3, config), 15)
end)

t:test("itemsRequiredForN scales linearly", function()
	Testkit.expectEqual(Merge.itemsRequiredForN(3, 10, config), 150)
end)

t:test("power multipliers are x1/x3/x20", function()
	Testkit.expectEqual(Merge.powerMultiplier(1, config), 1)
	Testkit.expectEqual(Merge.powerMultiplier(2, config), 3)
	Testkit.expectEqual(Merge.powerMultiplier(3, config), 20)
end)

t:test("applyMerges converts exact multiples with no remainder", function()
	local merged, remainder = Merge.applyMerges(9, 1, config)
	Testkit.expectEqual(merged, 3)
	Testkit.expectEqual(remainder, 0)
end)

t:test("applyMerges keeps leftovers below the requirement", function()
	local merged, remainder = Merge.applyMerges(10, 1, config)
	Testkit.expectEqual(merged, 3)
	Testkit.expectEqual(remainder, 1)
end)

t:test("applyMerges at the top tier never merges (no upgrade target)", function()
	local merged, remainder = Merge.applyMerges(100, 3, config)
	Testkit.expectEqual(merged, 0)
	Testkit.expectEqual(remainder, 100)
end)

t:test("applyToInventory cascades normal -> gold -> rainbow in one pass", function()
	-- 15 normal items: 15 -> 5 gold (0 left) -> 1 rainbow (0 left).
	local newCounts, log = Merge.applyToInventory({ 15, 0, 0 }, config)
	Testkit.expectEqual(newCounts[1], 0)
	Testkit.expectEqual(newCounts[2], 0)
	Testkit.expectEqual(newCounts[3], 1)
	Testkit.expectEqual(#log, 2)
end)

t:test("applyToInventory does not mutate its input", function()
	local original = { 15, 0, 0 }
	Merge.applyToInventory(original, config)
	Testkit.expectEqual(original[1], 15)
	Testkit.expectEqual(original[2], 0)
	Testkit.expectEqual(original[3], 0)
end)

t:test("applyToInventory is deterministic across repeated calls", function()
	local first, _ = Merge.applyToInventory({ 100, 7, 2 }, config)
	local second, _ = Merge.applyToInventory({ 100, 7, 2 }, config)
	Testkit.expectEqual(first[1], second[1])
	Testkit.expectEqual(first[2], second[2])
	Testkit.expectEqual(first[3], second[3])
end)

return t
