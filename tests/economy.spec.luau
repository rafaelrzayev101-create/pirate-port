local Testkit = require("./testkit")
local Economy = require("../src/shared/logic/Economy")
local config = require("../src/shared/data/config")

local t = Testkit.new("Economy")

t:test("incomePerMinute matches SPEC_SYSTEMS §1 reference table", function()
	Testkit.expectClose(Economy.incomePerMinute(1, config), 333.3, 0.1)
	Testkit.expectClose(Economy.incomePerMinute(2, config), 1666.5, 1)
	Testkit.expectClose(Economy.incomePerMinute(7, config), 5.21e6, 1e4)
	Testkit.expectClose(Economy.incomePerMinute(10, config), 651e6, 1e6)
end)

t:test("income x5 per sea", function()
	for seaIndex = 1, 9 do
		local ratio = Economy.incomePerMinute(seaIndex + 1, config) / Economy.incomePerMinute(seaIndex, config)
		Testkit.expectClose(ratio, 5, 1e-9)
	end
end)

t:test("eggPrice matches SPEC_SYSTEMS §1 reference table (basic tier)", function()
	Testkit.expectClose(Economy.eggPrice(1, "basic", config), 111, 1)
	Testkit.expectClose(Economy.eggPrice(2, "basic", config), 556, 1)
	Testkit.expectClose(Economy.eggPrice(3, "basic", config), 2778, 1)
end)

t:test("eggPrice scales x3 for silver and x10 for gold", function()
	local basic = Economy.eggPrice(4, "basic", config)
	Testkit.expectClose(Economy.eggPrice(4, "silver", config), basic * 3, 1e-6)
	Testkit.expectClose(Economy.eggPrice(4, "gold", config), basic * 10, 1e-6)
end)

-- SPEC_SYSTEMS §11 invariant 3: merging must not create or destroy money --
-- 3 normal -> 1 gold and 5 gold -> 1 rainbow must cash out identically
-- before and after.
t:test("merging to gold or rainbow does not change total sell value", function()
	local normalToGold, goldToRainbow = config.merge.requirements[1], config.merge.requirements[2]
	for _, rarity in config.eggs.rarityOrder do
		local normalValue = Economy.sellValue(rarity, "normal", 3, config)
		local goldValue = Economy.sellValue(rarity, "gold", 3, config)
		local rainbowValue = Economy.sellValue(rarity, "rainbow", 3, config)

		Testkit.expectClose(normalValue * normalToGold, goldValue, 1e-6, rarity)
		Testkit.expectClose(goldValue * goldToRainbow, rainbowValue, 1e-6, rarity)
		Testkit.expectClose(normalValue * normalToGold * goldToRainbow, rainbowValue, 1e-6, rarity)
	end
end)

t:test("sellValue grows with rarity and sea (deeper content is worth more)", function()
	local previous = 0
	for _, rarity in config.eggs.rarityOrder do
		local value = Economy.sellValue(rarity, "normal", 1, config)
		Testkit.expectTrue(value > previous, rarity)
		previous = value
	end

	local previousSea = 0
	for seaIndex = 1, 5 do
		local value = Economy.sellValue("common", "normal", seaIndex, config)
		Testkit.expectTrue(value > previousSea, `sea {seaIndex}`)
		previousSea = value
	end
end)

return t
