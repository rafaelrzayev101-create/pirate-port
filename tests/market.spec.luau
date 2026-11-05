local Testkit = require("./testkit")
local Market = require("../src/shared/logic/Market")
local Voyage = require("../src/shared/logic/Voyage")
local config = require("../src/shared/data/config")

local t = Testkit.new("Market")

-- SPEC_SYSTEMS §1: K = 50000, base(n) = 5^(n-1) per sea (Voyage's
-- resourceValueMultiplier), not the flat base=10/K=500 toy example from
-- GAME_DESIGN §13 used elsewhere in this file as plain numbers.
t:test("config.market.K matches SPEC_SYSTEMS §1 (50000)", function()
	Testkit.expectEqual(config.market.K, 50000)
end)

t:test("Market.price at S=0 equals Voyage's per-sea base(n) = 5^(n-1)", function()
	for seaIndex = 1, #config.seas do
		local base = Voyage.resourceValueMultiplier(seaIndex, config)
		Testkit.expectEqual(base, 5 ^ (seaIndex - 1), `sea {seaIndex}`)
		Testkit.expectEqual(Market.price(0, base, config.market.K), base, `sea {seaIndex}`)
	end
end)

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

t:test("revenueForSale rejects q = 0 without changing state", function()
	Testkit.expectEqual(Market.revenueForSale(0, 0, 10, 500), nil)
end)

t:test("sell returns revenue and the increased supply", function()
	local revenue, newS = Market.sell(0, 1000, 10, 500)
	Testkit.expectClose(revenue, 5493.06, 1)
	Testkit.expectEqual(newS, 1000)
end)

-- SPEC_SYSTEMS §0/§7, §11 invariant 4: q must be a finite positive integer;
-- anything else is refused and S stays untouched.
t:test("revenueForSale and sell reject invalid q without changing S", function()
	local invalidQs = { -1, 0, 0.5, 0 / 0, math.huge, -math.huge }
	for _, q in invalidQs do
		Testkit.expectEqual(Market.revenueForSale(100, q, 10, 500), nil, `q={q}`)
		local revenue, newS = Market.sell(100, q, 10, 500)
		Testkit.expectEqual(revenue, nil, `q={q}`)
		Testkit.expectEqual(newS, 100, `q={q}`)
	end
end)

t:test("revenue for a batch never exceeds base * q (price only falls as S rises)", function()
	local cases = {
		{ S = 0, q = 1, base = 10, K = 500 },
		{ S = 0, q = 1000, base = 10, K = 500 },
		{ S = 2000, q = 500, base = 10, K = 500 },
		{ S = 0, q = 50000, base = 7, K = 50000 },
	}
	for _, case in cases do
		local revenue = Market.revenueForSale(case.S, case.q, case.base, case.K)
		Testkit.expectTrue(revenue ~= nil and revenue <= case.base * case.q + 1e-9)
	end
end)

t:test("price never increases as S rises", function()
	local previous = Market.price(0, 10, 500)
	for _, S in { 1, 10, 100, 1000, 10000, 100000 } do
		local current = Market.price(S, 10, 500)
		Testkit.expectTrue(current <= previous, `S={S}`)
		previous = current
	end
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
