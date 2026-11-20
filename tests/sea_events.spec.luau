-- A sea's event on its first entry (SPEC_SYSTEMS §6.4; stage 3 plan,
-- part 3, decision 2), the caravan and aurora boosts.
local Testkit = require("./testkit")
local Departures = require("../src/shared/logic/Departures")
local Gates = require("../src/shared/logic/Gates")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local Rewards = require("../src/shared/logic/Rewards")
local SeaEvents = require("../src/shared/logic/SeaEvents")
local Ships = require("../src/shared/logic/Ships")
local VoyageEvents = require("../src/shared/logic/VoyageEvents")
local VoyageRewards = require("../src/shared/logic/VoyageRewards")
local Warehouse = require("../src/shared/logic/Warehouse")
local config = require("../src/shared/data/config")
local items = require("../src/shared/data/items")
local eggs = require("../src/shared/data/eggs")

local t = Testkit.new("SeaEvents")

local QUIET_UNTIL = config.ftue.quietEvents.untilSeconds
local T0 = 1_800_000_000

local function fixedRng(value: number)
	return {
		NextNumber = function(_self)
			return value
		end,
	}
end

local function ctx(now: number, seaId: number?)
	return { rng = fixedRng(0.5), cfg = config, eggs = eggs, items = items, now = now, seaId = seaId }
end

-- Opens gates up to `lastSea` in order, paying for each.
local function openTo(data, lastSea: number)
	for seaId = data.seaUnlocked + 1, lastSea do
		data.coins += config.seas[seaId].gateCostToEnter
		Testkit.expectTrue(Gates.unlock(data, seaId, config), `gate {seaId}`)
	end
end

-- Grants every chest of a claim the way VoyageService does; returns them.
local function claimAll(data, shipId: string, now: number)
	local ok, result = Ships.claim(data, shipId, now, config)
	Testkit.expectTrue(ok, `claim {shipId}: {tostring(result)}`)
	local chests = VoyageRewards.afterClaim(data, result, fixedRng(0.5), config)
	for _, chest in chests do
		Rewards.grant(data, chest.reward, ctx(now, chest.seaId or result.seaId))
	end
	return chests
end

local function firstEntry(chests): { string }
	local ids = {}
	for _, chest in chests do
		if chest.source == "first_entry" then
			table.insert(ids, chest.chestId)
		end
	end
	return ids
end

-- Sends ship_1 and claims it once it is back; returns the claim's chests.
local function voyage(data, now: number)
	Testkit.expectTrue(Ships.send(data, "ship_1", now, fixedRng(0.5), config, items, "nothing"))
	local back = now + data.ships.ship_1.voyage.duration
	return claimAll(data, "ship_1", back), back
end

t:test("seas 2-7 have an event, seas 1 and 8 none; the gate marks it waiting", function()
	Testkit.expectEqual(SeaEvents.eventOf(1, config), nil)
	Testkit.expectEqual(SeaEvents.eventOf(8, config), nil)
	for seaId = 2, 7 do
		local eventId = SeaEvents.eventOf(seaId, config)
		Testkit.expectTrue(eventId ~= nil and config.seaEvents[eventId] ~= nil, `sea {seaId}`)
	end
	local data = ProfileSchema.template()
	openTo(data, 3)
	Testkit.expectEqual(data.rewards.first_entry_s1, nil)
	Testkit.expectEqual(data.rewards.first_entry_s2, "ready")
	Testkit.expectEqual(data.rewards.first_entry_s3, "ready")
	Testkit.expectEqual(data.rewards.first_entry_s4, nil)
end)

t:test("a refused gate marks nothing", function()
	local data = ProfileSchema.template()
	Testkit.expectEqual(select(2, Gates.unlock(data, 2, config)), "not_enough_coins")
	Testkit.expectEqual(data.rewards.first_entry_s2, nil)
end)

