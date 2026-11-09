-- The bosses of seas 2-7 (owner's answer 7, stage 3 plan, commit E): the
-- requirement, the opening, the first win and the daily repeat.
local Testkit = require("./testkit")
local Boss = require("../src/shared/logic/Boss")
local Gates = require("../src/shared/logic/Gates")
local Items = require("../src/shared/logic/Items")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local Rewards = require("../src/shared/logic/Rewards")
local config = require("../src/shared/data/config")
local eggs = require("../src/shared/data/eggs")
local items = require("../src/shared/data/items")

local t = Testkit.new("Bosses")

local T0 = 1_800_000_000 -- any moment; days are UTC days (Boss.dayOf)
local DAY = Boss.DAY_SECONDS

local function fixedRng(value: number)
	return {
		NextNumber = function(_self)
			return value
		end,
	}
end

-- Sea 3 open, the sea-2 boss available, a fleet strong enough for it.
local function readyForMonkeyKing()
	local data = ProfileSchema.template()
	data.seaUnlocked = 3
	data.docks = 2
	data.ships.ship_2 = { class = "boat", equipped = {}, crew = {} }
	data.stats.playSeconds = 2000
	data.bosses.monkey_king = "available"
	data.ships.ship_1.equipped.cannon_1 = { id = "cannon_s3_common", variant = "normal" } -- 100
	return data
end

local function grant(data, reward, now: number, seaId: number)
	return Rewards.grant(
		data,
		reward,
		{ rng = fixedRng(0.5), cfg = config, eggs = eggs, items = items, now = now, seaId = seaId }
	)
end

t:test(
	"requirements: the sea's class in its weakest commons, 80 / 450 / 4 000 / 22 500 / 162 500 / 1 031 250",
	function()
		local expected = {
			monkey_king = 80,
			giant_moray = 450,
			trading_flagship = 4000,
			coastal_fortress = 22500,
			galleon_admiral = 162500,
			-- 1 000 000 and the engine slot's weakest common, 31 250 (commit 5.1).
			ice_leviathan = 1031250,
		}
		for bossId, need in expected do
			Testkit.expectEqual(Boss.requiredPower(config.bosses[bossId], config, items), need, bossId)
		end
		Testkit.expectEqual(Boss.requiredPower(config.bosses.old_crab, config, items), 3)
	end
)

t:test("a sea's boss opens T(n) of play after its gate; sea 2's not before 11:00", function()
	local data = ProfileSchema.template()
	data.coins = 1e6
	data.stats.playSeconds = 181
	Gates.unlock(data, 2, config)
	Testkit.expectEqual(data.stats.seaEnteredAt.s2, 181)
	local monkey = config.bosses.monkey_king
	-- 181 + T(2) 6 min = 541 s, but not before 660.
	Testkit.expectEqual(Boss.openAt(data, monkey, config), 660)
	data.stats.playSeconds = 659
	Testkit.expectEqual(Boss.shouldOpen(data, monkey, config), false)
	data.stats.playSeconds = 660
	Testkit.expectEqual(Boss.shouldOpen(data, monkey, config), true)
	data.stats.playSeconds = 539
	Gates.unlock(data, 3, config)
	local moray = config.bosses.giant_moray
	Testkit.expectEqual(Boss.openAt(data, moray, config), 539 + 12 * 60)
	data.stats.playSeconds = 539 + 12 * 60 - 1
	Testkit.expectEqual(Boss.shouldOpen(data, moray, config), false)
	data.stats.playSeconds += 1
	Testkit.expectEqual(Boss.shouldOpen(data, moray, config), true)
	-- No gate, no boss.
	Testkit.expectEqual(Boss.openAt(data, config.bosses.trading_flagship, config), nil)
	Testkit.expectEqual(Boss.shouldOpen(data, config.bosses.trading_flagship, config), false)
end)

t:test("the first win: 10 M of sea 2 (16 665) and one rare find of sea 2, once", function()
	local data = readyForMonkeyKing()
	local coins = data.coins
	local ok, result = Boss.fight(data, "monkey_king", config, items, T0)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectEqual(result.repeatWin, false)
	Testkit.expectEqual(data.bosses.monkey_king, "defeated")
	local granted, parts = grant(data, result.reward, T0, 2)
	Testkit.expectTrue(granted)
	Testkit.expectEqual(data.coins - coins, 16665)
	Testkit.expectEqual(data.rewards.boss_monkey_king, "claimed")
	local found = nil
	for _, part in parts do
		if part.kind == "item" then
			found = part.itemId
		end
	end
	Testkit.expectTrue(found ~= nil, "a find")
	Testkit.expectEqual(items[found :: string].rarity, "rare")
	Testkit.expectEqual(items[found :: string].seaId, 2)
	-- The keyed chest can't pay twice.
	Testkit.expectEqual((grant(data, result.reward, T0, 2)), false)
end)

t:test("a repeat once a UTC day: rested the same day (no strike), 1 M the next (1 666 and 0.5 kept)", function()
	local data = readyForMonkeyKing()
	local ok, result = Boss.fight(data, "monkey_king", config, items, T0)
	Testkit.expectTrue(ok)
	grant(data, result.reward, T0, 2)
	local before = ProfileSchema.deepCopy(data)
	local okAgain, reason, invalid = Boss.fight(data, "monkey_king", config, items, T0 + 3600)
	Testkit.expectEqual(okAgain, false)
	Testkit.expectEqual(reason, "boss_rested")
	Testkit.expectEqual(invalid, nil)
	Testkit.expectEqual(data.coins, before.coins)
	-- The next UTC day.
	local nextDay = (Boss.dayOf(T0) + 1) * DAY + 10
	local coins, remainder = data.coins, data.coinRemainder
	local okNext, repeatResult = Boss.fight(data, "monkey_king", config, items, nextDay)
	Testkit.expectTrue(okNext)
	Testkit.expectEqual(repeatResult.repeatWin, true)
	grant(data, repeatResult.reward, nextDay, 2)
	Testkit.expectEqual(data.coins - coins, 1666 + (if remainder + 0.5 >= 1 then 1 else 0))
	Testkit.expectClose((data.coinRemainder - remainder) % 1, 0.5, 1e-9)
	-- Two fights in that day: one payout.
	Testkit.expectEqual(select(2, Boss.fight(data, "monkey_king", config, items, nextDay + 60)), "boss_rested")
end)

t:test("too little power is a refusal without a strike that changes nothing; locked or unknown is a strike", function()
	local data = readyForMonkeyKing()
	data.ships.ship_1.equipped.cannon_1 = nil
	local before = ProfileSchema.deepCopy(data)
	local ok, reason, invalid = Boss.fight(data, "monkey_king", config, items, T0)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "not_enough_power")
	Testkit.expectEqual(invalid, nil)
	Testkit.expectEqual(data.bosses.monkey_king, before.bosses.monkey_king)
	Testkit.expectEqual(next(data.bossDays), nil)
	local _, lockedReason, lockedInvalid = Boss.fight(data, "giant_moray", config, items, T0)
	Testkit.expectEqual(lockedReason, "boss_not_available")
	Testkit.expectEqual(lockedInvalid, true)
	local _, unknownReason, unknownInvalid = Boss.fight(data, "kraken", config, items, T0)
	Testkit.expectEqual(unknownReason, "unknown_boss")
	Testkit.expectEqual(unknownInvalid, true)
end)

