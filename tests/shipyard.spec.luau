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
	Testkit.expectEqual(after.cargo, math.floor(base * (1 + items.plank_pine.value) + 1e-9))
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

-- Rebuilding a ship into the sea's class (stage 3 plan, part 1, decision 4).
local SLOOP_PRICE = config.shipClasses.sloop.price

local function atSea(seaId: number, coins: number)
	local data = rich(coins)
	data.seaUnlocked = seaId
	addBoat(data, "ship_2")
	data.docks = 2
	return data
end

local function classes(data): string
	return `{data.ships.ship_1.class},{data.ships.ship_2.class}`
end

-- Deep equality of two profile copies: a refusal must change nothing.
local function same(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for key, value in a do
		if not same(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

local function expectRefused(data, classId: string, reason: string, strike: boolean, now: number?)
	local before = ProfileSchema.deepCopy(data)
	local ok, why, invalid = Shipyard.rebuild(data, classId, config, now or T0)
	Testkit.expectEqual(ok, false, `{classId}: refused`)
	Testkit.expectEqual(why, reason, `{classId}: reason`)
	Testkit.expectEqual(invalid, if strike then true else nil, `{classId}: strike`)
	Testkit.expectTrue(same(before, data), `{classId}: a refusal changed the profile`)
end

t:test("rebuild: nothing is offered in seas 1-2 and any class there is a strike", function()
	for _, seaId in { 1, 2 } do
		local data = atSea(seaId, 1_000_000)
		Testkit.expectEqual(Shipyard.rebuildOffer(data, config, T0), nil)
		for _, classId in { "sloop", "boat", "brig", "future_9", "no_such_class" } do
			local ok, reason, invalid = Shipyard.rebuild(data, classId, config, T0)
			Testkit.expectEqual(ok, false)
			Testkit.expectEqual(reason, "no_class_for_sea", `{classId} in sea {seaId}`)
			Testkit.expectEqual(invalid, true)
		end
		Testkit.expectEqual(data.coins, 1_000_000)
		Testkit.expectEqual(classes(data), "boat,boat")
	end
end)

t:test("rebuild: the first ship at its dock becomes the sea's class, paid once, items stay", function()
	local data = atSea(3, SLOOP_PRICE * 2 + 5)
	data.ships.ship_1.equipped.plank_1 = { id = "plank_pine", variant = "gold" }
	data.ships.ship_1.equipped.crew_2 = { id = "crew_sailor", variant = "normal" }
	local offer = Shipyard.rebuildOffer(data, config, T0) :: Shipyard.RebuildOffer
	Testkit.expectEqual(offer.classId, "sloop")
	Testkit.expectEqual(offer.price, SLOOP_PRICE)
	Testkit.expectEqual(offer.shipId, "ship_1")
	Testkit.expectEqual(offer.blocker, nil)
	local ok, result = Shipyard.rebuild(data, "sloop", config, T0)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectEqual(result.shipId, "ship_1")
	Testkit.expectEqual(result.from, "boat")
	Testkit.expectEqual(data.coins, SLOOP_PRICE + 5)
	Testkit.expectEqual(classes(data), "sloop,boat")
	Testkit.expectEqual(data.ships.ship_1.equipped.plank_1.variant, "gold")
	Testkit.expectEqual(data.ships.ship_1.equipped.crew_2.id, "crew_sailor")
	for slotId in data.ships.ship_1.equipped do
		Testkit.expectTrue(Slots.kindOf("sloop", slotId, config) ~= nil, `{slotId} is a sloop slot`)
	end
	Testkit.expectTrue(Shipyard.rebuild(data, "sloop", config, T0), "then ship 2")
	Testkit.expectEqual(classes(data), "sloop,sloop")
	Testkit.expectEqual(data.coins, 5)
	expectRefused(data, "sloop", "already_class", false)
	Testkit.expectEqual(Shipyard.rebuildOffer(data, config, T0), nil)
end)

t:test("a ship back with cargo on board stands at its dock: rebuilt, its claim keeps the voyage", function()
	-- Both boats back with their cargo (stage 3 plan, commit 5.6a): the
	-- first in dock order is offered and rebuilt.
	local data = atSea(3, 1_000_000)
	Ships.send(data, "ship_1", T0, calmRng, config, items)
	Ships.send(data, "ship_2", T0 + 30, calmRng, config, items)
	local backAt = Ships.readyAt(data.ships.ship_2.voyage)
	Testkit.expectEqual(Ships.state(data.ships.ship_1, backAt), "Ready")
	Testkit.expectTrue(Ships.atDock(data.ships.ship_1, backAt))
	local voyage = table.clone(data.ships.ship_1.voyage)
	local offer = Shipyard.rebuildOffer(data, config, backAt) :: Shipyard.RebuildOffer
	Testkit.expectEqual(offer.shipId, "ship_1")
	Testkit.expectEqual(offer.blocker, nil)
	Testkit.expectTrue(Shipyard.rebuild(data, "sloop", config, backAt))
	Testkit.expectEqual(classes(data), "sloop,boat")
	-- The voyage is the one it sailed: its sea, cargo and length.
	Testkit.expectEqual(data.ships.ship_1.voyage.seaId, voyage.seaId)
	Testkit.expectEqual(data.ships.ship_1.voyage.cargo, voyage.cargo)
	Testkit.expectEqual(data.ships.ship_1.voyage.duration, voyage.duration)
	local ok, claimed = Ships.claim(data, "ship_1", backAt, config)
	Testkit.expectTrue(ok)
	Testkit.expectEqual(claimed.seaId, 2, "the boat's voyage was to sea 2")
	Testkit.expectEqual(claimed.moved, voyage.cargo)
	-- The next departure goes with the new class, to its sea.
	local _, sent = Ships.send(data, "ship_1", backAt, calmRng, config, items)
	Testkit.expectEqual(sent.seaId, 3)
	-- Ship 1 still at sea, ship 2 back: ship 2 is offered, nothing blocks.
	local early = atSea(3, 1_000_000)
	Ships.send(early, "ship_1", T0, calmRng, config, items)
	Ships.send(early, "ship_2", T0 - 1000, calmRng, config, items)
	local now = T0 + 1
	Testkit.expectEqual(Ships.state(early.ships.ship_1, now), "AtSea")
	Testkit.expectEqual(Ships.state(early.ships.ship_2, now), "Ready")
	local second = Shipyard.rebuildOffer(early, config, now) :: Shipyard.RebuildOffer
	Testkit.expectEqual(second.shipId, "ship_2")
	Testkit.expectEqual(second.blocker, nil)
	-- Partly unloaded into a full warehouse: at its dock too.
	local full = atSea(3, 1_000_000)
	full.ships.ship_2.voyage = { seaId = 2, departedAt = T0, duration = 120, cargo = 999, event = "nothing" }
	full.warehouse.banana = { units = Ships.capacity(full.seaUnlocked, config) - 10, goldUnits = 0, rainbowUnits = 0 }
	Ships.send(full, "ship_1", T0, calmRng, config, items)
	local claimedOk, partial = Ships.claim(full, "ship_2", T0 + 120, config)
	Testkit.expectTrue(claimedOk)
	Testkit.expectTrue(partial.remaining > 0, "cargo left on board")
	Testkit.expectTrue(Shipyard.rebuild(full, "sloop", config, T0 + 120))
	Testkit.expectEqual(full.ships.ship_2.voyage.cargo, partial.remaining, "the cargo waits on board")
end)

t:test("rebuild skips a ship at sea; with every lower ship away it is ship_at_sea", function()
	local data = atSea(3, 1_000_000)
	Ships.send(data, "ship_1", T0, calmRng, config, items)
	Testkit.expectEqual((Shipyard.rebuildOffer(data, config, T0) :: Shipyard.RebuildOffer).shipId, "ship_2")
	Testkit.expectTrue(Shipyard.rebuild(data, "sloop", config, T0))
	Testkit.expectEqual(classes(data), "boat,sloop")
	local offer = Shipyard.rebuildOffer(data, config, T0) :: Shipyard.RebuildOffer
	Testkit.expectEqual(offer.shipId, "ship_1")
	Testkit.expectEqual(offer.blocker, "ship_at_sea")
	expectRefused(data, "sloop", "ship_at_sea", false)
	Testkit.expectEqual(classes(data), "boat,sloop")
end)

t:test("rebuild without enough coins is a refusal that changes nothing", function()
	local data = atSea(3, SLOOP_PRICE - 1)
	Testkit.expectEqual((Shipyard.rebuildOffer(data, config, T0) :: Shipyard.RebuildOffer).blocker, "not_enough_coins")
	expectRefused(data, "sloop", "not_enough_coins", false)
end)

t:test("an earlier sea's class is class_outdated; a later sea's or a future class is a strike", function()
	local data = atSea(4, 1_000_000)
	expectRefused(data, "sloop", "class_outdated", false)
	for _, classId in { "frigate", "boat" } do
		expectRefused(data, classId, "no_class_for_sea", true)
	end
	Testkit.expectTrue(Shipyard.rebuild(data, "brig", config, T0), "skipping the sloop is allowed")
	Testkit.expectEqual(classes(data), "brig,boat")
	local far = atSea(9, 1e12)
	Testkit.expectEqual(Shipyard.rebuildOffer(far, config, T0), nil, "future classes are never offered")
	expectRefused(far, "future_9", "no_class_for_sea", true)
	expectRefused(far, "flagship", "class_outdated", false)
end)

t:test("a new class has its own levels; the boats keep theirs", function()
	local data = atSea(3, 1_000_000)
	data.upgrades.boat = { cargo = 7, speed = 3 }
	Shipyard.rebuild(data, "sloop", config, T0)
	local sloopLevels = Ships.levels(data, data.ships.ship_1)
	Testkit.expectEqual(sloopLevels.cargo, 0)
	Testkit.expectEqual(sloopLevels.speed, 0)
	Testkit.expectEqual(Ships.levels(data, data.ships.ship_2).cargo, 7)
	Testkit.expectTrue(Shipyard.upgrade(data, "ship_1", "cargo", config))
	Testkit.expectEqual(data.upgrades.sloop.cargo, 1)
	Testkit.expectEqual(data.upgrades.boat.cargo, 7)
	-- The second ship of the class gets the levels the class already has.
	Shipyard.rebuild(data, "sloop", config, T0)
	Testkit.expectEqual(Ships.levels(data, data.ships.ship_2).cargo, 1)
end)

t:test("after a rebuild cargo goes by the new class's levels: the old milestones stay behind", function()
	local data = atSea(3, 1_000_000)
	data.upgrades.boat = { cargo = 25, speed = 0 }
	local boatCargo = Ships.cargoUnits(data, data.ships.ship_1, 3, config, items)
	Testkit.expectEqual(boatCargo, math.floor(Ships.baseCargo("boat", 3, config) * 2 + 1e-9), "x2 at level 25")
	Shipyard.rebuild(data, "sloop", config, T0)
	local sloopCargo = Ships.cargoUnits(data, data.ships.ship_1, 3, config, items)
	Testkit.expectEqual(sloopCargo, math.floor(Ships.baseCargo("sloop", 3, config) + 1e-9), "level 0, no x2")
end)

t:test("rebuildIncome: a boat in sea 2 makes 420 a minute, as a sloop in sea 3 168k / 2 x 25", function()
	local data = atSea(3, 2000)
	local offer = Shipyard.rebuildOffer(data, config, T0) :: any
	local before, after = Shipyard.rebuildIncome(data, offer, config, items)
	Testkit.expectClose(before, 63 / 45 * 60 * 5, 1e-9)
	local k = config.shipClasses.sloop.cargoFactor
	Testkit.expectClose(after, math.floor(84 * k * 2 + 1e-9) / 120 * 60 * 25, 1e-9)
	Testkit.expectEqual(data.coins, 2000, "a look, not a purchase")
	Testkit.expectEqual(data.ships.ship_1.class, "boat")
end)

t:test("rebuildIncome counts the empty-market price and the new class's levels and the ship's items", function()
	local data = atSea(3, 2000)
	data.upgrades.sloop = { cargo = 25, speed = 0 }
	data.ships.ship_1.equipped.plank_1 = { id = "plank_pine", variant = "normal" }
	local offer = Shipyard.rebuildOffer(data, config, T0) :: any
	local _, after = Shipyard.rebuildIncome(data, offer, config, items)
	local k = config.shipClasses.sloop.cargoFactor
	local cargo = math.floor(84 * k * 2 * 1.25 * 2 + 1e-9)
	Testkit.expectClose(after, cargo / 120 * 60 * config.seas[3].baseValue, 1e-9)
end)

t:test("rebuildIncome: the boat's speed levels stay with the boat, the sloop sails at its own", function()
	local data = atSea(3, 2000)
	data.upgrades.boat = { cargo = 0, speed = 10 }
	data.upgrades.sloop = { cargo = 0, speed = 5 }
	local offer = Shipyard.rebuildOffer(data, config, T0) :: any
	local before, after = Shipyard.rebuildIncome(data, offer, config, items)
	Testkit.expectClose(before, 63 / 22.5 * 60 * 5, 1e-9, "45 s / (1 + 0.1 x 10)")
	local k = config.shipClasses.sloop.cargoFactor
	Testkit.expectClose(after, math.floor(168 * k + 1e-9) / 80 * 60 * 25, 1e-9, "120 s / (1 + 0.1 x 5)")
end)

t:test("every class has its slot ids; each class has every slot of the class before it", function()
	-- The table of decision 1 (stage 3 plan, part 1): plank, mast, sail, cannon, crew.
	local expected = {
		boat = { 1, 1, 1, 2, 2 },
		sloop = { 1, 1, 1, 2, 3 },
		brig = { 1, 2, 2, 4, 4 },
		frigate = { 1, 2, 2, 4, 6 },
		galleon = { 1, 3, 3, 6, 8 },
		ship_of_the_line = { 1, 3, 3, 8, 10 },
		flagship = { 1, 4, 4, 8, 12 },
		future_9 = { 1, 4, 4, 8, 12 },
		future_10 = { 1, 4, 4, 8, 12 },
	}
	for classId, counts in expected do
		local slots = config.shipClasses[classId].slots
		for index, kind in { "plank", "mast", "sail", "cannon", "crew" } do
			Testkit.expectEqual(slots[kind], counts[index], `{classId} {kind}`)
		end
		local total = 0
		for _, count in slots do
			total += count
		end
		Testkit.expectEqual(#Slots.ids(classId, config), total, `{classId}: no other slots`)
	end
	local order = { "boat", "sloop", "brig", "frigate", "galleon", "ship_of_the_line", "flagship" }
	Testkit.expectEqual(
		table.concat(Slots.ids("brig", config), ","),
		"cannon_1,cannon_2,cannon_3,cannon_4,captain_1,crew_1,crew_2,crew_3,crew_4,mast_1,mast_2,plank_1,sail_1,sail_2"
	)
	for index = 2, #order do
		for _, slotId in Slots.ids(order[index - 1], config) do
			Testkit.expectTrue(Slots.kindOf(order[index], slotId, config) ~= nil, `{order[index]} has {slotId}`)
		end
	end
end)

-- Commit 5.6b: the common engine of sea 7 at the shipyard.
local Economy = require("../src/shared/logic/Economy")
local Items = require("../src/shared/logic/Items")
local ENGINE = config.shipyard.goods.engine_s7_common

-- Sea 7, two ships of the line without engines, a pile of coins.
local function seaSeven()
	local data = rich(1e9)
	data.seaUnlocked = 7
	data.docks = 2
	data.ships.ship_1.class = "ship_of_the_line"
	data.ships.ship_2 = { class = "ship_of_the_line", equipped = {}, crew = {} }
	data.stats.playSeconds = config.ftue.quietEvents.untilSeconds
	return data
end

t:test(
	"the engine: one an engine slot of the fleet, into the first empty one, at the furthest sea's egg price",
	function()
		local data = seaSeven()
		local price = math.floor(Economy.eggPrice(7, "basic", config) + 0.5)
		Testkit.expectEqual(price, 1735938, "1 735 937.5 rounded")
		Testkit.expectEqual(Shipyard.goodsPrice(ENGINE, data, config), price)
		local ok, result = Shipyard.buyGoods(data, "engine_s7_common", config, items)
		Testkit.expectTrue(ok, tostring(result))
		Testkit.expectEqual(result.shipId, "ship_1")
		Testkit.expectEqual(result.slotId, "engine_1")
		Testkit.expectEqual(result.price, price)
		Testkit.expectEqual(data.coins, 1e9 - price)
		Testkit.expectEqual(data.shipyard.enginesBought, 1)
		Testkit.expectEqual(data.catalog.engine_s7_common.normal, true)
		Testkit.expectTrue(Shipyard.buyGoods(data, "engine_s7_common", config, items))
		Testkit.expectEqual(data.ships.ship_2.equipped.engine_1.id, "engine_s7_common")
		-- Both slots full: no empty one; then the limit, after «Снять» and a sale too.
		local refused, why = Shipyard.buyGoods(data, "engine_s7_common", config, items)
		Testkit.expectEqual(refused, false)
		Testkit.expectEqual(why, "engine_limit")
		Testkit.expectTrue(Items.unequip(data, "ship_1", "engine_1", config, T0))
		Testkit.expectEqual(select(2, Shipyard.buyGoods(data, "engine_s7_common", config, items)), "engine_limit")
		Testkit.expectTrue(Items.sell(data, "engine_s7_common", "normal", 1, config, items))
		Testkit.expectEqual(select(2, Shipyard.buyGoods(data, "engine_s7_common", config, items)), "engine_limit")
		Testkit.expectEqual(data.shipyard.enginesBought, 2)
		-- The furthest sea's egg, not the item's: in sea 8, 8 679 687.5 rounded.
		local far = seaSeven()
		far.seaUnlocked = 8
		Testkit.expectEqual(Shipyard.goodsPrice(ENGINE, far, config), 8679688)
		local farOk, farResult = Shipyard.buyGoods(far, "engine_s7_common", config, items)
		Testkit.expectTrue(farOk, tostring(farResult))
		Testkit.expectEqual(farResult.price, 8679688)
		Testkit.expectEqual(far.coins, 1e9 - 8679688)
	end
)

t:test("no engine slot in the fleet: the limit is 0; a full engine slot: no_empty_engine", function()
	local early = rich(1e9)
	early.seaUnlocked = 6
	early.ships.ship_1.class = "galleon"
	Testkit.expectEqual(Slots.fleetCount(early, "engine", config), 0)
	Testkit.expectEqual(select(2, Shipyard.buyGoods(early, "engine_s7_common", config, items)), "engine_limit")
	local data = seaSeven()
	data.ships.ship_1.equipped.engine_1 = { id = "engine_s7_rare", variant = "normal" }
	data.ships.ship_2.equipped.engine_1 = { id = "engine_s7_rare", variant = "normal" }
	local refused, why = Shipyard.buyGoods(data, "engine_s7_common", config, items)
	Testkit.expectEqual(refused, false)
	Testkit.expectEqual(why, "no_empty_engine")
	Testkit.expectEqual(data.coins, 1e9, "a refusal costs nothing")
end)

t:test(
	"the engine stays in sea 7's eggs and sells; the pine board doesn't; «Надеть» waits for no purchase",
	function()
		local eggs = require("../src/shared/data/eggs")
		local found = false
		for _, itemId in eggs.egg_s7_basic.pool.common do
			found = found or itemId == "engine_s7_common"
		end
		Testkit.expectTrue(found, "the engine in sea 7's pool")
		Testkit.expectEqual(Items.shipyardOnly("engine_s7_common", config), false)
		Testkit.expectEqual(Items.shipyardOnly("plank_pine", config), true)
		Testkit.expectTrue(Items.sellable("engine_s7_common", config, items))
		Testkit.expectEqual(Items.sellable("plank_pine", config, items), false)
		-- Two engines from eggs in the hold and an empty slot: «Надеть» offers
		-- it (the pine's rule keeps two copies back for a purchase's merge).
		local data = seaSeven()
		Items.add(data, "engine_s7_common", "normal", 2)
		local shipId, slotId = Items.bestSlot(data, "engine_s7_common", "normal", config, items)
		Testkit.expectEqual(shipId, "ship_1")
		Testkit.expectEqual(slotId, "engine_1")
	end
)

return t
