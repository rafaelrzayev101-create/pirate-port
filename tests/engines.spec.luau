-- Engines of seas 7-10 (stage 3 plan, part 5, commit 5.1): one slot from
-- sea 7's class, speed outside the masts' formula, fleet power like a sail.
local Testkit = require("./testkit")
local Budget = require("../src/shared/logic/Budget")
local Items = require("../src/shared/logic/Items")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local Ships = require("../src/shared/logic/Ships")
local config = require("../src/shared/data/config")
local eggs = require("../src/shared/data/eggs")
local items = require("../src/shared/data/items")

local T0 = 1_800_000_000
local t = Testkit.new("Engines")

local function shipOfTheLine()
	local data = ProfileSchema.template()
	data.seaUnlocked = 7
	data.ships.ship_1.class = "ship_of_the_line"
	return data
end

t:test("an engine slot only on the classes from sea 7: the ship of the line, the flagship and seas 9-10", function()
	for classId, def in config.shipClasses do
		local expected = if def.seaId >= 7 then 1 else nil
		Testkit.expectEqual(def.slots.engine, expected, classId)
	end
	-- Engines drop from sea 7 on, never before.
	for seaId = 2, 10 do
		local found = false
		for _, list in eggs[`egg_s{seaId}_basic`].pool do
			for _, itemId in list do
				found = found or items[itemId].kind == "engine"
			end
		end
		Testkit.expectEqual(found, seaId >= 7, `sea {seaId}`)
	end
	Testkit.expectEqual(items.engine_s7_common.name, "Паровой котёл")
	Testkit.expectEqual(items.engine_s7_rare.name, "Расписной паровой котёл")
end)

t:test(
	"a common steam boiler: +0.81% speed, power 31 250; a ship of the line's 3 600 s voyage -> 3 600 / 1.0081",
	function()
		local def = items.engine_s7_common
		Testkit.expectEqual(def.effect, "speed")
		Testkit.expectClose(def.value, 0.0081, 1e-12)
		Testkit.expectEqual(def.power, 31250)
		local data = shipOfTheLine()
		local ship = data.ships.ship_1
		local before = Ships.duration(data, ship, 7, config, items)
		Testkit.expectEqual(before, 3600)
		ship.equipped.engine_1 = { id = "engine_s7_common", variant = "normal" }
		Testkit.expectClose(Ships.duration(data, ship, 7, config, items), 3600 / 1.0081, 1e-9)
	end
)

t:test("the masts' boost multiplies sails, not the engine", function()
	local data = shipOfTheLine()
	local ship = data.ships.ship_1
	ship.equipped.engine_1 = { id = "engine_s7_common", variant = "normal" }
	ship.equipped.mast_1 = { id = "mast_s7_mythic", variant = "normal" }
	-- No sail: the mast boosts nothing, the engine alone counts.
	Testkit.expectClose(Ships.itemSpeed(ship, items, config), 0.0081, 1e-12)
	ship.equipped.sail_1 = { id = "sail_s7_common", variant = "normal" }
	local boost = items.mast_s7_mythic.value
	Testkit.expectClose(Ships.itemSpeed(ship, items, config), 0.0081 * (1 + boost) + 0.0081, 1e-12)
end)

t:test("an engine has no slot on a galleon: wrong_slot; «Надеть» puts it on the ship of the line", function()
	local data = shipOfTheLine()
	data.ships.ship_2 = { class = "galleon", equipped = {}, crew = {} }
	data.docks = 2
	Items.add(data, "engine_s7_common", "normal", 2)
	local ok, reason, invalid = Items.equip(data, "ship_2", "engine_1", "engine_s7_common", "normal", config, items, T0)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "wrong_slot")
	Testkit.expectEqual(invalid, true)
	local shipId, slotId = Items.slotFor(data, "engine_s7_common", "normal", config, items)
	Testkit.expectEqual(shipId, "ship_1")
	Testkit.expectEqual(slotId, "engine_1")
end)

t:test("sea 7's basic egg with engines stays within the owner's check", function()
	local ratio = Budget.checkRatio(eggs.egg_s7_basic, items, config)
	Testkit.expectTrue(ratio <= 1, `sea 7's basic egg at {ratio} of the bound`)
	-- 0.863 with engines (0.892 before them), 0.755 once boarders hold an
	-- eighth of sea 7's pool and bring no income (commit 5.2).
	Testkit.expectClose(ratio, 0.755, 1e-3)
end)

return t
