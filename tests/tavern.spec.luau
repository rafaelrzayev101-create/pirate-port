-- The tavern (stage 3 plan, reading 10; commit 5.4): a window's three
-- offers, rolled once, new the next window; a bought offer gone; the
-- window named by the buyer; prices in minutes of a sea's income.
local Testkit = require("./testkit")
local Economy = require("../src/shared/logic/Economy")
local Items = require("../src/shared/logic/Items")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local Tavern = require("../src/shared/logic/Tavern")
local config = require("../src/shared/data/config")
local items = require("../src/shared/data/items")

local t = Testkit.new("Tavern")

local T0 = 1_800_000_000

local function seeded(seed: number): any
	local state = seed
	return {
		NextNumber = function(_self)
			state = (1103515245 * state + 12345) % 2147483648
			return state / 2147483648
		end,
	}
end

local function seaFour(coins: number)
	local data = ProfileSchema.template()
	data.seaUnlocked = 4
	data.coins = coins
	return data
end

t:test("prices: minutes of the furthest sea's reference income, rounded like an egg's", function()
	-- A common captain in sea 4: 0.065 x 41 662.5 = 2 708.06 -> 2 708.
	Testkit.expectClose(Economy.incomePerMinute(4, config), 41662.5, 1e-9)
	Testkit.expectEqual(Tavern.price("captain_s4_common", seaFour(0), config, items), 2708)
	Testkit.expectEqual(Tavern.price("captain_s4_epic", seaFour(0), config, items), 52911)
	-- Rolled in sea 4, bought after gate 5 in the same window: sea 5's
	-- price, 0.065 x 208 312.5 = 13 540.31 -> 13 540.
	local data = seaFour(1e6)
	Tavern.refresh(data, T0, seeded(1), config)
	data.seaUnlocked = 5
	local slot = nil
	for index, offer in data.tavern.offers do
		if items[offer.itemId].rarity == "common" and slot == nil then
			slot = index
		end
	end
	assert(slot ~= nil, "seed 1 rolls a common captain")
	local ok, result = Tavern.buy(data, data.tavern.window, slot, T0, config, items)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectEqual(result.price, 13540)
	Testkit.expectEqual(data.coins, 1e6 - 13540)
end)

t:test(
	"an offer costs more than it sells for: 52 911 vs 27 775 (sea 4 epic), 338 508 vs 173 594 (sea 7 common)",
	function()
		Testkit.expectEqual(math.floor(Items.sellValue("captain_s4_epic", "normal", config, items)), 27775)
		local seven = seaFour(0)
		seven.seaUnlocked = 7
		Testkit.expectEqual(Tavern.price("captain_s7_common", seven, config, items), 338508)
		Testkit.expectClose(Items.sellValue("captain_s7_common", "normal", config, items), 173593.75, 1e-6)
	end
)

t:test("the rarity shares: the basic egg's among common to epic, 65.3 / 24.1 / 8.0 / 2.5%", function()
	local shares = Tavern.shares(config)
	Testkit.expectClose(shares.common, 0.6533, 1e-4)
	Testkit.expectClose(shares.uncommon, 0.2412, 1e-4)
	Testkit.expectClose(shares.rare, 0.0804, 1e-4)
	Testkit.expectClose(shares.epic, 0.0251, 1e-4)
end)

t:test("a clock a few seconds behind: no window rolled again, the profile's window still sold, no strike", function()
	local data = seaFour(1e7)
	local next = (Tavern.window(T0, config) + 1) * config.tavern.refreshSeconds
	Tavern.refresh(data, next + 2, seeded(7), config)
	local window = data.tavern.window
	local first = data.tavern.offers[1].itemId
	local ok = Tavern.buy(data, window, 1, next + 3, config, items)
	Testkit.expectTrue(ok)
	-- Another server, 5 s behind: still the window before by its clock.
	Testkit.expectEqual(Tavern.refresh(data, next - 3, seeded(8), config), false)
	Testkit.expectEqual(data.tavern.window, window)
	Testkit.expectEqual(data.tavern.offers[1].itemId, first)
	Testkit.expectEqual(data.tavern.offers[1].bought, true, "the bought offer stays bought")
	local again, why = Tavern.buy(data, window, 1, next - 3, config, items)
	Testkit.expectEqual(again, false)
	Testkit.expectEqual(why, "offer_bought")
	local second, secondWhy, secondBad = Tavern.buy(data, window, 2, next - 3, config, items)
	Testkit.expectTrue(second, tostring(secondWhy))
	Testkit.expectEqual(secondBad, nil)
	-- Past the profile's window by that clock too: forged.
	local future, futureWhy, futureBad = Tavern.buy(data, window + 1, 3, next - 3, config, items)
	Testkit.expectEqual(future, false)
	Testkit.expectEqual(futureWhy, "future_window")
	Testkit.expectEqual(futureBad, true)
end)