t:test("the rewards: an item at least rare of the sea's pool, 5% of the next gate, the caravan", function()
	local monkey = SeaEvents.reward(2, config)
	Testkit.expectEqual(monkey.kind, "randomItem")
	Testkit.expectEqual(monkey.minRarity, "rare")
	Testkit.expectEqual(monkey.key, "first_entry_s2")
	Testkit.expectEqual(SeaEvents.reward(3, config).amount, 5000)
	Testkit.expectEqual(SeaEvents.reward(5, config).amount, 500000)
	local caravan = SeaEvents.reward(4, config)
	Testkit.expectEqual(caravan.boost, "caravan")
	Testkit.expectEqual(caravan.mult, 3)
	Testkit.expectEqual(caravan.durationMinutes, 2)
	Testkit.expectEqual(caravan.nextGateShare, nil)

	-- The monkey's item comes from sea 2's basic egg, at least rare.
	local data = ProfileSchema.template()
	local ok, parts = Rewards.grant(data, monkey, ctx(T0, 2))
	Testkit.expectTrue(ok)
	local itemId = parts[1].itemId
	local pool = eggs.egg_s2_basic.pool
	local found = nil
	for rarity, list in pool do
		if table.find(list, itemId) ~= nil then
			found = rarity
		end
	end
	Testkit.expectTrue(found ~= nil, `{itemId} is in sea 2's basic egg`)
	Testkit.expectTrue(
		table.find({ "rare", "epic", "legendary", "mythic", "secret" }, found :: string) ~= nil,
		`{itemId} is {found}`
	)
end)

