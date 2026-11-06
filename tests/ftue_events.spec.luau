local Testkit = require("./testkit")
local FtueEvents = require("../src/shared/logic/FtueEvents")
local Rewards = require("../src/shared/logic/Rewards")
local Ships = require("../src/shared/logic/Ships")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local config = require("../src/shared/data/config")
local items = require("../src/shared/data/items")
local eggs = require("../src/shared/data/eggs")

local t = Testkit.new("FtueEvents")

local QUIET = config.ftue.quietEvents
-- Would roll a rainbow mutation (the last 0.4% of the table).
local luckyRng = {
	NextNumber = function(_self)
		return 0.999
	end,
}

t:test("departures roll nothing before untilSeconds and as usual after", function()
	local data = ProfileSchema.template()
	data.stats.playSeconds = QUIET.untilSeconds - 1
	local forced = FtueEvents.forcedDeparture(data, config)
	Testkit.expectEqual(forced, "nothing")
	Ships.send(data, "ship_1", 0, luckyRng, config, items, forced)
	Testkit.expectEqual(data.ships.ship_1.voyage.event, "nothing")
	Testkit.expectEqual(data.chestPity, 0, "a forced quiet departure leaves chest pity alone")
	data.stats.playSeconds = QUIET.untilSeconds
	Testkit.expectEqual(FtueEvents.forcedDeparture(data, config), nil)
end)

t:test("the scripted chest is due from afterSeconds and pays vMultiple x V once", function()
	local data = ProfileSchema.template()
	data.stats.playSeconds = QUIET.scriptedChest.afterSeconds - 1
	Testkit.expectEqual(FtueEvents.scriptedChest(data, 400, config), nil)
	data.stats.playSeconds = QUIET.scriptedChest.afterSeconds
	local chestId, reward = FtueEvents.scriptedChest(data, 400, config)
	Testkit.expectEqual(chestId, QUIET.scriptedChest.chestId)
	Testkit.expectClose((reward :: any).amount, QUIET.scriptedChest.vMultiple * 400, 1e-9)
	local ctx = { rng = luckyRng, cfg = config, eggs = eggs, items = items, now = 0 }
	Testkit.expectTrue(Rewards.grant(data, reward, ctx))
	Testkit.expectEqual(FtueEvents.scriptedChest(data, 400, config), nil, "given once")
end)

t:test("a slow player still gets it: the condition is time, not a voyage number", function()
	local data = ProfileSchema.template()
	data.stats.voyages = 1
	data.stats.playSeconds = QUIET.scriptedChest.afterSeconds + 300
	Testkit.expectEqual(FtueEvents.scriptedChest(data, 100, config), QUIET.scriptedChest.chestId)
end)

return t
