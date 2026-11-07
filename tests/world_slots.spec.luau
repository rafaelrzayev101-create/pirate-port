local Testkit = require("./testkit")
local WorldSlots = require("../src/shared/logic/WorldSlots")
local worldSlots = require("../src/shared/data/worldSlots")

local t = Testkit.new("WorldSlots")

t:test("every plot slot is in the build order once, and no part name is required twice", function()
	local inOrder = {}
	for _, name in worldSlots.plotOrder do
		Testkit.expectTrue(worldSlots.plot[name] ~= nil, `{name} in plotOrder has no slot`)
		Testkit.expectEqual(inOrder[name], nil, `{name} twice in plotOrder`)
		inOrder[name] = true
	end
	for name in worldSlots.plot do
		Testkit.expectTrue(inOrder[name], `{name} is missing from plotOrder`)
	end
	local seen = {}
	for _, group in { worldSlots.plot, worldSlots.boats } do
		for slot, def in group do
			Testkit.expectTrue(string.sub(slot, 1, #worldSlots.townPrefix) ~= worldSlots.townPrefix)
			for _, part in def.required do
				Testkit.expectEqual(seen[part], nil, `{part} required by {seen[part]} and {slot}`)
				seen[part] = slot
			end
		end
	end
end)

t:test("kindOf tells plot, boat and town models apart", function()
	Testkit.expectEqual(WorldSlots.kindOf("Dock", worldSlots), "plot")
	Testkit.expectEqual(WorldSlots.kindOf("Boat_1", worldSlots), "boat")
	Testkit.expectEqual(WorldSlots.kindOf("House_tavern", worldSlots), "town")
	Testkit.expectEqual(WorldSlots.kindOf("House_", worldSlots), nil, "a prefix alone is no house")
	Testkit.expectEqual(WorldSlots.kindOf("Lighthouse", worldSlots), nil)
end)

t:test("missing lists the required parts a model lacks, sorted", function()
	local present = { Dock1 = true, NameSign = true, Deck = true }
	local missing = WorldSlots.missing("Dock", present, worldSlots)
	Testkit.expectEqual(#missing, 2)
	Testkit.expectEqual(missing[1], "Dock2")
	Testkit.expectEqual(missing[2], "Dock2Site")
	Testkit.expectEqual(#WorldSlots.missing("House_inn", {}, worldSlots), 0, "town models need nothing")
	Testkit.expectEqual(WorldSlots.missing("Boat_1", {}, worldSlots)[1], "Hull")
end)

t:test("slotOf names the plot slot that holds a required part", function()
	Testkit.expectEqual(WorldSlots.slotOf("CratePile", worldSlots), "Warehouse")
	Testkit.expectEqual(WorldSlots.slotOf("Dock1", worldSlots), "Dock")
	Testkit.expectEqual(WorldSlots.slotOf("ConveyorEnd", worldSlots), "Conveyor")
	Testkit.expectEqual(WorldSlots.slotOf("Hull", worldSlots), nil, "boats are not plot slots")
	Testkit.expectEqual(WorldSlots.slotOf("BossSpot", worldSlots), nil, "plot anchors are in Anchors")
end)

return t
