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

return t
