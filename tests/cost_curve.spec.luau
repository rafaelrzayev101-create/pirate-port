local Testkit = require("./testkit")
local CostCurve = require("../src/shared/logic/CostCurve")

local t = Testkit.new("CostCurve")

t:test("cost at level 0 equals baseCost", function()
	Testkit.expectEqual(CostCurve.cost(0, 100, 1.15), 100)
end)

t:test("cost at level 10 matches the design doc (~405)", function()
	Testkit.expectClose(CostCurve.cost(10, 100, 1.15), 405, 1)
end)

t:test("cost at level 50 matches the design doc (~108000)", function()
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
