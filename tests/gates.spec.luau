local Testkit = require("./testkit")
local Gates = require("../src/shared/logic/Gates")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local config = require("../src/shared/data/config")

local t = Testkit.new("Gates")

local function sameProfile(a, b): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for key, value in a do
		if not sameProfile(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

local function withCoins(coins: number)
	local data = ProfileSchema.template()
	data.coins = coins
	return data
end

t:test("the gate into sea 2 costs 1000 and opens it", function()
	local data = withCoins(1200)
	local ok, result = Gates.unlock(data, 2, config)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectEqual(result.price, 1000)
	Testkit.expectEqual(data.coins, 200)
	Testkit.expectEqual(data.seaUnlocked, 2)
end)

t:test("not enough coins is a refusal; any sea but the next one is invalid", function()
	local poor = withCoins(999)
	local ok, reason, invalid = Gates.unlock(poor, 2, config)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "not_enough_coins")
	Testkit.expectTrue(not invalid)
	for _, seaId in { 1, 3, 11, 0, 2.5, 0 / 0 } do
		local data = withCoins(1e12)
		local ok2, _, invalid2 = Gates.unlock(data, seaId, config)
		Testkit.expectEqual(ok2, false, `sea {seaId}`)
		Testkit.expectTrue(invalid2 == true)
		Testkit.expectEqual(data.seaUnlocked, 1)
	end
end)

t:test("the second dock: locked, building until 4:00 of play, then ready", function()
	local data = ProfileSchema.template()
	Testkit.expectEqual(Gates.dock2Status(data, config), "locked")
	data.seaUnlocked = 2
	data.stats.playSeconds = 181
	Testkit.expectEqual(Gates.dock2Status(data, config), "building")
	Testkit.expectEqual(Gates.dock2SecondsLeft(data, config), config.ftue.dock2.notBeforeSeconds - 181)
	local early = Gates.completeDock2(data, config)
	Testkit.expectEqual(early, false)
	data.stats.playSeconds = config.ftue.dock2.notBeforeSeconds
	Testkit.expectEqual(Gates.dock2Status(data, config), "ready")
end)

t:test("completing the dock adds a second boat once", function()
	local data = ProfileSchema.template()
	data.seaUnlocked = 2
	data.stats.playSeconds = 300
	local ok, result = Gates.completeDock2(data, config)
	Testkit.expectTrue(ok)
	Testkit.expectEqual(result.shipId, "ship_2")
	Testkit.expectEqual(data.docks, 2)
	Testkit.expectEqual(data.ships.ship_2.class, "boat")
	Testkit.expectEqual(Gates.dock2Status(data, config), "built")
	Testkit.expectEqual(Gates.completeDock2(data, config), false)
end)

t:test("the second dock's ship is always a boat, even if ship 1 was rebuilt before it", function()
	local data = ProfileSchema.template()
	data.seaUnlocked = 3
	data.stats.playSeconds = 300
	data.ships.ship_1.class = "sloop"
	local ok = Gates.completeDock2(data, config)
	Testkit.expectTrue(ok)
	Testkit.expectEqual(data.ships.ship_2.class, ProfileSchema.FIRST_SHIP_CLASS)
end)

-- Owner's answer 5: seas past the launch's last one are closed.
t:test("the gate past the launch's last sea is closed: a strike, nothing changes", function()
	local data = withCoins(1e12)
	data.seaUnlocked = config.launchLastSea
	local before = ProfileSchema.deepCopy(data)
	local ok, reason, invalid = Gates.unlock(data, config.launchLastSea + 1, config)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "gate_closed")
	Testkit.expectEqual(invalid, true)
	Testkit.expectTrue(sameProfile(data, before), "the profile changed")
	Testkit.expectEqual(data.rewards[`first_entry_s{config.launchLastSea + 1}`], nil)
end)

t:test("random gate requests from sea 5 with endless coins never pass the launch's last sea", function()
	math.randomseed(52)
	local reachedLast, closed = 0, 0
	for _ = 1, 50 do
		local data = withCoins(1e15)
		data.seaUnlocked = 5
		for _ = 1, 20 do
			local _, reason = Gates.unlock(data, math.random(1, #config.seas + 1), config)
			closed += if reason == "gate_closed" then 1 else 0
			Testkit.expectTrue(data.seaUnlocked <= config.launchLastSea, `sea {data.seaUnlocked}`)
		end
		reachedLast += if data.seaUnlocked == config.launchLastSea then 1 else 0
	end
	Testkit.expectTrue(reachedLast > 0, "no run reached the launch's last sea")
	Testkit.expectTrue(closed > 0, "no closed gate was refused")
end)

return t
