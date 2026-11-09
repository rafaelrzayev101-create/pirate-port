local Testkit = require("./testkit")
local VoyageRewards = require("../src/shared/logic/VoyageRewards")
local Ships = require("../src/shared/logic/Ships")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local config = require("../src/shared/data/config")

local t = Testkit.new("VoyageRewards")

local T0 = 1_800_000_000
local SCRIPTED = config.ftue.quietEvents.scriptedChest
local ITEMS = { plank_pine = { id = "plank_pine", effect = "cargo", value = 0.25, power = 0 } }
local rng = {
	NextNumber = function(_self)
		return 0.5
	end,
}

-- A sea-2 voyage of 220 bananas (gold board, cargo level 25) whose
-- departure rolled `event`, claimed at `playSeconds` of play into a
-- warehouse with room for 200.
local function claimed(event: string, playSeconds: number)
	local data = ProfileSchema.template()
	data.seaUnlocked = 2
	data.upgrades.boat.cargo = 25
	data.ships.ship_1.equipped.plank_1 = { id = "plank_pine", variant = "gold" }
	Ships.send(data, "ship_1", T0, rng, config, ITEMS, event)
	data.warehouse.banana = { units = Ships.capacity(2, config) - 200, goldUnits = 0, rainbowUnits = 0 }
	data.stats.playSeconds = playSeconds
	local ok, result = Ships.claim(data, "ship_1", Ships.readyAt(data.ships.ship_1.voyage), config)
	assert(ok, result)
	return data, result
end

t:test("first unload after 7:30: the scripted chest first, worth vMultiple x V of the whole voyage", function()
	local data, result = claimed("wooden_chest", SCRIPTED.afterSeconds)
	Testkit.expectEqual(result.moved, 200)
	Testkit.expectEqual(result.remaining, 20)
	local V = 220 * config.seas[2].baseValue
	Testkit.expectEqual(V, 1100, "V = cargo x the sea's base price, unloaded or not")
	local chests = VoyageRewards.afterClaim(data, result, rng, config)
	Testkit.expectEqual(#chests, 2)
	Testkit.expectEqual(chests[1].source, "scripted")
	Testkit.expectEqual(chests[1].chestId, SCRIPTED.chestId)
	Testkit.expectEqual(chests[1].reward.kind, "coins")
	Testkit.expectClose(chests[1].reward.amount, SCRIPTED.vMultiple * V, 1e-9)
	Testkit.expectEqual(chests[1].reward.amount, 2750, "2.5 V of 1100")
	Testkit.expectEqual(chests[1].reward.key, SCRIPTED.key)
	Testkit.expectEqual(chests[2].source, "voyage", "then the voyage's own chest")
	Testkit.expectEqual(chests[2].chestId, "wooden_chest")
end)

t:test("no scripted chest before its time, and nothing on a later unload of the same voyage", function()
	local early, earlyResult = claimed("nothing", SCRIPTED.afterSeconds - 1)
	Testkit.expectEqual(#VoyageRewards.afterClaim(early, earlyResult, rng, config), 0)

	local data, first = claimed("wooden_chest", SCRIPTED.afterSeconds)
	Testkit.expectEqual(#VoyageRewards.afterClaim(data, first, rng, config), 2)
	data.warehouse.banana.units = 0
	local ok, second = Ships.claim(data, "ship_1", T0 + 3600, config)
	Testkit.expectTrue(ok)
	Testkit.expectEqual(second.moved, 20)
	Testkit.expectEqual(#VoyageRewards.afterClaim(data, second, rng, config), 0, "chests come with the first unload")
end)

return t
