local Testkit = require("./testkit")
local Warehouse = require("../src/shared/logic/Warehouse")
local Market = require("../src/shared/logic/Market")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local config = require("../src/shared/data/config")

local t = Testkit.new("Warehouse")

local NOW = 1_800_000_000
local K = config.market.K
local BOOST = config.ftue.boost

local function withStock(resourceId: string, units: number, gold: number?, rainbow: number?)
	local data = ProfileSchema.template()
	data.warehouse[resourceId] = { units = units, goldUnits = gold or 0, rainbowUnits = rainbow or 0 }
	return data
end

local function integral(S: number, q: number, base: number): number
	return Market.revenueForSale(S, q, base, K) :: number
end

t:test("selling all fish pays the market integral times ftueBoost, in whole coins", function()
	local data = withStock("fish", 28)
	local ok, result = Warehouse.sell(data, 0, "fish", "all", NOW, config)
	Testkit.expectTrue(ok, tostring(result))
	local expected = integral(0, 28, 1) * BOOST
	Testkit.expectEqual(result.coins, math.floor(expected))
	Testkit.expectClose(data.coinRemainder, expected - math.floor(expected), 1e-9)
	Testkit.expectEqual(data.coins, result.coins)
	Testkit.expectEqual(data.totalEarned, result.coins)
	Testkit.expectEqual(result.newS, 28)
	Testkit.expectEqual(Warehouse.stock(data, "fish"), 0)
	Testkit.expectEqual(data.stats.sales, 1)
end)

t:test("selling in parts pays the same coins and remainder as selling at once", function()
	local whole = withStock("fish", 150)
	Warehouse.sell(whole, 0, "fish", "all", NOW, config)
	local parts = withStock("fish", 150)
	local S = 0
	for _, q in { 40, 60, 50 } do
		local ok, result = Warehouse.sell(parts, S, "fish", q, NOW, config)
		Testkit.expectTrue(ok)
		S = result.newS
	end
	Testkit.expectEqual(parts.coins, whole.coins)
	Testkit.expectClose(parts.coinRemainder, whole.coinRemainder, 1e-6)
end)

t:test("golden units sell at x5 and rainbow at x20 of the integral", function()
	local data = withStock("fish", 10, 10, 10)
	data.flags.ftueBoostEnded = true
	local ok, result = Warehouse.sell(data, 0, "fish", "all", NOW, config)
	Testkit.expectTrue(ok)
	local expected = integral(0, 10, 1) + integral(10, 10, 1) * 5 + integral(20, 10, 1) * 20
	Testkit.expectClose(result.revenue, expected, 1e-9)
end)

t:test("a partial sale takes plain units first", function()
	local data = withStock("fish", 5, 5)
	Warehouse.sell(data, 0, "fish", 7, NOW, config)
	Testkit.expectEqual(data.warehouse.fish.units, 0)
	Testkit.expectEqual(data.warehouse.fish.goldUnits, 3)
end)

t:test("ftueBoost applies to fish only and ends with the first sale of sea-2 cargo", function()
	local data = withStock("fish", 50)
	data.warehouse.banana = { units = 50, goldUnits = 0, rainbowUnits = 0 }
	local _, bananas = Warehouse.sell(data, 0, "banana", "all", NOW, config)
	Testkit.expectClose(bananas.revenue, integral(0, 50, 5), 1e-9, "bananas are never boosted")
	Testkit.expectTrue(data.flags.ftueBoostEnded)
	local _, fish = Warehouse.sell(data, 0, "fish", "all", NOW, config)
	Testkit.expectClose(fish.revenue, integral(0, 50, 1), 1e-9, "fish after the boost ended")
end)

t:test("fish brought before the gate still sells boosted after it", function()
	local data = withStock("fish", 50)
	data.seaUnlocked = 2
	local _, fish = Warehouse.sell(data, 0, "fish", "all", NOW, config)
	Testkit.expectClose(fish.revenue, integral(0, 50, 1) * BOOST, 1e-9)
	Testkit.expectTrue(not data.flags.ftueBoostEnded)
end)

t:test("the coins boost multiplies a sale while it lasts", function()
	local data = withStock("banana", 20)
	data.boosts.coins = { mult = 2, expiresAt = NOW + 60 }
	local _, active = Warehouse.sell(data, 0, "banana", "all", NOW, config)
	Testkit.expectClose(active.revenue, integral(0, 20, 5) * 2, 1e-9)
	data.warehouse.banana.units = 20
	local _, expired = Warehouse.sell(data, 0, "banana", "all", NOW + 61, config)
	Testkit.expectClose(expired.revenue, integral(0, 20, 5), 1e-9)
end)

