-- Barrels and wreckage in the harbour (SPEC_SYSTEMS §8; stage 4 plan, S3,
-- reading 7): the reward, the clock, the cap, and the click's rules.
local Testkit = require("./testkit")
local Barrels = require("../src/shared/logic/Barrels")
local Economy = require("../src/shared/logic/Economy")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local Rewards = require("../src/shared/logic/Rewards")
local eggDefs = require("../src/shared/data/eggs")
local items = require("../src/shared/data/items")
local ReferenceModel = require("../tools/sim/ReferenceModel")
local config = require("../src/shared/data/config")

local t = Testkit.new("Barrels")

local B = config.barrels
local WALK = 16

local function fixedRng(value: number)
	return {
		NextNumber = function(_self)
			return value
		end,
	}
end

local function p(x: number, z: number, y: number?)
	return { x = x, y = y or 3, z = z }
end

t:test("the reward: a basic egg in 3% of barrels, else coins 0.03-0.1 M of the player's furthest sea", function()
	local rng = ReferenceModel.makeLcg(444)
	local n, eggs = 100000, 0
	local M = Economy.incomePerMinute(5, config)
	for _ = 1, n do
		local reward = Barrels.roll(rng, 5, config)
		if reward.kind == "egg" then
			eggs += 1
			Testkit.expectEqual(reward.tier, "basic")
		else
			Testkit.expectEqual(reward.kind, "coins")
			Testkit.expectTrue(
				reward.amount >= B.coinsMinM * M and reward.amount <= B.coinsMaxM * M,
				`coins {reward.amount}`
			)
		end
	end
	local share = eggs / n
	local sigma = math.sqrt(B.eggChance * (1 - B.eggChance) / n)
	Testkit.expectTrue(math.abs(share - B.eggChance) < 4 * sigma, `egg share {share}`)
	-- The coins' ends: a roll of 0.99 is coins at the top, of 0.0 an egg.
	Testkit.expectClose(
		Barrels.roll(fixedRng(0.99), 2, config).amount,
		(0.03 + 0.07 * 0.99) * Economy.incomePerMinute(2, config),
		1e-6
	)
	Testkit.expectEqual(Barrels.roll(fixedRng(0), 2, config).kind, "egg")
end)

