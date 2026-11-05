local Testkit = require("./testkit")
local Numbers = require("../src/shared/logic/Numbers")

local t = Testkit.new("Numbers")

t:test("accepts positive finite integers", function()
	for _, x in { 1, 2, 100, 1e9 } do
		Testkit.expectTrue(Numbers.isPositiveFiniteInteger(x), tostring(x))
	end
end)

t:test("rejects zero and negative numbers", function()
	for _, x in { 0, -1, -0.5, -math.huge } do
		Testkit.expectEqual(Numbers.isPositiveFiniteInteger(x), false, tostring(x))
	end
end)

t:test("rejects fractional numbers", function()
	Testkit.expectEqual(Numbers.isPositiveFiniteInteger(0.5), false)
	Testkit.expectEqual(Numbers.isPositiveFiniteInteger(1.1), false)
end)

t:test("rejects NaN and math.huge", function()
	Testkit.expectEqual(Numbers.isPositiveFiniteInteger(0 / 0), false)
	Testkit.expectEqual(Numbers.isPositiveFiniteInteger(math.huge), false)
end)

t:test("rejects non-number types", function()
	for _, x in { "1", true, false, {}, print } do
		Testkit.expectEqual(Numbers.isPositiveFiniteInteger(x), false, tostring(x))
	end
	Testkit.expectEqual(Numbers.isPositiveFiniteInteger(nil), false)
end)

return t
