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

return t
