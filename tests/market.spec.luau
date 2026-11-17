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

-- SPEC_SYSTEMS §11 invariant 4: selling whole vs. in parts must pay out the
-- same coins + remainder, within 1e-6 of the underlying revenue.
t:test("sellForCoins: whole sale and split sale pay the same coins + remainder", function()
	local base, K = 10, 500
	local bulkCoins, bulkRemainder = Market.sellForCoins(0, 1000, base, K, 0)

	local partS, partRemainder, partCoinsTotal = 0, 0, 0
	for _ = 1, 10 do
		local coins, newRemainder, newS = Market.sellForCoins(partS, 100, base, K, partRemainder)
		partCoinsTotal += coins
		partRemainder = newRemainder
		partS = newS
	end

	Testkit.expectClose(bulkCoins + bulkRemainder, partCoinsTotal + partRemainder, 1e-6)
end)

t:test("sellForCoins rejects invalid q without touching remainder or S", function()
	local coins, remainder, newS = Market.sellForCoins(50, -1, 10, 500, 0.37)
	Testkit.expectEqual(coins, nil)
	Testkit.expectEqual(remainder, 0.37)
	Testkit.expectEqual(newS, 50)
end)

-- SPEC_SYSTEMS §11 invariant 6: money stays integer and non-negative after
-- any sequence of operations, including garbage arguments (0, negative,
-- fractional, NaN, math.huge).
t:test("property: coins stay integer and non-negative across a sequence with garbage q", function()
	local garbage = { -5, 0, 0.3, 0 / 0, math.huge, -math.huge }
	local S, remainder, totalCoins = 0, 0, 0
	for i = 1, 500 do
		local q = if i % 7 == 0 then garbage[(i % #garbage) + 1] else (i % 50) + 1
		local coins, newRemainder, newS = Market.sellForCoins(S, q, 10, 500, remainder)
		if coins == nil then
			Testkit.expectEqual(newRemainder, remainder, `i={i} q={q}`)
			Testkit.expectEqual(newS, S, `i={i} q={q}`)
		else
			Testkit.expectEqual(coins, math.floor(coins), `i={i} q={q}`)
			Testkit.expectTrue(coins >= 0, `i={i} q={q}`)
			Testkit.expectTrue(newRemainder >= 0 and newRemainder < 1, `i={i} q={q}`)
			totalCoins += coins
			remainder = newRemainder
			S = newS
		end
	end
	Testkit.expectTrue(totalCoins >= 0)
	Testkit.expectEqual(totalCoins, math.floor(totalCoins))
end)

t:test("trend: the arrow against the price a minute ago, a 1% dead zone (stage 4, M1)", function()
	local dz = config.market.trendDeadZone
	Testkit.expectEqual(dz, 0.01)
	Testkit.expectEqual(Market.trend(4.80, 5.00, dz), "down")
	Testkit.expectEqual(Market.trend(5.05, 5.00, dz), "up")
	Testkit.expectEqual(Market.trend(5.04, 5.00, dz), "flat")
	Testkit.expectEqual(Market.trend(4.96, 5.00, dz), "flat")
	Testkit.expectEqual(Market.trend(5.00, 5.00, dz), "flat")
	-- Exactly at the dead zone counts.
	Testkit.expectEqual(Market.trend(1.01, 1, dz), "up")
	Testkit.expectEqual(Market.trend(0.99, 1, dz), "down")
	-- A bad old or new price: no arrow.
	for _, bad in { 0, -1, 0 / 0, math.huge } do
		Testkit.expectEqual(Market.trend(5, bad, dz), "flat", `before {bad}`)
		Testkit.expectEqual(Market.trend(bad, 5, dz), if bad == 0 then "down" else "flat", `now {bad}`)
	end
end)

t:test("trend: decay alone on a quiet market leaves no arrow; at S = 0.25 K it shows up", function()
	local K, base, decay = config.market.K, 5, config.market.decayPerMinute
	local function minuteLater(S: number): (number, number)
		return Market.price(S, base, K), Market.price(Market.decaySupply(S, 1, decay), base, K)
	end
	-- SPEC_SYSTEMS §7 and the plan's M1: about 12 500 units (0.25 K) is
	-- where a minute's decay first moves the price by 1%.
	local before, now = minuteLater(0.24 * K)
	Testkit.expectEqual(Market.trend(now, before, config.market.trendDeadZone), "flat")
	before, now = minuteLater(0.25 * K)
	Testkit.expectEqual(Market.trend(now, before, config.market.trendDeadZone), "up")
end)

t:test("the price a minute ago: samples every 5 s from t = 0, price = t", function()
	local list = {}
	local function sampleUpTo(untilAt: number)
		local last = if #list > 0 then list[#list].at else -5
		for at = last + 5, untilAt, 5 do
			Market.addSample(list, at, at, 60)
		end
	end
	Testkit.expectEqual(Market.priceBefore(list, 0, 60), nil, "no samples")
	sampleUpTo(30)
	Testkit.expectEqual(Market.priceBefore(list, 30, 60), 0, "a young server: the oldest")
	sampleUpTo(60)
	Testkit.expectEqual(Market.priceBefore(list, 64, 60), 0)
	sampleUpTo(65)
	Testkit.expectEqual(Market.priceBefore(list, 65, 60), 5)
	Testkit.expectEqual(Market.priceBefore(list, 67, 60), 5, "between ticks")
	Testkit.expectEqual(Market.priceBefore(list, 70, 60), 10, "between ticks, a sample turned a minute old")
	sampleUpTo(600)
	Testkit.expectTrue(#list <= 14, `{#list} samples kept`)
	Testkit.expectEqual(Market.priceBefore(list, 600, 60), 540)
end)

return t