t:test("the coins boost and ftueBoost multiply each other on fish", function()
	local data = withStock("fish", 28)
	data.boosts.coins = { mult = 2, expiresAt = NOW + 60 }
	local _, result = Warehouse.sell(data, 0, "fish", "all", NOW, config)
	local expected = integral(0, 28, 1) * BOOST * 2
	Testkit.expectClose(result.revenue, expected, 1e-9)
	Testkit.expectEqual(result.coins, math.floor(expected))
end)

t:test("garbage amounts and unknown resources are invalid and change nothing", function()
	for _, bad in { 0, -1, 1.5, 0 / 0, math.huge, "ALL" } :: { any } do
		local data = withStock("fish", 10)
		local ok, _, invalid = Warehouse.sell(data, 0, "fish", bad, NOW, config)
		Testkit.expectEqual(ok, false, `amount {tostring(bad)}`)
		Testkit.expectTrue(invalid == true)
		Testkit.expectEqual(Warehouse.stock(data, "fish"), 10)
		Testkit.expectEqual(data.coins, 0)
	end
	local data = withStock("fish", 10)
	local ok, reason, invalid = Warehouse.sell(data, 0, "gold_bars", "all", NOW, config)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "unknown_resource")
	Testkit.expectTrue(invalid == true)
end)

t:test("selling more than held or from an empty warehouse is a game refusal", function()
	local data = withStock("fish", 10)
	local ok, reason, invalid = Warehouse.sell(data, 0, "fish", 11, NOW, config)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "not_enough_stock")
	Testkit.expectTrue(not invalid)
	local empty = ProfileSchema.template()
	local ok2, reason2 = Warehouse.sell(empty, 0, "fish", "all", NOW, config)
	Testkit.expectEqual(ok2, false)
	Testkit.expectEqual(reason2, "nothing_to_sell")
end)

t:test("firstSaleDue: nothing before the first unload, the stock after it, never after a sale", function()
	local data = ProfileSchema.template()
	Testkit.expectEqual(Warehouse.firstSaleDue(data, config), nil, "empty warehouse before any claim")
	data.warehouse.fish = { units = 28, goldUnits = 0, rainbowUnits = 0 }
	Testkit.expectEqual(Warehouse.firstSaleDue(data, config), "fish", "first unload, nothing sold yet")
	Warehouse.sell(data, 0, "fish", "all", NOW, config)
	Testkit.expectEqual(data.stats.sales, 1)
	data.warehouse.fish.units = 28
	Testkit.expectEqual(Warehouse.firstSaleDue(data, config), nil, "after a sale the player sells")
end)

t:test("a player who left 2 s after the first unload gets exactly one first sale on join", function()
	local data = ProfileSchema.template()
	data.warehouse.fish = { units = 28, goldUnits = 0, rainbowUnits = 0 }
	-- The 5-second timer never fired; the profile was saved like this.
	local _, joined = ProfileSchema.migrate(ProfileSchema.deepCopy(data))
	local due = Warehouse.firstSaleDue(joined, config)
	Testkit.expectEqual(due, "fish")
	Testkit.expectTrue((Warehouse.sell(joined, 0, due :: string, "all", NOW, config)))
	Testkit.expectEqual(joined.stats.sales, 1)
	local _, again = ProfileSchema.migrate(ProfileSchema.deepCopy(joined))
	Testkit.expectEqual(Warehouse.firstSaleDue(again, config), nil, "a second join sells nothing")
end)

-- Own fish market (sea 1 has marketScope "player", owner 2026-11-07).

t:test("fish sells on the player's own market and banana on the server's", function()
	Testkit.expectEqual(Warehouse.marketScope("fish", config), "player")
	Testkit.expectEqual(Warehouse.marketScope("banana", config), "server")
	Testkit.expectEqual(Warehouse.marketScope("gold_bars", config), nil)
	-- The owner's rule for every sea: sea 1 own, seas 2-10 shared.
	for seaId, sea in config.seas do
		Testkit.expectEqual(sea.marketScope, if seaId == 1 then "player" else "server", `sea {seaId}`)
	end
end)

