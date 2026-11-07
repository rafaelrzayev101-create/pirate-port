-- World slots (docs/WORLD_SLOTS.md): the hand-made models PortBuilder puts
-- into the world, and the named parts inside each that the code attaches
-- to. A model in assets/ (ServerStorage.Assets) with a slot's name replaces
-- that slot's code-built placeholder. tools/validate checks assets/ against
-- the same lists.

local worldSlots = {
	-- On every plot: built around the scene origin (sea toward +Z) and
	-- placed with PivotTo(plot.origin * model:GetPivot()).
	plotOrder = { "Dock", "Warehouse", "Conveyor", "Shipyard" },
	plot = {
		Dock = { required = { "Dock1", "Dock2", "Dock2Site", "NameSign" } },
		Warehouse = { required = { "CratePile" } },
		Conveyor = { required = { "ConveyorStart", "ConveyorEnd" } },
		Shipyard = { required = { "Counter" } },
	},
	-- One model per ship of the class, placed with its pivot on its dock.
	boats = {
		-- Sail and Flag: named for later use, no code reads them yet.
		Boat_1 = { required = { "Hull" }, optional = { "HullTrim", "Sail", "Flag" }, primaryPart = "Hull" },
	},
	-- The town: every model whose name starts with this, placed once at
	-- its own saved position.
	townPrefix = "House_",
}

return worldSlots
