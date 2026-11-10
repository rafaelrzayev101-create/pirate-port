local Testkit = require("./testkit")
local Items = require("../src/shared/logic/Items")
local Ships = require("../src/shared/logic/Ships")
local Shipyard = require("../src/shared/logic/Shipyard")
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
	Testkit.expectTrue(Items.equip(data, "ship_1", "mast_1", "mast_spruce", "normal", config, items, T0))
	Testkit.expectEqual(Items.count(data, "mast_spruce", "normal"), 0)
	Testkit.expectTrue(Items.equip(data, "ship_1", "mast_1", "mast_spruce_carved", "normal", config, items, T0))
	Testkit.expectEqual(data.ships.ship_1.equipped.mast_1.id, "mast_spruce_carved")
	Testkit.expectEqual(Items.count(data, "mast_spruce", "normal"), 1)
end)

t:test("equip refuses wrong slots, unknown items, items not owned and foreign ships as invalid", function()
	local data = fresh()
	Items.add(data, "mast_spruce", "normal")
	local cases = {
		{ "ship_1", "cannon_1", "mast_spruce", "normal" },
		{ "ship_1", "mast_9", "mast_spruce", "normal" },
		-- Not a canonical slot id: no phantom second key for mast 1.
		{ "ship_1", "mast_01", "mast_spruce", "normal" },
		{ "ship_1", "mast_1", "mast_nope", "normal" },
		{ "ship_1", "mast_1", "mast_spruce", "gold" },
		{ "ship_5", "mast_1", "mast_spruce", "normal" },
	}
	for _, case in cases do
		local ok, _, invalid = Items.equip(data, case[1], case[2], case[3], case[4], config, items, T0)
		Testkit.expectEqual(ok, false, table.concat(case, " "))
		Testkit.expectTrue(invalid == true)
	end
	Testkit.expectEqual(Items.count(data, "mast_spruce", "normal"), 1)
	Testkit.expectEqual(next(data.ships.ship_1.equipped), nil, "nothing put on")
end)

