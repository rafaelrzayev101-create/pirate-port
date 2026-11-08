-- Slot ids and kinds (src/shared/logic/Slots), built once per class's
-- slot table and checked against its counts on every use.
local Testkit = require("./testkit")
local Slots = require("../src/shared/logic/Slots")
local config = require("../src/shared/data/config")

local t = Testkit.new("Slots")

t:test("ids in kind order then n; kinds by id; unknown ids none", function()
	Testkit.expectEqual(
		table.concat(Slots.ids("boat", config), ","),
		"cannon_1,cannon_2,crew_1,crew_2,mast_1,plank_1,sail_1"
	)
	Testkit.expectEqual(Slots.kindOf("boat", "cannon_2", config), "cannon")
	Testkit.expectEqual(Slots.kindOf("boat", "cannon_3", config), nil)
	Testkit.expectEqual(Slots.kindOf("boat", "engine_1", config), nil)
	Testkit.expectEqual(Slots.kindOf("boat", 7 :: any, config), nil)
	-- Only the canonical id: "crew_01" used to read as crew slot 1, a
	-- second key for the same seat (a phantom slot).
	Testkit.expectEqual(Slots.kindOf("boat", "crew_01", config), nil)
	Testkit.expectEqual(Slots.kindOf("boat", "cannon_001", config), nil)
	Testkit.expectEqual(Slots.kindOf("boat", "crew_1 ", config), nil)
	Testkit.expectEqual(Slots.kindOf("no_class", "mast_1", config), nil)
end)

t:test("a changed slot table is built again; the shared list can't be changed", function()
	local cfg = table.clone(config)
	cfg.shipClasses = table.clone(config.shipClasses)
	cfg.shipClasses.boat = table.clone(config.shipClasses.boat)
	cfg.shipClasses.boat.slots = table.clone(config.shipClasses.boat.slots)
	Testkit.expectEqual(#Slots.ids("boat", cfg), 7)
	cfg.shipClasses.boat.slots.cannon = 3
	Testkit.expectEqual(#Slots.ids("boat", cfg), 8)
	Testkit.expectEqual(Slots.kindOf("boat", "cannon_3", cfg), "cannon")
	cfg.shipClasses.boat.slots.engine = 1
	Testkit.expectEqual(Slots.kindOf("boat", "engine_1", cfg), "engine")
	cfg.shipClasses.boat.slots.engine = nil
	Testkit.expectEqual(Slots.kindOf("boat", "engine_1", cfg), nil)
	local ok = pcall(function()
		table.insert(Slots.ids("boat", config), "x_1")
	end)
	Testkit.expectEqual(ok, false, "the list is frozen")
end)

return t