t:test("the crab stays a one-off: no daily repeat", function()
	local data = readyForMonkeyKing()
	data.bosses.old_crab = "defeated"
	local _, reason = Boss.fight(data, "old_crab", config, items, T0 + 5 * DAY)
	Testkit.expectEqual(reason, "already_defeated")
	Testkit.expectEqual(data.bossDays.old_crab, nil)
end)

t:test("the fleet's power counts every ship: two half-dressed ships pass like one full", function()
	local data = readyForMonkeyKing()
	data.ships.ship_1.equipped.cannon_1 = { id = "cannon_s2_common", variant = "normal" } -- 20
	data.ships.ship_1.equipped.cannon_2 = { id = "cannon_s2_common", variant = "normal" } -- 20
	data.ships.ship_2.equipped.cannon_1 = { id = "cannon_s2_common", variant = "normal" } -- 20
	Testkit.expectEqual(Items.fleetPower(data, items, config), 60)
	Testkit.expectEqual(select(2, Boss.fight(data, "monkey_king", config, items, T0)), "not_enough_power")
	data.ships.ship_2.equipped.cannon_2 = { id = "cannon_s2_common", variant = "normal" } -- 80
	Testkit.expectTrue(Boss.fight(data, "monkey_king", config, items, T0))
end)

t:test("a floor shift moves only a floor: the sea-2 boss from 660 + shift, the sea-3 boss not at all", function()
	local data = ProfileSchema.template()
	data.stats.seaEnteredAt.s2 = 558
	data.stats.seaEnteredAt.s3 = 900
	local monkey, moray = config.bosses.monkey_king, config.bosses.giant_moray
	-- 558 + 360 = 918 under the floor 660 + 377 = 1037.
	Testkit.expectEqual(Boss.openAt(data, monkey, config, 377), 1037)
	-- A small shift leaves T(2) after the gate on top: 558 + 360 = 918.
	Testkit.expectEqual(Boss.openAt(data, monkey, config, 100), 918)
	-- No floor of its own: T(3) after its gate whatever the shift.
	Testkit.expectEqual(Boss.openAt(data, moray, config, 377), 900 + 12 * 60)
	Testkit.expectEqual(Boss.openAt(data, moray, config), 900 + 12 * 60)
end)

return t
