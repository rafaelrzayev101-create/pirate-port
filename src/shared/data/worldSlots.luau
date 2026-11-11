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
		-- Sail: named for later use. Flag: the book's flag recolours it;
		-- Figurehead: shown with the book's figurehead (commit H), else one
		-- of code on the Hull's bow.
		Boat_1 = {
			required = { "Hull" },
			optional = { "HullTrim", "Sail", "Flag", "Figurehead" },
			primaryPart = "Hull",
		},
		-- The classes of seas 3+ (stage 3 plan, part 1, decision 4); the
		-- same parts as the boat. Without a model a ship from simple parts.
		Ship_sloop = {
			required = { "Hull" },
			optional = { "HullTrim", "Sail", "Flag", "Figurehead" },
			primaryPart = "Hull",
		},
		Ship_brig = {
			required = { "Hull" },
			optional = { "HullTrim", "Sail", "Flag", "Figurehead" },
			primaryPart = "Hull",
		},
		Ship_frigate = {
			required = { "Hull" },
			optional = { "HullTrim", "Sail", "Flag", "Figurehead" },
			primaryPart = "Hull",
		},
		Ship_galleon = {
			required = { "Hull" },
			optional = { "HullTrim", "Sail", "Flag", "Figurehead" },
			primaryPart = "Hull",
		},
		Ship_ship_of_the_line = {
			required = { "Hull" },
			optional = { "HullTrim", "Sail", "Flag", "Figurehead" },
			primaryPart = "Hull",
		},
		Ship_flagship = {
			required = { "Hull" },
			optional = { "HullTrim", "Sail", "Flag", "Figurehead" },
			primaryPart = "Hull",
		},
	},
	-- The town: every model whose name starts with this, placed once at
	-- its own saved position.
	townPrefix = "House_",
}

return worldSlots