t:test("the clock: the next barrel 20-30 s on; at most 3 at once, each for 12 s", function()
	Testkit.expectEqual(Barrels.nextDelay(fixedRng(0), config), B.everyMinSeconds)
	Testkit.expectEqual(Barrels.nextDelay(fixedRng(1), config), B.everyMaxSeconds)
	local state = Barrels.newState()
	local looks = {}
	for index = 1, B.maxAlive do
		local barrel = Barrels.spawn(state, 100, p(0, 40), 1, fixedRng(if index == 1 then 0.2 else 0.7), config)
		Testkit.expectTrue(barrel ~= nil, `barrel {index}`)
		looks[(barrel :: any).look] = true
	end
	Testkit.expectTrue(looks.barrel and looks.wreck, "both looks")
	Testkit.expectEqual(Barrels.spawn(state, 101, p(0, 40), 1, fixedRng(0.5), config), nil, "a fourth waits")
	Testkit.expectEqual(#Barrels.alive(state, 100 + B.lifeSeconds - 0.01, config), 3)
	Testkit.expectEqual(#Barrels.alive(state, 100 + B.lifeSeconds, config), 0, "gone after 12 s")
	Testkit.expectEqual(#Barrels.expire(state, 100 + B.lifeSeconds, config), 3)
	Testkit.expectTrue(Barrels.spawn(state, 113, p(0, 40), 1, fixedRng(0.5), config) ~= nil, "room again")
end)

-- A character that walked from `start` to `stop` at `speed`, recorded
-- every `dt` seconds from `t0` to `t1` (as the server's Heartbeat does).
local function walked(start, stop, t0: number, t1: number, speed: number, dt: number)
	local ring = Barrels.newRing(t0, start)
	local length = Barrels.distance(start, stop)
	local tt = t0
	while tt < t1 do
		tt = math.min(t1, tt + dt)
		local share = math.min(1, speed * (tt - t0) / length)
		Barrels.record(ring, tt, {
			x = start.x + (stop.x - start.x) * share,
			y = start.y + (stop.y - start.y) * share,
			z = start.z + (stop.z - start.z) * share,
		}, config)
	end
	return ring
end

local function check(ring, point, quietOver: boolean?)
	return { quietOver = if quietOver == nil then true else quietOver, point = point, ring = ring, walkSpeed = WALK }
end

t:test("a neighbour who walks to the barrel takes it; a second click gets nothing", function()
	local state = Barrels.newState()
	local barrel = Barrels.spawn(state, 1000, p(85, 44), 1, fixedRng(0.3), config) :: Barrels.Barrel
	-- From the next dock, 85 studs: 6.5 s at 16 studs a second.
	local home, near = p(0, 44), p(80, 44)
	local ring = walked(home, near, 1000, 1006.5, WALK, 1 / 60)
	local ok, taken = Barrels.claim(state, barrel.id, 1006.5, check(ring, near), config)
	Testkit.expectTrue(ok, `walked: {taken}`)
	local again, reason = Barrels.claim(state, barrel.id, 1006.6, check(ring, near), config)
	Testkit.expectEqual(again, false)
	Testkit.expectEqual(reason, "gone")
end)

t:test("refusals: expired, before 10:00, farther than 120 studs", function()
	local state = Barrels.newState()
	local barrel = Barrels.spawn(state, 1000, p(0, 44), 1, fixedRng(0.3), config) :: Barrels.Barrel
	local here = p(0, 40)
	local ring = walked(here, here, 990, 1005, 0, 1 / 60)
	local _, quiet = Barrels.claim(state, barrel.id, 1005, check(ring, here, false), config)
	Testkit.expectEqual(quiet, "quiet")
	local far = p(0, 44 - B.maxDistance - 1)
	local farRing = walked(far, far, 990, 1005, 0, 1 / 60)
	local _, tooFar = Barrels.claim(state, barrel.id, 1005, check(farRing, far), config)
	Testkit.expectEqual(tooFar, "far")
	local _, expired = Barrels.claim(state, barrel.id, 1000 + B.lifeSeconds, check(ring, here), config)
	Testkit.expectEqual(expired, "gone")
	local _, unknown = Barrels.claim(state, 99, 1005, check(ring, here), config)
	Testkit.expectEqual(unknown, "gone")
end)

t:test("a teleport and a wait never pay, however long the wait; nor a jump and a click in one frame", function()
	local home, near = p(0, 44), p(84, 44)
	for _, wait in { 0.5, 3.2, 6, 11.9 } do
		local state = Barrels.newState()
		local barrel = Barrels.spawn(state, 1000, p(85, 44), 1, fixedRng(0.3), config) :: Barrels.Barrel
		-- Home until the barrel comes, one frame later at the barrel, then still.
		local ring = walked(home, home, 990, 1000, 0, 1 / 60)
		Barrels.record(ring, 1000 + 1 / 60, near, config)
		local tt = 1000 + 1 / 60
		while tt < 1000 + wait do
			tt += 1 / 60
			Barrels.record(ring, tt, near, config)
		end
		local ok, reason = Barrels.claim(state, barrel.id, tt, check(ring, near), config)
		Testkit.expectEqual(ok, false, `teleport, wait {wait} s`)
		Testkit.expectEqual(reason, "implausible")
		-- At home in the ring, at the barrel only at the click.
		local state2 = Barrels.newState()
		local barrel2 = Barrels.spawn(state2, 1000, p(85, 44), 1, fixedRng(0.3), config) :: Barrels.Barrel
		local still = walked(home, home, 990, 1000 + wait, 0, 1 / 60)
		local ok2, reason2 = Barrels.claim(state2, barrel2.id, 1000 + wait, check(still, near), config)
		Testkit.expectEqual(ok2, false, `jump and click, {wait} s`)
		Testkit.expectEqual(reason2, "implausible")
	end
end)

t:test("faster than walking (x1.25) is implausible; a fall straight down isn't", function()
	local state = Barrels.newState()
	local barrel = Barrels.spawn(state, 1000, p(85, 44), 1, fixedRng(0.3), config) :: Barrels.Barrel
	local fast = walked(p(0, 44), p(84, 44), 1000, 1003, WALK * 2, 1 / 60)
	local _, reason = Barrels.claim(state, barrel.id, 1003, check(fast, p(84, 44)), config)
	Testkit.expectEqual(reason, "implausible", "twice the walking speed")
	-- x1.5 over 84 studs in 3.5 s: 84 > 20 x 3.5 + 10 = 80 -- refused at
	-- 1.25 (it would pass at the plan's 1.5: 94); x1.0 pays.
	local stateB = Barrels.newState()
	local barrelB = Barrels.spawn(stateB, 1000, p(85, 44), 1, fixedRng(0.3), config) :: Barrels.Barrel
	local quick = walked(p(0, 44), p(84, 44), 1000, 1003.5, WALK * 1.5, 1 / 60)
	local _, quickReason = Barrels.claim(stateB, barrelB.id, 1003.5, check(quick, p(84, 44)), config)
	Testkit.expectEqual(quickReason, "implausible", "x1.5 over 84 studs")
	local stateC = Barrels.newState()
	local barrelC = Barrels.spawn(stateC, 1000, p(85, 44), 1, fixedRng(0.3), config) :: Barrels.Barrel
	local walk = walked(p(0, 44), p(84, 44), 1000, 1005.25, WALK, 1 / 60)
	Testkit.expectTrue((Barrels.claim(stateC, barrelC.id, 1005.25, check(walk, p(84, 44)), config)), "walking pays")
	-- Off the dock's edge: 6 studs down in a frame, then a step.
	local state2 = Barrels.newState()
	local barrel2 = Barrels.spawn(state2, 1000, p(10, 44), 1, fixedRng(0.3), config) :: Barrels.Barrel
	local ring = walked(p(0, 40, 3), p(0, 40, 3), 995, 1001, 0, 1 / 60)
	Barrels.record(ring, 1001 + 1 / 60, p(0, 40, -3), config)
	local ok = Barrels.claim(state2, barrel2.id, 1001.1, check(ring, p(0.5, 40, -3)), config)
	Testkit.expectTrue(ok, "a fall")
end)

-- A run with jump held: the height follows a parabola (v0 = 53.15, g =
-- 196.2, Roblox's defaults), the ground path is the walk's.
t:test("a neighbour who runs holding jump takes it", function()
	local state = Barrels.newState()
	local barrel = Barrels.spawn(state, 1000, p(85, 44), 1, fixedRng(0.3), config) :: Barrels.Barrel
	local ring = Barrels.newRing(1000, p(0, 44))
	local tt, x, pos = 1000, 0, p(0, 44)
	local airTime = 2 * 53.15 / 196.2
	while x < 80 do
		tt += 1 / 60
		x = math.min(80, WALK * (tt - 1000))
		local phase = (tt - 1000) % airTime
		pos = p(x, 44, 3 + 53.15 * phase - 196.2 / 2 * phase * phase)
		Barrels.record(ring, tt, pos, config)
	end
	local ok, reason = Barrels.claim(state, barrel.id, tt, check(ring, pos), config)
	Testkit.expectTrue(ok, `jumping all the way: {reason}`)
end)

t:test("a dash over several frames after a wait never pays", function()
	for _, wait in { 2.8, 6 } do
		local state = Barrels.newState()
		local barrel = Barrels.spawn(state, 1000, p(85, 44), 1, fixedRng(0.3), config) :: Barrels.Barrel
		local ring = walked(p(0, 44), p(0, 44), 995, 1000 + wait, 0, 1 / 60)
		local tt, x = 1000 + wait, 0
		while x < 84 do
			tt += 1 / 60
			x = math.min(84, x + 4.3)
			Barrels.record(ring, tt, p(x, 44), config)
		end
		local ok, reason = Barrels.claim(state, barrel.id, tt, check(ring, p(84, 44)), config)
		Testkit.expectEqual(ok, false, `a dash after {wait} s`)
		Testkit.expectEqual(reason, "implausible")
	end
end)

t:test("an honest walker with a 0.5 s network stall takes it", function()
	local state = Barrels.newState()
	local barrel = Barrels.spawn(state, 1000, p(85, 44), 1, fixedRng(0.3), config) :: Barrels.Barrel
	local ring = Barrels.newRing(1000, p(0, 44))
	local tt, stalledAt = 1000, p(0, 44)
	while tt < 1006.5 do
		tt += 1 / 60
		local truth = p(math.min(80, WALK * (tt - 1000)), 44)
		-- From 1003 to 1003.5 the server keeps getting the old position, then
		-- the walk catches up in one Heartbeat.
		if tt >= 1003 and tt < 1003.5 then
			Barrels.record(ring, tt, stalledAt, config)
		else
			stalledAt = truth
			Barrels.record(ring, tt, truth, config)
		end
	end
	local ok, reason = Barrels.claim(state, barrel.id, tt, check(ring, p(80, 44)), config)
	Testkit.expectTrue(ok, `a stall on the way: {reason}`)
end)

t:test("an egg from a barrel is a basic egg of the taker's furthest sea", function()
	for _, seaId in { 2, 5 } do
		local data = ProfileSchema.template()
		data.seaUnlocked = seaId
		data.stats.playSeconds = config.ftue.quietEvents.untilSeconds
		local reward = Barrels.roll(fixedRng(0), seaId, config)
		local ok, granted = Rewards.grant(
			data,
			reward,
			{ rng = fixedRng(0.5), cfg = config, eggs = eggDefs, items = items, now = 1_800_000_000, seaId = seaId }
		)
		Testkit.expectTrue(ok, `sea {seaId}`)
		Testkit.expectEqual(granted[1].result.eggId, `egg_s{seaId}_basic`)
	end
end)

t:test("a character spawned after the barrel: its path counts from its spawn", function()
	local state = Barrels.newState()
	local barrel = Barrels.spawn(state, 1000, p(20, 44), 1, fixedRng(0.3), config) :: Barrels.Barrel
	-- Somewhere far before; our code spawned it on its plot at 1004.
	local ring = walked(p(500, 44), p(500, 44), 990, 1004, 0, 1 / 60)
	Barrels.reset(ring, 1004, p(0, 44))
	local tt, pos = 1004, p(0, 44)
	while tt < 1005.2 do
		tt += 1 / 60
		pos = p(math.min(18, WALK * (tt - 1004)), 44)
		Barrels.record(ring, tt, pos, config)
	end
	local ok, reason = Barrels.claim(state, barrel.id, tt, check(ring, pos), config)
	Testkit.expectTrue(ok, `from its spawn: {reason}`)
end)

t:test("the record keeps historySeconds (shifted in bunches) and finds a path's start by time", function()
	local ring = Barrels.newRing(0, p(0, 0))
	for second = 1, 200 do
		Barrels.record(ring, second, p(second, 0), config)
	end
	Testkit.expectTrue(ring.times[1] <= 200 - B.historySeconds, `the oldest kept {ring.times[1]}`)
	Testkit.expectTrue(#ring.times <= B.historySeconds + 61, `{#ring.times} records kept`)
	Testkit.expectEqual(ring.times[#ring.times], 200)
	Testkit.expectClose(Barrels.pathLength(ring, 195, p(200, 0)), 5, 1e-9)
end)

return t