t:test("gates 2 and 3 before 10:00: the events wait, then come one per claim", function()
	local data = ProfileSchema.template()
	data.stats.playSeconds = 180
	openTo(data, 3)
	Testkit.expectEqual(SeaEvents.due(data, config), nil, "nothing due in the first ten minutes")
	-- A claim at 9:59: no event.
	data.stats.playSeconds = QUIET_UNTIL - 1
	local chests, now = voyage(data, T0)
	Testkit.expectEqual(#firstEntry(chests), 0)
	-- The first claim after 10:00: sea 2's, not sea 3's.
	data.stats.playSeconds = QUIET_UNTIL
	chests, now = voyage(data, now)
	Testkit.expectEqual(table.concat(firstEntry(chests), ","), "monkey_find")
	Testkit.expectEqual(data.rewards.first_entry_s2, "claimed")
	Testkit.expectEqual(data.rewards.first_entry_s3, "ready")
	-- The next claim: sea 3's 5 000 coins.
	local coinsBefore = data.coins
	chests, now = voyage(data, now)
	Testkit.expectEqual(table.concat(firstEntry(chests), ","), "giant_oyster")
	Testkit.expectEqual(data.coins - coinsBefore, 5000)
	Testkit.expectEqual(data.rewards.first_entry_s3, "claimed")
	-- And then none.
	chests = voyage(data, now)
	Testkit.expectEqual(#firstEntry(chests), 0)
end)

t:test("the event card comes last in the claim, after the voyage's chest", function()
	local data = ProfileSchema.template()
	data.stats.playSeconds = QUIET_UNTIL
	data.rewards[config.ftue.quietEvents.scriptedChest.key] = "claimed"
	openTo(data, 2)
	Testkit.expectTrue(Ships.send(data, "ship_1", T0, fixedRng(0.5), config, items, "silver_chest"))
	local chests = claimAll(data, "ship_1", T0 + data.ships.ship_1.voyage.duration)
	Testkit.expectEqual(#chests, 2)
	Testkit.expectEqual(chests[1].source, "voyage")
	Testkit.expectEqual(chests[2].source, "first_entry")
	Testkit.expectEqual(chests[2].seaId, 2)
end)

t:test("after 10:00 the gate's event is due at once", function()
	local data = ProfileSchema.template()
	data.stats.playSeconds = QUIET_UNTIL + 600
	openTo(data, 3)
	-- ProgressService grants one due event per gate; with gates 2 and 3
	-- bought after 10:00 each gate takes its own.
	Testkit.expectEqual(SeaEvents.due(data, config), 2)
	Rewards.grant(data, SeaEvents.reward(2, config), ctx(T0, 2))
	Testkit.expectEqual(SeaEvents.due(data, config), 3)
	Testkit.expectTrue(Rewards.grant(data, SeaEvents.reward(3, config), ctx(T0, 3)))
	Testkit.expectEqual(SeaEvents.due(data, config), nil)
	local again = Rewards.grant(data, SeaEvents.reward(3, config), ctx(T0, 3))
	Testkit.expectEqual(again, false, "a second grant is refused by its key")
end)

t:test("left before the claim: the event comes after the rejoin, once", function()
	local data = ProfileSchema.template()
	data.stats.playSeconds = QUIET_UNTIL + 60
	data.stats.voyages = 1
	openTo(data, 2)
	-- The ship goes out as the player leaves (Departures.beforeRelease).
	local sent = Departures.beforeRelease(data, T0, fixedRng(0.5), config, items)
	Testkit.expectEqual(table.concat(sent, ","), "ship_1")
	Testkit.expectEqual(data.rewards.first_entry_s2, "ready", "still waiting at the leave")
	-- The rejoin: the profile is saved and migrated, session state dropped.
	local _, rejoined = ProfileSchema.migrate(ProfileSchema.deepCopy(data))
	local back = T0 + rejoined.ships.ship_1.voyage.duration + 3600
	local chests = claimAll(rejoined, "ship_1", back)
	Testkit.expectEqual(table.concat(firstEntry(chests), ","), "monkey_find")
	-- Another rejoin: no repeat.
	local _, again = ProfileSchema.migrate(ProfileSchema.deepCopy(rejoined))
	Testkit.expectTrue(Ships.send(again, "ship_1", back, fixedRng(0.5), config, items, "nothing"))
	chests = claimAll(again, "ship_1", back + again.ships.ship_1.voyage.duration)
	Testkit.expectEqual(#firstEntry(chests), 0)
end)

t:test("the caravan over x2 coins for 30 minutes: x3 for 2 minutes, then x2 until the old end", function()
	local data = ProfileSchema.template()
	data.flags.ftueBoostEnded = true
	Rewards.grant(data, { kind = "boost", boost = "coins", mult = 2, durationMinutes = 30 }, ctx(T0))
	local coinsEnd = data.boosts.coins.expiresAt
	Testkit.expectTrue(Rewards.grant(data, SeaEvents.reward(4, config), ctx(T0 + 60)))
	Testkit.expectEqual(data.boosts.coins.expiresAt, coinsEnd, "the coins boost is not stretched")
	Testkit.expectEqual(data.boosts.coins.mult, 2)
	Testkit.expectEqual(Warehouse.saleMultiplier(data, 4, T0 + 60, config), 3)
	Testkit.expectEqual(Warehouse.saleMultiplier(data, 4, T0 + 60 + 119, config), 3)
	Testkit.expectEqual(Warehouse.saleMultiplier(data, 4, T0 + 60 + 120, config), 2)
	Testkit.expectEqual(Warehouse.saleMultiplier(data, 4, coinsEnd - 1, config), 2)
	Testkit.expectEqual(Warehouse.saleMultiplier(data, 4, coinsEnd, config), 1)
end)

t:test("a coins boost bigger than the caravan stays", function()
	local data = ProfileSchema.template()
	data.flags.ftueBoostEnded = true
	data.boosts.coins = { mult = 5, expiresAt = T0 + 600 }
	data.boosts.caravan = { mult = 3, expiresAt = T0 + 120 }
	Testkit.expectEqual(Warehouse.saleMultiplier(data, 4, T0, config), 5)
end)

t:test("the aurora: mutation chances x2 (3.8% / 0.8% / nothing 87.7%) on three departures, then back", function()
	local chances = VoyageEvents.chances(config, 2)
	Testkit.expectClose(chances.golden_mutation, 0.038, 1e-12)
	Testkit.expectClose(chances.rainbow_mutation, 0.008, 1e-12)
	Testkit.expectClose(chances.nothing, 0.877, 1e-12)
	local sum = 0
	for _, chance in chances do
		sum += chance
	end
	Testkit.expectClose(sum, 1, 1e-12)
	Testkit.expectEqual(VoyageEvents.chances(config, 1), config.voyage.eventChances)
	Testkit.expectEqual(config.voyage.eventChances.golden_mutation, 0.019, "the table itself unchanged")

	-- A roll of 0.993 is golden at x1 (0.977-0.996) and rainbow at x2
	-- (0.992-1). Sends past the first ten minutes roll as usual. Sea 7's
	-- event grants three departures (owner's answer 6), however much time
	-- passes between them.
	local data = ProfileSchema.template()
	data.stats.playSeconds = QUIET_UNTIL
	Testkit.expectTrue(Rewards.grant(data, SeaEvents.reward(7, config), ctx(T0)))
	Testkit.expectEqual(data.boosts.aurora.departuresLeft, 3)
	Testkit.expectEqual(data.boosts.aurora.mult, 2)
	for index = 1, 3 do
		Ships.send(data, "ship_1", T0 + index * 86400, fixedRng(0.993), config, items)
		Testkit.expectEqual(data.ships.ship_1.voyage.event, "rainbow_mutation", `departure {index}`)
		Testkit.expectEqual(data.boosts.aurora.departuresLeft, 3 - index)
		data.ships.ship_1.voyage = nil
	end
	Ships.send(data, "ship_1", T0, fixedRng(0.993), config, items)
	Testkit.expectEqual(data.ships.ship_1.voyage.event, "golden_mutation", "the fourth departure")
	Testkit.expectEqual(data.boosts.aurora.departuresLeft, 0, "never below 0")
end)

t:test("a forced departure doesn't spend the aurora; a second aurora adds its departures", function()
	local data = ProfileSchema.template()
	data.stats.playSeconds = QUIET_UNTIL
	data.boosts.aurora = { mult = 2, departuresLeft = 1 }
	Ships.send(data, "ship_1", T0, fixedRng(0.993), config, items, "nothing")
	Testkit.expectEqual(data.boosts.aurora.departuresLeft, 1, "a Studio-forced event rolls nothing")
	Testkit.expectTrue(Rewards.grant(data, SeaEvents.reward(7, config), ctx(T0)))
	Testkit.expectEqual(data.boosts.aurora.departuresLeft, 4)
end)

-- One aurora rule (stage 4 plan, `refactor(ships): one aurora rule`): the
-- Studio check's table and the roll read the same Ships.auroraMult, and
-- only a departure that rolls spends it.
local function sameChances(actual, expected, message: string)
	for outcome, chance in expected do
		Testkit.expectClose(actual[outcome], chance, 1e-12, `{message}: {outcome}`)
	end
	for outcome in actual do
		Testkit.expectTrue(expected[outcome] ~= nil, `{message}: extra {outcome}`)
	end
end

t:test("one aurora rule: chancesNow shows what the next send rolls, and only the send spends it", function()
	local data = ProfileSchema.template()
	data.stats.playSeconds = QUIET_UNTIL
	data.boosts.aurora = { mult = 2, departuresLeft = 1 }
	Testkit.expectEqual(Ships.auroraMult(data), 2)
	local _, storm = Departures.chancesNow(data, config, 4)
	sameChances(storm, VoyageEvents.chances(config, 2, 4), "the aurora's x2 under a storm's x4")
	-- The plan's numbers (S2b): nothing 0.508, golden 0.152, rainbow 0.032.
	Testkit.expectClose((storm :: any).nothing, 0.508, 1e-9)
	Testkit.expectClose((storm :: any).golden_mutation, 0.152, 1e-9)
	Testkit.expectClose((storm :: any).rainbow_mutation, 0.032, 1e-9)
	local _, calm = Departures.chancesNow(data, config, 1)
	sameChances(calm, VoyageEvents.chances(config, 2, 1), "the aurora's x2, calm")
	Testkit.expectEqual(data.boosts.aurora.departuresLeft, 1, "chancesNow only reads")
	-- 0.993 is rainbow in the calm table at x2 and golden at x1.
	Ships.send(data, "ship_1", T0, fixedRng(0.993), config, items)
	Testkit.expectEqual(data.ships.ship_1.voyage.event, "rainbow_mutation", "the send rolled the table shown")
	Testkit.expectEqual(data.boosts.aurora.departuresLeft, 0)
	Testkit.expectEqual(Ships.auroraMult(data), 1, "spent: back to 1, though mult stays 2")
	local _, after = Departures.chancesNow(data, config, 1)
	sameChances(after, VoyageEvents.chances(config, 1, 1), "after the aurora")
	data.boosts.aurora = nil
	Testkit.expectEqual(Ships.auroraMult(data), 1, "a profile without the boost")
end)

t:test("the golden galleon: a chest of 10 M of sea 6 in coins, 10 415 625", function()
	local data = ProfileSchema.template()
	data.stats.playSeconds = QUIET_UNTIL
	data.seaUnlocked = 5
	openTo(data, 6)
	local before = data.coins
	local reward = SeaEvents.reward(6, config)
	Testkit.expectEqual(reward.kind, "coins")
	Testkit.expectClose(reward.amount, 10415625, 1e-6)
	Testkit.expectEqual(reward.offVoyageChest, nil)
	Testkit.expectTrue(Rewards.grant(data, reward, ctx(T0)))
	Testkit.expectEqual(data.coins - before, 10415625)
	Testkit.expectEqual(data.rewards.first_entry_s6, "claimed")
end)

t:test("the aurora survives a rejoin and covers the send on leave", function()
	local data = ProfileSchema.template()
	data.stats.playSeconds = QUIET_UNTIL
	data.stats.voyages = 1
	data.boosts.aurora = { mult = 2, departuresLeft = 2 }
	local _, rejoined = ProfileSchema.migrate(ProfileSchema.deepCopy(data))
	Testkit.expectEqual(rejoined.boosts.aurora.departuresLeft, 2)
	Testkit.expectEqual(rejoined.boosts.aurora.mult, 2)
	Departures.beforeRelease(rejoined, T0 + 60, fixedRng(0.993), config, items)
	Testkit.expectEqual(rejoined.ships.ship_1.voyage.event, "rainbow_mutation")
	Testkit.expectEqual(rejoined.boosts.aurora.departuresLeft, 1, "the send on leave spends one")
end)

return t
