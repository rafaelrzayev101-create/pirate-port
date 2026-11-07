local Testkit = require("./testkit")
local FtueEvents = require("../src/shared/logic/FtueEvents")
local Rewards = require("../src/shared/logic/Rewards")
local Ships = require("../src/shared/logic/Ships")
local Items = require("../src/shared/logic/Items")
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

local function queueRng(values: { number })
	local index = 0
	return {
		NextNumber = function(_self)
			index += 1
			return values[math.min(index, #values)]
		end,
	}
end

t:test("free egg: not ready is invalid, ready gives one rare find, a repeat is refused", function()
	local data = ProfileSchema.template()
	local ok, reason, invalid = FtueEvents.claimFreeEgg(data, queueRng({ 0.5 }), config, eggs, items, 0)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "reward_not_ready")
	Testkit.expectEqual(invalid, true, "an unavailable step strikes")

	data.rewards.free_egg = "ready"
	local pityBefore = ProfileSchema.deepCopy(data.pity)
	local opened, result = FtueEvents.claimFreeEgg(data, queueRng({ 0.5 }), config, eggs, items, 0)
	Testkit.expectTrue(opened)
	Testkit.expectEqual(result.rarity, config.ftue.freeEgg.rarity)
	Testkit.expectEqual(Items.count(data, result.itemId, "normal"), 1, "exactly one find")
	Testkit.expectEqual(data.rewards.free_egg, "claimed")
	Testkit.expectEqual(data.coins, 0, "free")
	for eggId, count in data.pity do
		Testkit.expectEqual(count, pityBefore[eggId] or 0, `no pity change for {eggId}`)
	end

	local again, why, bad = FtueEvents.claimFreeEgg(data, queueRng({ 0.5 }), config, eggs, items, 0)
	Testkit.expectEqual(again, false)
	Testkit.expectEqual(why, "already_claimed")
	Testkit.expectEqual(bad, nil, "a repeat is a game refusal, no strike")
	Testkit.expectEqual(Items.count(data, result.itemId, "normal"), 1)
end)

t:test("free egg survives a rejoin in the ready state and is given once", function()
	local data = ProfileSchema.template()
	data.rewards.free_egg = "ready"
	local _, rejoined = ProfileSchema.migrate(ProfileSchema.deepCopy(data))
	Testkit.expectEqual(rejoined.rewards.free_egg, "ready", "still waiting after the rejoin")
	Testkit.expectTrue((FtueEvents.claimFreeEgg(rejoined, queueRng({ 0.5 }), config, eggs, items, 0)))
	local _, again = ProfileSchema.migrate(ProfileSchema.deepCopy(rejoined))
	Testkit.expectEqual((FtueEvents.claimFreeEgg(again, queueRng({ 0.5 }), config, eggs, items, 0)), false)
end)

return t