t:test("no phantom seats: six sailors never board a boat with two crew slots", function()
	local data = fresh()
	Items.add(data, "crew_sailor", "normal", 6)
	for _, slotId in { "crew_1", "crew_2", "crew_01", "crew_02", "crew_001", "crew_002" } do
		Items.equip(data, "ship_1", slotId, "crew_sailor", "normal", config, items, T0)
	end
	local worn = 0
	for slotId in data.ships.ship_1.equipped do
		worn += 1
		Testkit.expectTrue(slotId == "crew_1" or slotId == "crew_2", slotId)
	end
	Testkit.expectEqual(worn, 2)
	Testkit.expectEqual(Items.count(data, "crew_sailor", "normal"), 4)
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

t:test("bestSlot offers no slot while a merge of the same copies is ready (crab boards, boat 2 hull empty)", function()
	local data = fresh()
	data.docks = 2
	data.ships.ship_2 = { class = "boat", equipped = {}, crew = {} }
	data.ships.ship_1.equipped.plank_1 = { id = "plank_pine", variant = "normal" }
	Items.add(data, "plank_pine", "normal", 2)
	Testkit.expectTrue(Items.mergePlan(data, "plank_pine", "normal", config) ~= nil, "the crab boards can merge")
	Testkit.expectEqual(Items.bestSlot(data, "plank_pine", "normal", config, items), nil, "no Equip while mergeable")

	Testkit.expectTrue(Items.merge(data, "plank_pine", "normal", config, items))
	Testkit.expectEqual(data.ships.ship_1.equipped.plank_1.variant, "gold")
	Items.add(data, "plank_pine", "normal")
	local shipId, slotId = Items.bestSlot(data, "plank_pine", "normal", config, items)
	Testkit.expectEqual(shipId, "ship_2", "a later board goes to boat 2's hull")
	Testkit.expectEqual(slotId, "plank_1")
end)

t:test("crab boards, both hulls empty, none bought: no Equip; the next purchase completes the merge", function()
	local data = fresh()
	data.docks = 2
	data.coins = 1000
	data.ships.ship_2 = { class = "boat", equipped = {}, crew = {} }
	Items.add(data, "plank_pine", "normal", 2)
	Testkit.expectEqual(Items.mergePlan(data, "plank_pine", "normal", config), nil, "one board short of a merge")
	Testkit.expectEqual(Items.bestSlot(data, "plank_pine", "normal", config, items), nil, "no Equip one short")

	local bought, result = Shipyard.buyGoods(data, "plank_pine", config, items)
	Testkit.expectTrue(bought, tostring(result))
	Testkit.expectEqual(data.ships.ship_1.equipped.plank_1 ~= nil, true, "the purchase lands on boat 1")
	Testkit.expectTrue(Items.mergePlan(data, "plank_pine", "normal", config) ~= nil, "now the merge is ready")
	Testkit.expectTrue(Items.merge(data, "plank_pine", "normal", config, items))
	Testkit.expectEqual(data.ships.ship_1.equipped.plank_1.variant, "gold")
	Testkit.expectTrue((Shipyard.buyGoods(data, "plank_pine", config, items)))
	Testkit.expectEqual(data.ships.ship_2.equipped.plank_1 ~= nil, true, "the next purchase fills boat 2")
end)

t:test("gold boards one short of a merge still go on: purchases are normal, they can't complete it", function()
	local data = fresh()
	Items.add(data, "plank_pine", "gold", 4)
	local shipId, slotId = Items.bestSlot(data, "plank_pine", "gold", config, items)
	Testkit.expectEqual(shipId, "ship_1")
	Testkit.expectEqual(slotId, "plank_1")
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

-- "Надень" (stage 3 plan, part 2, decision 8): the effect's value first
-- (a missing effect counts as 0), then power; crew only replace their role.
local DEFS = {
	sail_plain = { id = "sail_plain", kind = "sail", power = 30 },
	sail_fast = { id = "sail_fast", kind = "sail", effect = "sailSpeed", value = 0.05, power = 2 },
	crew_sailor = { id = "crew_sailor", kind = "crew", role = "sailor", effect = "cargo", value = 0.3, power = 1 },
	crew_navigator = {
		id = "crew_navigator",
		kind = "crew",
		role = "navigator",
		effect = "speed",
		value = 0.01,
		power = 1,
	},
}

-- Owner's answer 4: fleet power x5 a sea from sea 1, the ladder within x10.
t:test("fleet power on the rule, in numbers: seas 1, 3 and 7, merge tiers whole", function()
	local expected = {
		mast_spruce = 2,
		cannon_bronze_carved = 10,
		crew_sailor_myth = 20,
		crew_ghost_cabin_boy = 20,
		cannon_s3_rare = 250,
		crew_gunner_s7_mythic = 625000,
	}
	for itemId, power in expected do
		Testkit.expectEqual(items[itemId].power, power, itemId)
		local gold = Ships.variantPower(items[itemId], "gold", config)
		local rainbow = Ships.variantPower(items[itemId], "rainbow", config)
		Testkit.expectEqual(gold, power * 3, `{itemId} gold`)
		Testkit.expectEqual(rainbow, power * 20, `{itemId} rainbow`)
		Testkit.expectTrue(gold % 1 == 0 and rainbow % 1 == 0, itemId)
	end
end)

t:test("a gold board replaces an equipped normal one", function()
	local data = fresh()
	data.ships.ship_1.equipped.plank_1 = { id = "plank_pine", variant = "normal" }
	Items.add(data, "plank_pine", "gold")
	local shipId, slotId = Items.bestSlot(data, "plank_pine", "gold", config, items)
	Testkit.expectEqual(shipId, "ship_1")
	Testkit.expectEqual(slotId, "plank_1")
end)

t:test("Надень trades neither power for a percent nor a percent for power (commit 3 amendment)", function()
	local data = fresh()
	-- sail_plain: power only; sail_fast: speed, less power. Neither beats the
	-- other in both numbers, so neither replaces the other.
	data.ships.ship_1.equipped.sail_1 = { id = "sail_plain", variant = "normal" }
	Items.add(data, "sail_fast", "normal")
	Testkit.expectEqual(Items.bestSlot(data, "sail_fast", "normal", config, DEFS), nil, "a percent for power")
	data.ships.ship_1.equipped.sail_1 = { id = "sail_fast", variant = "normal" }
	Items.add(data, "sail_plain", "normal")
	Testkit.expectEqual(Items.bestSlot(data, "sail_plain", "normal", config, DEFS), nil, "power for a percent")
	-- An empty sail slot is fine either way.
	data.ships.ship_1.equipped.sail_1 = nil
	Testkit.expectEqual(select(2, Items.bestSlot(data, "sail_plain", "normal", config, DEFS)), "sail_1")
end)

t:test("a legendary sea-1 sail stays on: a common sea-2 sail with +speed does not push it out", function()
	Testkit.expectEqual(items.sail_burlap_legend.power, 13)
	Testkit.expectEqual(items.sail_s2_common.power, 10)
	local data = fresh()
	data.ships.ship_1.equipped.sail_1 = { id = "sail_burlap_legend", variant = "normal" }
	Items.add(data, "sail_s2_common", "normal")
	Testkit.expectEqual(Items.bestSlot(data, "sail_s2_common", "normal", config, items), nil)
	-- A sea-2 legendary sail beats it in both numbers.
	Items.add(data, "sail_s2_legendary", "normal")
	Testkit.expectEqual(select(2, Items.bestSlot(data, "sail_s2_legendary", "normal", config, items)), "sail_1")
end)

t:test("crew fill empty seats, and replace only their own role", function()
	local data = fresh()
	data.ships.ship_1.equipped.crew_1 = { id = "crew_navigator", variant = "normal" }
	data.ships.ship_1.equipped.crew_2 = { id = "crew_navigator", variant = "normal" }
	Items.add(data, "crew_sailor", "normal")
	Testkit.expectEqual(
		Items.bestSlot(data, "crew_sailor", "normal", config, DEFS),
		nil,
		"a sailor never pushes out a navigator"
	)
	data.ships.ship_1.equipped.crew_2 = nil
	Testkit.expectEqual(
		select(2, Items.bestSlot(data, "crew_sailor", "normal", config, DEFS)),
		"crew_2",
		"an empty seat is fine"
	)
end)

t:test("a sailor with cargo joins, but does not replace sea 1's secret sailor (more power)", function()
	local defs = table.clone(items)
	defs.crew_sailor_cargo = {
		id = "crew_sailor_cargo",
		kind = "crew",
		role = "sailor",
		effect = "cargo",
		value = 0.05,
		power = 2,
	}
	local data = fresh()
	data.ships.ship_1.equipped.crew_1 = { id = "crew_ghost_cabin_boy", variant = "normal" }
	data.ships.ship_1.equipped.crew_2 = { id = "crew_ghost_cabin_boy", variant = "normal" }
	Items.add(data, "crew_sailor_cargo", "normal")
	Testkit.expectEqual(Items.bestSlot(data, "crew_sailor_cargo", "normal", config, defs), nil, "20 power stays")
	-- Over a common sea-1 sailor (power 2) it ties on power and wins the percent.
	data.ships.ship_1.equipped.crew_2 = { id = "crew_sailor", variant = "normal" }
	Testkit.expectEqual(select(2, Items.bestSlot(data, "crew_sailor_cargo", "normal", config, defs)), "crew_2")
end)

t:test("rounding noise in the effect value never swaps an item: a tie goes to power", function()
	local defs = {
		sail_a = { id = "sail_a", kind = "sail", effect = "sailSpeed", value = 0.3, power = 5 },
		sail_b = { id = "sail_b", kind = "sail", effect = "sailSpeed", value = 0.1, power = 1 },
	}
	local data = fresh()
	data.ships.ship_1.equipped.sail_1 = { id = "sail_a", variant = "normal" }
	Items.add(data, "sail_b", "gold")
	-- 0.1 x 3 = 0.30000000000000004 > 0.3, but it is a tie; power 3 < 5.
	Testkit.expectTrue(0.1 * 3 > 0.3, "the float noise is real")
	Testkit.expectEqual(Items.bestSlot(data, "sail_b", "gold", config, defs), nil)
end)

return t
