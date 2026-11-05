local Testkit = require("./testkit")
local Items = require("../src/shared/logic/Items")
local Ships = require("../src/shared/logic/Ships")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local config = require("../src/shared/data/config")
local items = require("../src/shared/data/items")

local t = Testkit.new("Items")

local T0 = 1_800_000_000
local calmRng = {
	NextNumber = function(_self)
		return 0.5
	end,
}

local function fresh()
	return ProfileSchema.template()
end

t:test("add counts per variant and marks the catalog; only the first copy is new", function()
	local data = fresh()
	Testkit.expectTrue(Items.add(data, "mast_spruce", "normal"))
	Testkit.expectTrue(not Items.add(data, "mast_spruce", "normal"))
	Testkit.expectTrue(Items.add(data, "mast_spruce", "gold"), "gold is a new catalog entry")
	Testkit.expectEqual(Items.count(data, "mast_spruce", "normal"), 2)
	Testkit.expectTrue(data.catalog.mast_spruce.gold)
end)

t:test("equip moves a copy into the slot and returns the replaced item", function()
	local data = fresh()
	Items.add(data, "mast_spruce", "normal")
	Items.add(data, "mast_spruce_carved", "normal")
	Testkit.expectTrue(Items.equip(data, "ship_1", "mast_1", "mast_spruce", "normal", config, items))
	Testkit.expectEqual(Items.count(data, "mast_spruce", "normal"), 0)
	Testkit.expectTrue(Items.equip(data, "ship_1", "mast_1", "mast_spruce_carved", "normal", config, items))
	Testkit.expectEqual(data.ships.ship_1.equipped.mast_1.id, "mast_spruce_carved")
	Testkit.expectEqual(Items.count(data, "mast_spruce", "normal"), 1)
end)

t:test("equip refuses wrong slots, unknown items, items not owned and foreign ships as invalid", function()
	local data = fresh()
	Items.add(data, "mast_spruce", "normal")
	local cases = {
		{ "ship_1", "cannon_1", "mast_spruce", "normal" },
		{ "ship_1", "mast_9", "mast_spruce", "normal" },
		{ "ship_1", "mast_1", "mast_nope", "normal" },
		{ "ship_1", "mast_1", "mast_spruce", "gold" },
		{ "ship_5", "mast_1", "mast_spruce", "normal" },
	}
	for _, case in cases do
		local ok, _, invalid = Items.equip(data, case[1], case[2], case[3], case[4], config, items)
		Testkit.expectEqual(ok, false, table.concat(case, " "))
		Testkit.expectTrue(invalid == true)
	end
	Testkit.expectEqual(Items.count(data, "mast_spruce", "normal"), 1)
end)

t:test("fleet power sums fleetPower items by tier; a board adds none", function()
	local data = fresh()
	data.ships.ship_1.equipped.mast_1 = { id = "mast_spruce", variant = "gold" }
	data.ships.ship_1.equipped.cannon_1 = { id = "cannon_bronze_carved", variant = "normal" }
	local expected = items.mast_spruce.power * 3 + items.cannon_bronze_carved.power
	Testkit.expectEqual(Items.fleetPower(data, items, config), expected)
	data.ships.ship_1.equipped.plank_1 = { id = "plank_pine", variant = "rainbow" }
	Testkit.expectEqual(Items.fleetPower(data, items, config), expected, "a board never adds fleet power")
end)

t:test("a mast never changes cargo", function()
	local data = fresh()
	local _, before = Ships.send(data, "ship_1", T0, calmRng, config, items)
	data.ships.ship_1.voyage = nil
	data.ships.ship_1.equipped.mast_1 = { id = "mast_spruce_myth", variant = "rainbow" }
	local _, after = Ships.send(data, "ship_1", T0, calmRng, config, items)
	Testkit.expectEqual(after.cargo, before.cargo)
end)

t:test("bestSlot: an empty slot first, then replace the weakest only if stronger", function()
	local data = fresh()
	data.ships.ship_2 = { class = "boat", equipped = {}, crew = {} }
	Items.add(data, "cannon_bronze", "normal")
	local shipId, slotId = Items.bestSlot(data, "cannon_bronze", "normal", config, items)
	Testkit.expectEqual(shipId, "ship_1")
	Testkit.expectEqual(slotId, "cannon_1")
	for _, ship in { "ship_1", "ship_2" } do
		for _, slot in { "cannon_1", "cannon_2" } do
			data.ships[ship].equipped[slot] = { id = "cannon_bronze_sturdy", variant = "normal" }
		end
	end
	Testkit.expectEqual(Items.bestSlot(data, "cannon_bronze", "normal", config, items), nil, "weaker: no slot")
	data.ships.ship_2.equipped.cannon_2 = { id = "cannon_bronze", variant = "normal" }
	local s2, slot2 = Items.bestSlot(data, "cannon_bronze_carved", "normal", config, items)
	Testkit.expectEqual(s2, "ship_2")
	Testkit.expectEqual(slot2, "cannon_2")
end)

return t
