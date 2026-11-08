-- Unequip, and replacing an equipped item only at the dock (stage 3 plan,
-- part 4, decision 3).
local Testkit = require("./testkit")
local Items = require("../src/shared/logic/Items")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local Shipyard = require("../src/shared/logic/Shipyard")
local Ships = require("../src/shared/logic/Ships")
local Slots = require("../src/shared/logic/Slots")
local config = require("../src/shared/data/config")
local items = require("../src/shared/data/items")

local t = Testkit.new("Unequip")

local QUIET_UNTIL = config.ftue.quietEvents.untilSeconds
local T0 = 1_800_000_000
local rng = {
	NextNumber = function(_self)
		return 0.5
	end,
}

local function deepEqual(a, b): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for key, value in a do
		if not deepEqual(value, b[key]) then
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

-- Past 10:00, two boats at their docks, a cannon on boat 1.
local function profile()
	local data = ProfileSchema.template()
	data.stats.playSeconds = QUIET_UNTIL
	data.docks = 2
	data.ships.ship_2 = { class = "boat", equipped = {}, crew = {} }
	Items.add(data, "cannon_s2_rare", "normal")
	Items.equip(data, "ship_1", "cannon_1", "cannon_s2_rare", "normal", config, items)
	return data
end

local function sail(data, shipId: string)
	Testkit.expectTrue(Ships.send(data, shipId, T0, rng, config, items, "nothing"))
end

t:test("at the dock the item goes back to the hold and the slot is empty", function()
	local data = profile()
	local powerBefore = Items.fleetPower(data, items, config)
	local ok, result = Items.unequip(data, "ship_1", "cannon_1", config)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectEqual(result.itemId, "cannon_s2_rare")
	Testkit.expectEqual(data.ships.ship_1.equipped.cannon_1, nil)
	Testkit.expectEqual(Items.count(data, "cannon_s2_rare", "normal"), 1)
	Testkit.expectEqual(Items.fleetPower(data, items, config), powerBefore - items.cannon_s2_rare.power)
end)

t:test("refusals without a strike: at sea, an empty slot, the first ten minutes", function()
	local data = profile()
	sail(data, "ship_1")
	local before = ProfileSchema.deepCopy(data)
	local ok, reason, invalid = Items.unequip(data, "ship_1", "cannon_1", config)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "ship_at_sea")
	Testkit.expectEqual(invalid, nil)
	Testkit.expectTrue(deepEqual(data, before), "nothing changed")

	data = profile()
	ok, reason, invalid = Items.unequip(data, "ship_1", "cannon_2", config)
	Testkit.expectEqual(reason, "slot_empty")
	Testkit.expectEqual(invalid, nil)

	data = profile()
	data.stats.playSeconds = QUIET_UNTIL - 1
	before = ProfileSchema.deepCopy(data)
	ok, reason, invalid = Items.unequip(data, "ship_1", "cannon_1", config)
	Testkit.expectEqual(reason, "unequip_locked")
	Testkit.expectEqual(invalid, nil)
	Testkit.expectTrue(deepEqual(data, before), "nothing changed before 10:00")
end)

t:test("a foreign ship or a slot the class doesn't have is a strike", function()
	local data = profile()
	local _, reason, invalid = Items.unequip(data, "ship_9", "cannon_1", config)
	Testkit.expectEqual(reason, "no_ship")
	Testkit.expectEqual(invalid, true)
	_, reason, invalid = Items.unequip(data, "ship_1", "cannon_7", config)
	Testkit.expectEqual(reason, "wrong_slot")
	Testkit.expectEqual(invalid, true)
	_, reason, invalid = Items.unequip(data, "ship_1", "engine_1", config)
	Testkit.expectEqual(reason, "wrong_slot")
	Testkit.expectEqual(invalid, true)
	-- A forged id of the worn seat (fix(slots)): not a slot, nothing moves.
	_, reason, invalid = Items.unequip(data, "ship_1", "cannon_01", config)
	Testkit.expectEqual(reason, "wrong_slot")
	Testkit.expectEqual(invalid, true)
	Testkit.expectEqual(data.ships.ship_1.equipped.cannon_1.id, "cannon_s2_rare")
end)