t:test("one player's fish sale changes neither the S nor the revenue of another", function()
	local a, b = withStock("fish", 28), withStock("fish", 28)
	local okA, first = Warehouse.sellOnMarket(a, 0, "fish", "all", NOW, config)
	Testkit.expectTrue(okA, tostring(first))
	Testkit.expectEqual(first.newServerS, nil, "an own market leaves nothing for the server")
	Testkit.expectEqual(a.market.fish.S, 28)
	Testkit.expectEqual(b.market.fish, nil)
	local okB, second = Warehouse.sellOnMarket(b, 0, "fish", "all", NOW, config)
	Testkit.expectTrue(okB, tostring(second))
	Testkit.expectClose(second.revenue, first.revenue, 1e-9)
	Testkit.expectClose(second.revenue, integral(0, 28, 1) * BOOST, 1e-9)
end)

t:test("the player's own frequent sale lowers their own price", function()
	local q = 28
	local data = withStock("fish", q)
	Warehouse.sellOnMarket(data, 0, "fish", "all", NOW, config)
	data.warehouse.fish.units = q
	local ok, second = Warehouse.sellOnMarket(data, 0, "fish", "all", NOW, config)
	Testkit.expectTrue(ok, tostring(second))
	-- base 1: the second batch pays K ln((K + 2q) / (K + q)), boosted.
	Testkit.expectClose(second.revenue, K * math.log((K + 2 * q) / (K + q)) * BOOST, 1e-9)
	Testkit.expectEqual(data.market.fish.S, 2 * q)
end)

t:test("banana sells on the server's S and leaves the profile market alone", function()
	local data = withStock("banana", 40)
	data.flags.ftueBoostEnded = true
	local ok, result = Warehouse.sellOnMarket(data, 300, "banana", "all", NOW, config)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectEqual(result.newServerS, 340)
	Testkit.expectClose(result.revenue, integral(300, 40, config.seas[2].baseValue), 1e-9)
	Testkit.expectEqual(next(data.market), nil)
end)

t:test("own S decays 5% a minute by os.time() and never grows when clocks disagree", function()
	local data = ProfileSchema.template()
	data.market.fish = { S = 1000, at = NOW }
	Testkit.expectClose(Warehouse.ownSupply(data, "fish", NOW + 600, config), 1000 * 0.95 ^ 10, 1e-9)
	data.market.fish = { S = 1000, at = NOW + 5 }
	Testkit.expectEqual(Warehouse.ownSupply(data, "fish", NOW, config), 1000)
	Testkit.expectEqual(Warehouse.ownSupply(data, "banana", NOW, config), 0)
end)

t:test("own fish S survives a rejoin on another server", function()
	local data = withStock("fish", 28)
	Warehouse.sellOnMarket(data, 0, "fish", "all", NOW, config)
	-- Another server: a fresh MarketService, the saved profile loaded again.
	local ok, loaded = ProfileSchema.migrate(ProfileSchema.deepCopy(data))
	Testkit.expectTrue(ok, tostring(loaded))
	loaded.warehouse.fish.units = 28
	local sold, result = Warehouse.sellOnMarket(loaded, 0, "fish", "all", NOW + 60, config)
	Testkit.expectTrue(sold, tostring(result))
	Testkit.expectClose(result.revenue, integral(28 * 0.95, 28, 1) * BOOST, 1e-9)
end)

t:test("on the own market selling in parts pays the same as selling at once", function()
	local whole = withStock("fish", 150)
	whole.market.fish = { S = 400, at = NOW }
	Warehouse.sellOnMarket(whole, 0, "fish", "all", NOW + 120, config)
	local parts = withStock("fish", 150)
	parts.market.fish = { S = 400, at = NOW }
	for _, q in { 50, 50, 50 } do
		Warehouse.sellOnMarket(parts, 0, "fish", q, NOW + 120, config)
	end
	Testkit.expectEqual(parts.coins, whole.coins)
	Testkit.expectClose(parts.coinRemainder, whole.coinRemainder, 1e-6)
	Testkit.expectClose(parts.market.fish.S, whole.market.fish.S, 1e-9)
end)

t:test("a refused sale on the own market writes no market entry", function()
	for _, bad in { 0, -1, 1.5, 0 / 0, math.huge, "ALL" } :: { any } do
		local data = withStock("fish", 10)
		local ok, _, invalid = Warehouse.sellOnMarket(data, 0, "fish", bad, NOW, config)
		Testkit.expectEqual(ok, false, `amount {tostring(bad)}`)
		Testkit.expectTrue(invalid == true)
		Testkit.expectEqual(data.market.fish, nil)
	end
	local empty = ProfileSchema.template()
	local ok, reason = Warehouse.sellOnMarket(empty, 0, "fish", "all", NOW, config)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "nothing_to_sell")
	Testkit.expectEqual(empty.market.fish, nil)
end)

return t
