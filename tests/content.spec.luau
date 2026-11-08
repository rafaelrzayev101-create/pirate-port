local Testkit = require("./testkit")
local Validate = require("../tools/validate/Validate")

local t = Testkit.new("Content")

t:test("tools/validate finds no problems in src/shared/data", function()
	local problems = Validate.run()
	Testkit.expectEqual(#problems, 0, table.concat(problems, "; "))
end)

t:test("the validator catches a fractional fleet power at a merge tier", function()
	local items = require("../src/shared/data/items")
	local original = items.mast_spruce.power
	items.mast_spruce.power = 0.5
	local problems = Validate.run()
	items.mast_spruce.power = original
	local found = false
	for _, message in problems do
		found = found or string.find(message, "mast_spruce", 1, true) ~= nil
	end
	Testkit.expectTrue(found)
end)

t:test("the validator requires a market scope on every sea", function()
	local config = require("../src/shared/data/config")
	local original = config.seas[3].marketScope
	-- A table with nil in it would skip that case, so the cases are packed.
	local cases = table.pack(nil, "shared", 1)
	local checked = 0
	local ok, err = pcall(function()
		for index = 1, cases.n do
			local bad = cases[index]
			config.seas[3].marketScope = bad
			local found = false
			for _, message in Validate.run() do
				found = found or string.find(message, "seas[3]: marketScope", 1, true) ~= nil
			end
			Testkit.expectTrue(found, `marketScope {tostring(bad)}`)
			checked += 1
		end
	end)
	config.seas[3].marketScope = original
	Testkit.expectTrue(ok, tostring(err))
	Testkit.expectEqual(checked, 3)
	Testkit.expectEqual(#Validate.run(), 0)
end)

t:test("the validator catches broken ship classes", function()
	local config = require("../src/shared/data/config")
	local strings = require("../src/shared/data/strings")
	local classes = config.shipClasses
	-- Each case breaks one rule, expects a message containing `needle`,
	-- and is undone before the next.
	local cases = {
		{
			"a slot ladder that shrinks",
			"fewer crew slots",
			function()
				classes.brig.slots.crew = 2
			end,
			function()
				classes.brig.slots.crew = 4
			end,
		},
		{
			"a price off the gate rule",
			"shipClasses.sloop: price",
			function()
				classes.sloop.price = 2500
			end,
			function()
				classes.sloop.price = 2e3
			end,
		},
		{
			"a class below the boat's sea",
			"below the boat's sea 2",
			function()
				classes.sloop.seaId = 1
			end,
			function()
				classes.sloop.seaId = 3
			end,
		},
		{
			"two classes for one sea",
			"already has class",
			function()
				classes.brig.seaId = 3
			end,
			function()
				classes.brig.seaId = 4
			end,
		},
		{
			"a future class with a name",
			"a future class has no name",
			function()
				strings.shipClasses.future_9 = "Корабль"
			end,
			function()
				strings.shipClasses.future_9 = nil
			end,
		},
		{
			"the last sea's k apart from the one before",
			"the last sea's k",
			function()
				classes.future_10.cargoFactor = 1.5
			end,
			function()
				classes.future_10.cargoFactor = 1
			end,
		},
		{
			"the boat's k other than 1",
			"shipClasses.boat: the first class",
			function()
				classes.boat.cargoFactor = 1.1
			end,
			function()
				classes.boat.cargoFactor = 1
			end,
		},
		{
			"a class id equal to a shipyard good",
			"the same id as a shipyard good",
			function()
				classes.plank_pine = classes.flagship
			end,
			function()
				classes.plank_pine = nil
			end,
		},
		{
			"a name with no class",
			"strings.shipClasses.dinghy",
			function()
				strings.shipClasses.dinghy = "Шлюпка"
			end,
			function()
				strings.shipClasses.dinghy = nil
			end,
		},
		{
			"sails apart from masts",
			"a sail per mast",
			function()
				classes.galleon.slots.sail = 2
			end,
			function()
				classes.galleon.slots.sail = 3
			end,
		},
	}
	for _, case in cases do
		local label, needle, break_, undo = case[1], case[2], case[3], case[4]
		local ok, err = pcall(function()
			break_()
			local found = false
			for _, message in Validate.run() do
				found = found or string.find(message, needle, 1, true) ~= nil
			end
			Testkit.expectTrue(found, `{label}: no "{needle}"`)
		end)
		undo()
		Testkit.expectTrue(ok, `{label}: {tostring(err)}`)
	end
	Testkit.expectEqual(#Validate.run(), 0, "every case undone")
end)

return t