t:test("one board never serves two voyages: no swap off a ship at sea", function()
	local data = profile()
	Items.add(data, "plank_pine", "gold")
	Items.equip(data, "ship_1", "plank_1", "plank_pine", "gold", config, items)
	sail(data, "ship_1")
	local cargoAtSea = data.ships.ship_1.voyage.cargo
	-- Replacing the gold pine at sea (to free it for boat 2) is refused...
	Items.add(data, "plank_pine", "normal")
	local ok, reason, invalid = Items.equip(data, "ship_1", "plank_1", "plank_pine", "normal", config, items)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "ship_at_sea")
	Testkit.expectEqual(invalid, nil)
	Testkit.expectEqual(Items.count(data, "plank_pine", "normal"), 1, "the copy stays in the hold")
	-- ...and so is taking it off.
	Testkit.expectEqual(select(2, Items.unequip(data, "ship_1", "plank_1", config)), "ship_at_sea")
	Testkit.expectEqual(data.ships.ship_1.equipped.plank_1.variant, "gold")
	Testkit.expectEqual(Items.count(data, "plank_pine", "gold"), 0)
	-- Boat 2 sails without it: its cargo has no gold board.
	sail(data, "ship_2")
	Testkit.expectTrue(data.ships.ship_2.voyage.cargo < cargoAtSea)
end)

t:test("an empty slot can be filled at sea (the first minutes' «Надень»)", function()
	local data = profile()
	data.stats.playSeconds = 100
	sail(data, "ship_1")
	Items.add(data, "cannon_bronze", "normal")
	Testkit.expectTrue(Items.equip(data, "ship_1", "cannon_2", "cannon_bronze", "normal", config, items))
end)

t:test("unequip and buy again doesn't raise the board limit", function()
	local data = profile()
	data.coins = 10000
	local hulls = Slots.fleetCount(data, "plank", config)
	for _ = 1, hulls do
		Testkit.expectTrue(Shipyard.buyGoods(data, "plank_pine", config, items))
	end
	Testkit.expectEqual(data.shipyard.boardsBought, hulls)
	for _, shipId in { "ship_1", "ship_2" } do
		if data.ships[shipId].equipped.plank_1 ~= nil then
			Testkit.expectTrue(Items.unequip(data, shipId, "plank_1", config))
		end
	end
	local ok = Shipyard.buyGoods(data, "plank_pine", config, items)
	Testkit.expectEqual(ok, false, "no more boards past the hulls")
	Testkit.expectEqual(data.shipyard.boardsBought, hulls)
	-- Not stuck in the hold: with no purchase left to complete a merge,
	-- "Надеть" offers the empty hulls again.
	local shipId, slotId = Items.bestSlotAtDock(data, "plank_pine", "normal", config, items)
	Testkit.expectEqual(shipId, "ship_1")
	Testkit.expectEqual(slotId, "plank_1")
	Testkit.expectTrue(Items.equip(data, shipId :: string, slotId :: string, "plank_pine", "normal", config, items))
	shipId, slotId = Items.bestSlotAtDock(data, "plank_pine", "normal", config, items)
	Testkit.expectEqual(shipId, "ship_2")
	Testkit.expectTrue(Items.equip(data, shipId :: string, slotId :: string, "plank_pine", "normal", config, items))
	Testkit.expectEqual(Items.count(data, "plank_pine", "normal"), 0)
end)

t:test("a copy the player doesn't have is a strike, even for a ship at sea", function()
	local data = profile()
	sail(data, "ship_1")
	local ok, reason, invalid = Items.equip(data, "ship_1", "cannon_1", "cannon_s2_epic", "normal", config, items)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "not_owned")
	Testkit.expectEqual(invalid, true)
end)

t:test("«Надеть» offers a replacement only on a ship at the dock", function()
	local data = profile()
	-- Both cannon slots of both boats full of weak cannons.
	for _, shipId in { "ship_1", "ship_2" } do
		for _, slotId in { "cannon_1", "cannon_2" } do
			data.ships[shipId].equipped[slotId] = { id = "cannon_bronze", variant = "normal" }
		end
	end
	Items.add(data, "cannon_s2_epic", "normal")
	local shipId, slotId = Items.bestSlotAtDock(data, "cannon_s2_epic", "normal", config, items)
	Testkit.expectEqual(shipId, "ship_1")
	Testkit.expectEqual(slotId, "cannon_1")
	-- Boat 1 at sea: boat 2's slot instead.
	sail(data, "ship_1")
	shipId, slotId = Items.bestSlotAtDock(data, "cannon_s2_epic", "normal", config, items)
	Testkit.expectEqual(shipId, "ship_2")
	-- Both at sea: nothing to offer.
	sail(data, "ship_2")
	Testkit.expectEqual(Items.bestSlotAtDock(data, "cannon_s2_epic", "normal", config, items), nil)
	-- An empty slot on a ship at sea is still offered.
	data.ships.ship_2.equipped.cannon_2 = nil
	shipId, slotId = Items.bestSlotAtDock(data, "cannon_s2_epic", "normal", config, items)
	Testkit.expectEqual(shipId, "ship_2")
	Testkit.expectEqual(slotId, "cannon_2")
end)

return t
