local Testkit = require("./testkit")
local Shipyard = require("../src/shared/logic/Shipyard")
local Ships = require("../src/shared/logic/Ships")
local Slots = require("../src/shared/logic/Slots")
local CostCurve = require("../src/shared/logic/CostCurve")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local config = require("../src/shared/data/config")
local items = require("../src/shared/data/items")

local t = Testkit.new("Shipyard")

local T0 = 1_800_000_000
local BOARD_PRICE = config.shipyard.goods.plank_pine.price
local calmRng = {
	NextNumber = function(_self)
		return 0.5
	end,
}

local function rich(coins: number?)
	local data = ProfileSchema.template()
	data.coins = coins or 1_000_000
	return data
end

local function addBoat(data, shipId: string)
	data.ships[shipId] = { class = "boat", equipped = {}, crew = {} }
end

t:test("boat slots: one hull, one mast, one sail, two cannons, two crew", function()
	local ids = Slots.ids("boat", config)
	Testkit.expectEqual(table.concat(ids, ","), "cannon_1,cannon_2,crew_1,crew_2,mast_1,plank_1,sail_1")
	Testkit.expectEqual(Slots.kindOf("boat", "plank_1", config), "plank")
	Testkit.expectEqual(Slots.kindOf("boat", "cannon_3", config), nil)
	Testkit.expectEqual(Slots.kindOf("boat", "plank", config), nil)
end)

t:test("a bought board goes into ship 1's empty hull slot and is paid for", function()
	local data = rich(500)
	local ok, result = Shipyard.buyGoods(data, "plank_pine", config, items)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectEqual(result.shipId, "ship_1")
	Testkit.expectEqual(data.ships.ship_1.equipped.plank_1.id, "plank_pine")
	Testkit.expectEqual(data.ships.ship_1.equipped.plank_1.variant, "normal")
	Testkit.expectEqual(data.coins, 500 - BOARD_PRICE)
	Testkit.expectEqual(data.shipyard.boardsBought, 1)
	Testkit.expectTrue(data.catalog.plank_pine.normal)
end)

t:test("the next voyage after buying a board carries +25%", function()
	local data = rich()
	local _, before = Ships.send(data, "ship_1", T0, calmRng, config, items)
	Ships.claim(data, "ship_1", T0 + 20, config)
	Shipyard.buyGoods(data, "plank_pine", config, items)
	local _, after = Ships.send(data, "ship_1", T0 + 20, calmRng, config, items)
	local base = config.economy.shipUnitsPerMinute * config.seas[1].voyageSeconds / 60
	Testkit.expectEqual(before.cargo, math.floor(base))
	Testkit.expectEqual(after.cargo, math.floor(base * (1 + items.plank_pine.power) + 1e-9))
end)

t:test("no board without coins, without an empty hull, or past the fleet's hull count", function()
	local poor = rich(BOARD_PRICE - 1)
	local ok, reason, invalid = Shipyard.buyGoods(poor, "plank_pine", config, items)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "not_enough_coins")
	Testkit.expectTrue(not invalid)

	local data = rich()
	Shipyard.buyGoods(data, "plank_pine", config, items)
	local ok2, reason2, invalid2 = Shipyard.buyGoods(data, "plank_pine", config, items)
	Testkit.expectEqual(ok2, false)
	Testkit.expectEqual(reason2, "board_limit")
	Testkit.expectTrue(not invalid2, "a limit refusal is a game refusal, no strike")
end)

t:test("emptying a hull slot does not reopen the shop: the limit counts purchases", function()
	local data = rich()
	Shipyard.buyGoods(data, "plank_pine", config, items)
	data.ships.ship_1.equipped.plank_1 = nil -- any future unequip/sell
	local coins = data.coins
	local ok, reason = Shipyard.buyGoods(data, "plank_pine", config, items)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "board_limit")
	Testkit.expectEqual(data.coins, coins)
	Testkit.expectEqual(data.shipyard.boardsBought, 1)
end)

t:test("with two boats, two boards can be bought; the second goes to boat 2", function()
	local data = rich()
	addBoat(data, "ship_2")
	Shipyard.buyGoods(data, "plank_pine", config, items)
	local ok, result = Shipyard.buyGoods(data, "plank_pine", config, items)
	Testkit.expectTrue(ok)
	Testkit.expectEqual(result.shipId, "ship_2")
	Testkit.expectEqual(Shipyard.buyGoods(data, "plank_pine", config, items), false)
end)

t:test("unknown goods are invalid", function()
	local data = rich()
	local ok, reason, invalid = Shipyard.buyGoods(data, "plank_oak", config, items)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "unknown_goods")
	Testkit.expectTrue(invalid == true)
end)

t:test("levels are locked until sea 2; asking earlier is invalid", function()
	local data = rich()
	local ok, reason, invalid = Shipyard.upgrade(data, "ship_1", "cargo", config)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "upgrades_locked")
	Testkit.expectTrue(invalid == true)
	Testkit.expectEqual(data.upgrades.boat.cargo, 0)
end)

t:test("a level is priced by CostCurve at the furthest open sea, not the ship's class", function()
	for _, sea in { 2, 3 } do
		local data = rich()
		data.seaUnlocked = sea
		local expected = CostCurve.upgradePrice(0, sea, config.costCurve)
		local ok, result = Shipyard.upgrade(data, "ship_1", "speed", config)
		Testkit.expectTrue(ok)
		Testkit.expectEqual(result.price, expected)
		Testkit.expectEqual(data.coins, 1_000_000 - expected)
		Testkit.expectEqual(data.upgrades.boat.speed, 1)
	end
end)

t:test("a level bought through one boat applies to every boat of the class", function()
	local data = rich()
	data.seaUnlocked = 2
	addBoat(data, "ship_2")
	Shipyard.upgrade(data, "ship_2", "cargo", config)
	local _, a = Ships.send(data, "ship_1", T0, calmRng, config, items)
	local _, b = Ships.send(data, "ship_2", T0, calmRng, config, items)
	Testkit.expectEqual(a.cargo, b.cargo)
	Testkit.expectEqual(data.upgrades.boat.cargo, 1)
end)

t:test("speed levels from the shipyard leave cargo alone and divide the voyage by (1 + 0.1 L)", function()
	local data = rich()
	data.seaUnlocked = 2
	local base = config.economy.shipUnitsPerMinute * config.seas[2].voyageSeconds / 60
	for level = 1, 12 do
		Shipyard.upgrade(data, "ship_1", "speed", config)
		local _, sent = Ships.send(data, "ship_1", T0, calmRng, config, items)
		Testkit.expectEqual(sent.cargo, math.floor(base), `cargo at L={level}`)
		Testkit.expectClose(sent.duration, config.seas[2].voyageSeconds / (1 + 0.1 * level), 1e-9)
		data.ships.ship_1.voyage = nil
	end
end)

t:test("garbage ship ids and tracks are invalid; too few coins is a plain refusal", function()
	local data = rich()
	data.seaUnlocked = 2
	Testkit.expectEqual(select(3, Shipyard.upgrade(data, "ship_7", "cargo", config)), true)
	Testkit.expectEqual(select(3, Shipyard.upgrade(data, "ship_1", "luck", config)), true)
	data.coins = 0
	local ok, reason, invalid = Shipyard.upgrade(data, "ship_1", "cargo", config)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "not_enough_coins")
	Testkit.expectTrue(not invalid)
end)

return t
