local Testkit = require("./testkit")
local Market = require("../src/shared/logic/Market")

local t = Testkit.new("Market")

t:test("price at empty supply equals base", function()
	Testkit.expectEqual(Market.price(0, 10, 500), 10)
end)

t:test("price falls as supply rises", function()
	Testkit.expectClose(Market.price(500, 10, 500), 5)
end)

t:test("decaySupply halves roughly every ~13.5 minutes", function()
	local decayed = Market.decaySupply(1000, 13.5, 0.95)
	Testkit.expectClose(decayed, 500, 5)
end)

t:test("decaySupply with zero minutes is a no-op", function()
	Testkit.expectEqual(Market.decaySupply(250, 0, 0.95), 250)
end)

t:test("revenueForSale matches the design doc worked example", function()
	-- base=10, K=500, q=1000 on an empty market ~= 5500 (design doc example).
	local revenue = Market.revenueForSale(0, 1000, 10, 500)
	Testkit.expectClose(revenue, 5493.06, 1)
end)

t:test("revenueForSale of zero is zero", function()
	Testkit.expectEqual(Market.revenueForSale(0, 0, 10, 500), 0)
end)

t:test("sell returns revenue and the increased supply", function()
	local revenue, newS = Market.sell(0, 1000, 10, 500)
	Testkit.expectClose(revenue, 5493.06, 1)
	Testkit.expectEqual(newS, 1000)
end)

t:test("revenue is additive: one big batch equals the sum of smaller chunks", function()
	local bulk, _ = Market.sell(0, 1000, 10, 500)
	local S = 0
	local incremental = 0
	for _ = 1, 10 do
		local revenue, newS = Market.sell(S, 100, 10, 500)
		incremental += revenue
		S = newS
	end
	Testkit.expectClose(bulk, incremental, 1e-6)
end)

return t
