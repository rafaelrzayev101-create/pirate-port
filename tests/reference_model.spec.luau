-- The class-aware reference player (tools/sim/ReferenceModel.luau; stage 3
-- plan, part 1, decision 5): a returned ship's first part of cargo is sold,
-- then the rebuild is decided, then the ship sails -- claim, sell, rebuild,
-- send, as in the game.
local Testkit = require("./testkit")
local CostCurve = require("../src/shared/logic/CostCurve")
local config = require("../src/shared/data/config")
local ReferenceModel = require("../tools/sim/ReferenceModel")

local t = Testkit.new("ReferenceModel")

local function oneRun(log: { string })
	return ReferenceModel.run({
		costFn = function(level, seaIndex)
			return CostCurve.upgradePrice(level, seaIndex, config.costCurve)
		end,
		resetLevelsPerSea = true,
		canPurchase = true,
		events = false,
		seedBase = 222,
		trials = 1,
		lastSea = 3,
		cfg = config,
		log = log,
	})
end

local function parse(line: string): (string, string, number)
	local kind, what, at = string.match(line, "^(%a+) (%S+) ([%d%.]+)$")
	return kind :: string, what :: string, tonumber(at) :: number
end

t:test("the reference sells, then rebuilds, then sends: the first sloop", function()
	local log = {}
	oneRun(log)
	local rebuildAt = nil
	for index, line in log do
		local kind, what, at = parse(line)
		if kind == "rebuild" then
			Testkit.expectEqual(what, "sloop")
			rebuildAt = index
			-- Before it, at the same moment: a sale of the boat's bananas.
			local prevKind, prevWhat, prevAt = parse(log[index - 1])
			Testkit.expectEqual(prevKind, "sell", "the line before the rebuild")
			Testkit.expectEqual(prevWhat, "2")
			Testkit.expectClose(prevAt, at, 1e-9)
			-- After it, at the same moment: the rebuilt ship sails to sea 3.
			local nextKind, nextWhat, nextAt = parse(log[index + 1])
			Testkit.expectEqual(nextKind, "depart", "the line after the rebuild")
			Testkit.expectEqual(nextWhat, "3")
			Testkit.expectClose(nextAt, at, 1e-9)
			break
		end
	end
	Testkit.expectTrue(rebuildAt ~= nil, "a sloop is built in sea 3")
end)

t:test("the first boat leaves for sea 1 at 0", function()
	local log = {}
	oneRun(log)
	Testkit.expectEqual(log[1], "depart 1 0.000")
end)

return t