t:test("closed before gate 4; three offers a window, the same on a second look, new the next window", function()
	local data = seaFour(0)
	data.seaUnlocked = 3
	Testkit.expectEqual(Tavern.refresh(data, T0, seeded(1), config), false)
	Testkit.expectEqual(#data.tavern.offers, 0)
	local ok, reason, invalid = Tavern.buy(data, Tavern.window(T0, config), 1, T0, config, items)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "tavern_closed")
	Testkit.expectEqual(invalid, true)
	data.seaUnlocked = 4
	Testkit.expectTrue(Tavern.refresh(data, T0, seeded(1), config))
	Testkit.expectEqual(#data.tavern.offers, 3)
	local first = table.clone(data.tavern.offers)
	Testkit.expectEqual(Tavern.refresh(data, T0 + 60, seeded(2), config), false, "the same window")
	for slot = 1, 3 do
		Testkit.expectEqual(data.tavern.offers[slot].itemId, first[slot].itemId)
		Testkit.expectTrue(string.match(first[slot].itemId, "^captain_s4_") ~= nil)
	end
	Testkit.expectTrue(Tavern.refresh(data, T0 + config.tavern.refreshSeconds, seeded(3), config), "the next window")
	Testkit.expectEqual(data.tavern.window, Tavern.window(T0 + config.tavern.refreshSeconds, config))
end)

t:test("buying: the captain to the hold, paid once; bought again, a past window, a future one, a bad slot", function()
	local data = seaFour(1e7)
	Tavern.refresh(data, T0, seeded(5), config)
	local window = data.tavern.window
	local itemId = data.tavern.offers[2].itemId
	local price = Tavern.price(itemId, data, config, items)
	local ok, result = Tavern.buy(data, window, 2, T0, config, items)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectEqual(result.price, price)
	Testkit.expectEqual(data.coins, 1e7 - price)
	Testkit.expectEqual(Items.count(data, itemId, "normal"), 1)
	Testkit.expectEqual(data.catalog[itemId].normal, true)
	local again, why = Tavern.buy(data, window, 2, T0, config, items)
	Testkit.expectEqual(again, false)
	Testkit.expectEqual(why, "offer_bought")
	local past, pastWhy, pastBad = Tavern.buy(data, window - 1, 1, T0, config, items)
	Testkit.expectEqual(past, false)
	Testkit.expectEqual(pastWhy, "offer_expired")
	Testkit.expectEqual(pastBad, nil)
	local future, futureWhy, futureBad = Tavern.buy(data, window + 1, 1, T0, config, items)
	Testkit.expectEqual(future, false)
	Testkit.expectEqual(futureWhy, "future_window")
	Testkit.expectEqual(futureBad, true)
	local bad, badWhy, badStrike = Tavern.buy(data, window, 4, T0, config, items)
	Testkit.expectEqual(bad, false)
	Testkit.expectEqual(badWhy, "no_offer")
	Testkit.expectEqual(badStrike, true)
	-- The window turned between showing and pressing: no other captain.
	local turned, turnedWhy = Tavern.buy(data, window, 1, T0 + config.tavern.refreshSeconds, config, items)
	Testkit.expectEqual(turned, false)
	Testkit.expectEqual(turnedWhy, "offer_expired")
	local poor = seaFour(0)
	Tavern.refresh(poor, T0, seeded(5), config)
	local broke, brokeWhy, brokeBad = Tavern.buy(poor, poor.tavern.window, 1, T0, config, items)
	Testkit.expectEqual(broke, false)
	Testkit.expectEqual(brokeWhy, "not_enough_coins")
	Testkit.expectEqual(brokeBad, nil)
end)

t:test("10 000 windows: rarities common to epic only, at the basic egg's shares among them within 4 sigma", function()
	local data = seaFour(0)
	local rng = seeded(11)
	local counts = { common = 0, uncommon = 0, rare = 0, epic = 0 }
	local total = 0
	for index = 1, 10000 do
		Tavern.refresh(data, T0 + index * config.tavern.refreshSeconds, rng, config)
		for _, offer in data.tavern.offers do
			local rarity = items[offer.itemId].rarity
			Testkit.expectTrue(counts[rarity] ~= nil, rarity)
			counts[rarity] += 1
			total += 1
		end
	end
	for rarity, share in Tavern.shares(config) do
		local sigma = math.sqrt(total * share * (1 - share))
		Testkit.expectTrue(
			math.abs(counts[rarity] - total * share) <= 4 * sigma,
			`{rarity}: {counts[rarity]} of {total}`
		)
	end
end)

return t
