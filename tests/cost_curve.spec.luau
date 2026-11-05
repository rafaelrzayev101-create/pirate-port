local Testkit = require("./testkit")
local CostCurve = require("../src/shared/logic/CostCurve")

local t = Testkit.new("CostCurve")

local params = { c0 = 10, growth = 1.15, seaMultiplier = 10 }

t:test("upgradeCost at level 0 in sea 1 equals c0", function()
	Testkit.expectEqual(CostCurve.upgradeCost(0, 1, params), 10)
end)

t:test("upgradeCost grows by `growth` per level", function()
	for level = 0, 30 do
		local ratio = CostCurve.upgradeCost(level + 1, 1, params) / CostCurve.upgradeCost(level, 1, params)
		Testkit.expectClose(ratio, 1.15, 1e-9, `level {level}`)
	end
end)

t:test("upgradeCost grows by `seaMultiplier` per furthest open sea", function()
	for sea = 1, 9 do
		local ratio = CostCurve.upgradeCost(5, sea + 1, params) / CostCurve.upgradeCost(5, sea, params)
		Testkit.expectClose(ratio, 10, 1e-9, `sea {sea}`)
	end
end)

t:test("upgradeCost matches c0 * 1.15^L * 10^(m-1) at a sample point", function()
	Testkit.expectClose(CostCurve.upgradeCost(10, 3, params), 10 * 1.15 ^ 10 * 100, 1e-6)
end)

t:test("upgradePrice is upgradeCost rounded up to a whole coin", function()
	Testkit.expectEqual(CostCurve.upgradePrice(0, 1, params), 10)
	Testkit.expectEqual(CostCurve.upgradePrice(1, 1, params), 12) -- 11.5
	Testkit.expectEqual(CostCurve.upgradePrice(2, 1, params), 14) -- 13.225
	Testkit.expectEqual(CostCurve.upgradePrice(0, 3, params), 1000)
	for level = 0, 60 do
		for sea = 1, 10 do
			local price = CostCurve.upgradePrice(level, sea, params)
			local exact = CostCurve.upgradeCost(level, sea, params)
			Testkit.expectTrue(price % 1 == 0, `integer at L={level} m={sea}`)
			Testkit.expectTrue(price >= exact * (1 - 1e-9) and price < exact + 1, `ceil at L={level} m={sea}`)
		end
	end
end)

t:test("config.costCurve is a valid upgradeCost parameter set", function()
	local config = require("../src/shared/data/config")
	Testkit.expectEqual(CostCurve.upgradeCost(0, 1, config.costCurve), config.costCurve.c0)
end)

t:test("upgradeCost rejects negative or fractional levels and seas below 1", function()
	Testkit.expectTrue(not pcall(CostCurve.upgradeCost, -1, 1, params))
	Testkit.expectTrue(not pcall(CostCurve.upgradeCost, 1.5, 1, params))
	Testkit.expectTrue(not pcall(CostCurve.upgradeCost, 0, 0, params))
	Testkit.expectTrue(not pcall(CostCurve.upgradeCost, 0, 2.5, params))
end)

t:test("flat cost at level 0 equals baseCost", function()
	Testkit.expectEqual(CostCurve.cost(0, 100, 1.15), 100)
end)

t:test("flat cost at level 10 (disproven flat variant) is ~405", function()
	Testkit.expectClose(CostCurve.cost(10, 100, 1.15), 405, 1)
end)

t:test("flat cost at level 50 (disproven flat variant) is ~108000", function()
	Testkit.expectClose(CostCurve.cost(50, 100, 1.15), 108365, 1000)
end)

t:test("totalCost sums the individual level costs", function()
	local expected = CostCurve.cost(0, 100, 1.15) + CostCurve.cost(1, 100, 1.15) + CostCurve.cost(2, 100, 1.15)
	Testkit.expectClose(CostCurve.totalCost(0, 3, 100, 1.15), expected)
end)

t:test("milestoneMultiplier is 1 below the first interval", function()
	Testkit.expectEqual(CostCurve.milestoneMultiplier(24, 25, 2), 1)
end)

t:test("milestoneMultiplier doubles at level 25", function()
	Testkit.expectEqual(CostCurve.milestoneMultiplier(25, 25, 2), 2)
end)

t:test("milestoneMultiplier quadruples at level 50", function()
	Testkit.expectEqual(CostCurve.milestoneMultiplier(50, 25, 2), 4)
end)

t:test("time at level 10 is twice as fast as base", function()
	Testkit.expectClose(CostCurve.time(100, 10, 0.1), 50)
end)

t:test("time at level 40 is five times as fast as base", function()
	Testkit.expectClose(CostCurve.time(100, 40, 0.1), 20)
end)

t:test("time never reaches zero", function()
	Testkit.expectTrue(CostCurve.time(100, 1000000, 0.1) > 0)
end)

t:test("smoothMilestoneMultiplier doubles every `interval` levels, same as the stepwise version", function()
	Testkit.expectClose(CostCurve.smoothMilestoneMultiplier(0, 25, 2), 1)
	Testkit.expectClose(CostCurve.smoothMilestoneMultiplier(25, 25, 2), 2)
	Testkit.expectClose(CostCurve.smoothMilestoneMultiplier(50, 25, 2), 4)
end)

t:test("smoothMilestoneMultiplier grows strictly between milestones (unlike the stepwise version)", function()
	local previous = CostCurve.smoothMilestoneMultiplier(0, 25, 2)
	for level = 1, 24 do
		local current = CostCurve.smoothMilestoneMultiplier(level, 25, 2)
		Testkit.expectTrue(current > previous, `level {level}`)
		previous = current
	end
end)

return t
