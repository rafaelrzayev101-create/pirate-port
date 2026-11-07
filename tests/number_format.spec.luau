local Testkit = require("./testkit")
local NumberFormat = require("../src/shared/logic/NumberFormat")

local t = Testkit.new("NumberFormat")
local short = NumberFormat.short

t:test("numbers below 1000 are shown whole", function()
	Testkit.expectEqual(short(0), "0")
	Testkit.expectEqual(short(57), "57")
	Testkit.expectEqual(short(999), "999")
	Testkit.expectEqual(short(999.9), "999")
end)

t:test("suffixes K, M, B, T, Qa", function()
	Testkit.expectEqual(short(1000), "1K")
	Testkit.expectEqual(short(1500), "1.5K")
	Testkit.expectEqual(short(12345), "12.3K")
	Testkit.expectEqual(short(123456), "123K")
	Testkit.expectEqual(short(1e6), "1M")
	Testkit.expectEqual(short(2.5e9), "2.5B")
	Testkit.expectEqual(short(1e12), "1T")
	Testkit.expectEqual(short(1e13), "10T")
	Testkit.expectEqual(short(2.5e15), "2.5Qa")
end)

t:test("rounds down, never up to the next unit", function()
	Testkit.expectEqual(short(999999), "999K")
	Testkit.expectEqual(short(1999), "1.99K")
	Testkit.expectEqual(short(10050), "10K")
end)

t:test("negative numbers and NaN", function()
	Testkit.expectEqual(short(-1500), "-1.5K")
	Testkit.expectEqual(short(0 / 0), "0")
end)

t:test("clock shows whole seconds as M:SS", function()
	Testkit.expectEqual(NumberFormat.clock(0), "0:00")
	Testkit.expectEqual(NumberFormat.clock(181.9), "3:01")
	Testkit.expectEqual(NumberFormat.clock(539), "8:59")
	Testkit.expectEqual(NumberFormat.clock(3600), "60:00")
	Testkit.expectEqual(NumberFormat.clock(-5), "0:00")
end)

return t
