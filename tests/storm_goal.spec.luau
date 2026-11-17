-- Stage 4 plan, S2 (reading 4): the storm's shared goal (StormGoal).
local Testkit = require("./testkit")
local StormGoal = require("../src/shared/logic/StormGoal")
local Storms = require("../src/shared/logic/Storms")
local ReferenceModel = require("../tools/sim/ReferenceModel")
local config = require("../src/shared/data/config")

local t = Testkit.new("StormGoal")

local A, B, C = 101, 202, 303
local QUIET = config.ftue.quietEvents.untilSeconds

local function join(list: { number }): string
	return table.concat(list, ",")
end

-- A storm with A and B present, 100 and 200 coins a minute.
local function storm()
	local state = StormGoal.new()
	StormGoal.setPresent(state, { [A] = 100, [B] = 200 }, config)
	return state
end

t:test("config: SPEC_SYSTEMS §8's ten minutes, a minute of clocks' slack", function()
	Testkit.expectEqual(config.storms.goalMinutes, 10)
	Testkit.expectEqual(config.storms.eggGapSlackSeconds, 60)
end)

t:test("incomes: players with 10:00 of play at their furthest sea's reference income; before 10:00 none", function()
	local incomes = StormGoal.incomes({
		[A] = { playSeconds = QUIET, seaUnlocked = 1 },
		[B] = { playSeconds = 5000, seaUnlocked = 3 },
		[C] = { playSeconds = QUIET - 1, seaUnlocked = 7 },
	}, config)
	Testkit.expectEqual(incomes[C], nil)
	local state = StormGoal.new()
	StormGoal.setPresent(state, incomes, config)
	-- 10 x (333.3 + 8332.5).
	Testkit.expectClose(state.goal, 86658, 1)
	Testkit.expectEqual(state.present[C], nil)
end)

t:test("the goal recounted as players come and go; what's filled never burns", function()
	local state = storm()
	Testkit.expectEqual(state.goal, 3000)
	StormGoal.addSale(state, A, 500)
	StormGoal.setPresent(state, { [A] = 100, [B] = 200, [C] = 300 }, config)
	Testkit.expectEqual(state.goal, 6000)
	Testkit.expectEqual(state.filled, 500)
	Testkit.expectClose(StormGoal.progress(state), 500 / 6000, 1e-12)
end)

t:test("the goal recounted below what's filled reaches it: eggs at once", function()
	local state = storm()
	StormGoal.addSale(state, A, 1500)
	-- B leaves: the goal comes down to 1000, under the 1500 filled.
	local owed = StormGoal.setPresent(state, { [A] = 100 }, config)
	Testkit.expectTrue(state.reached)
	Testkit.expectEqual(join(owed), tostring(A))
	Testkit.expectEqual(StormGoal.progress(state), 1)
end)

t:test("a player before 10:00 isn't present: the sale doesn't count", function()
	local state = storm()
	Testkit.expectEqual(#StormGoal.addSale(state, C, 5000), 0)
	Testkit.expectEqual(state.filled, 0)
	Testkit.expectEqual(state.participants[C], nil)
end)

t:test("reaching the goal: an egg to every participant present, once", function()
	local state = storm()
	Testkit.expectEqual(#StormGoal.addSale(state, A, 1000), 0)
	Testkit.expectEqual(join(StormGoal.addSale(state, B, 2000)), `{A},{B}`)
	Testkit.expectTrue(state.reached)
	Testkit.expectEqual(#StormGoal.addSale(state, A, 5000), 0, "a sale after reaching changes nothing")
end)

t:test("two sales reaching the goal in one frame: one egg each", function()
	local state = storm()
	StormGoal.addSale(state, A, 100)
	Testkit.expectEqual(#StormGoal.addSale(state, B, 3000), 2)
	Testkit.expectEqual(#StormGoal.addSale(state, A, 3000), 0)
end)

t:test("a first sale after the goal is reached makes no participant", function()
	local state = storm()
	StormGoal.addSale(state, A, 3000)
	StormGoal.setPresent(state, { [A] = 100, [B] = 200, [C] = 300 }, config)
	Testkit.expectEqual(#StormGoal.addSale(state, C, 10), 0)
	Testkit.expectEqual(state.participants[C], nil)
end)

t:test("left before reaching (leave), back after it: the egg on coming back, once", function()
	local state = storm()
	StormGoal.addSale(state, A, 100)
	StormGoal.addSale(state, B, 100)
	StormGoal.leave(state, A)
	-- B reaches it alone; A is not owed while away.
	Testkit.expectEqual(join(StormGoal.addSale(state, B, 5000)), tostring(B))
	Testkit.expectEqual(join(StormGoal.setPresent(state, { [A] = 100, [B] = 200 }, config)), tostring(A))
	Testkit.expectEqual(#StormGoal.setPresent(state, { [A] = 100, [B] = 200 }, config), 0, "once")
end)

t:test("left and back before reaching: the egg at reaching", function()
	local state = storm()
	StormGoal.addSale(state, A, 100)
	StormGoal.leave(state, A)
	Testkit.expectEqual(#StormGoal.setPresent(state, { [A] = 100, [B] = 200 }, config), 0, "not reached yet")
	Testkit.expectEqual(join(StormGoal.addSale(state, B, 3000)), `{A},{B}`)
end)

t:test("an egg that couldn't be given (ungrant) comes on the return", function()
	local state = storm()
	StormGoal.addSale(state, A, 100)
	local owed = StormGoal.addSale(state, B, 3000)
	Testkit.expectEqual(join(owed), `{A},{B}`)
	-- A's profile was gone in that second.
	StormGoal.ungrant(state, A)
	StormGoal.leave(state, A)
	Testkit.expectEqual(join(StormGoal.setPresent(state, { [A] = 100, [B] = 200 }, config)), tostring(A))
end)

t:test("after the storm's end (close) nothing is owed", function()
	local state = storm()
	StormGoal.addSale(state, A, 100)
	StormGoal.leave(state, A)
	StormGoal.addSale(state, B, 3000)
	StormGoal.close(state)
	Testkit.expectEqual(#StormGoal.setPresent(state, { [A] = 100, [B] = 200 }, config), 0)
	Testkit.expectEqual(#StormGoal.addSale(state, A, 100), 0)
	Testkit.expectEqual(#StormGoal.addFill(state, 100), 0)
end)

t:test("garbage coins and nobody present: nothing", function()
	local state = StormGoal.new()
	Testkit.expectEqual(StormGoal.progress(state), 0)
	StormGoal.setPresent(state, { [A] = 100 }, config)
	for _, bad in { 0, -5, 0 / 0, math.huge } do
		Testkit.expectEqual(#StormGoal.addSale(state, A, bad), 0)
		Testkit.expectEqual(#StormGoal.addFill(state, bad), 0)
	end
	Testkit.expectEqual(state.filled, 0)
end)

t:test("claimEgg, the honest case: one server's storms each give their egg", function()
	local rng = ReferenceModel.makeLcg(7)
	local storms = Storms.newState(rng, 0, config)
	local profile = { lastEggStormAt = 0 }
	local T0, given = 1_800_000_000, 0
	for now = 0, 3600 * 60, 1 do
		if Storms.advance(storms, rng, now, config) then
			Testkit.expectTrue(StormGoal.claimEgg(profile, T0 + math.floor(storms.startedAt :: number), config))
			given += 1
		end
	end
	Testkit.expectTrue(given > 150, `{given} storms in 60 hours`)
end)

t:test("claimEgg, property: hopping between servers, eggs' storms start at least the gap apart", function()
	local gap = config.storms.everyMinMinutes * 60 - config.storms.eggGapSlackSeconds
	local rng = ReferenceModel.makeLcg(31)
	local T0 = 1_800_000_000
	for _ = 1, 20 do
		-- Five servers: their own storms, phases and clocks off by up to 30 s.
		local servers = {}
		for index = 1, 5 do
			local offset = math.floor(rng:NextNumber() * 60) - 30
			servers[index] = {
				storms = Storms.newState(rng, -rng:NextNumber() * 1200, config),
				offset = offset,
			}
		end
		local profile = { lastEggStormAt = 0 }
		local starts = {}
		for now = 0, 3600 * 10, 5 do
			for _, server in servers do
				if Storms.advance(server.storms, rng, now, config) then
					-- The player is on this server half the time and reaches
					-- its goal.
					if rng:NextNumber() < 0.5 then
						local startedAt = T0 + math.floor((server.storms.startedAt :: number) + server.offset)
						if StormGoal.claimEgg(profile, startedAt, config) then
							table.insert(starts, startedAt)
						end
					end
				end
			end
		end
		for index = 2, #starts do
			Testkit.expectTrue(
				starts[index] - starts[index - 1] >= gap,
				`eggs' storms {starts[index] - starts[index - 1]} s apart`
			)
		end
	end
end)

t:test("property: any mix of sales, comings, goings and fills -- no egg lost, none twice", function()
	local rng = ReferenceModel.makeLcg(2026)
	local players = { A, B, C, 404 }
	local incomes = { [A] = 100, [B] = 200, [C] = 300, [404] = 50 }
	for _ = 1, 300 do
		local state = StormGoal.new()
		local present = {}
		local eggs = {}
		local function give(owed: { number })
			for _, owedId in owed do
				eggs[owedId] = (eggs[owedId] or 0) + 1
				Testkit.expectTrue(present[owedId] == true, "an egg only to a present player")
				Testkit.expectTrue(state.participants[owedId] == true, "an egg only to a participant")
			end
		end
		local function setPresent()
			local map = {}
			for userId in present do
				map[userId] = incomes[userId]
			end
			give(StormGoal.setPresent(state, map, config))
		end
		for _ = 1, 40 do
			local userId = players[math.floor(rng:NextNumber() * #players) + 1]
			local move = rng:NextNumber()
			if move < 0.3 then
				if present[userId] then
					present[userId] = nil
					StormGoal.leave(state, userId)
				else
					present[userId] = true
				end
				setPresent()
			elseif move < 0.9 then
				give(StormGoal.addSale(state, userId, math.floor(rng:NextNumber() * 2000)))
			else
				give(StormGoal.addFill(state, math.floor(rng:NextNumber() * 3000)))
			end
			-- Never full and unreached; once reached, every present
			-- participant has had exactly one egg.
			if state.goal > 0 and state.filled >= state.goal then
				Testkit.expectTrue(state.reached, "filled meets the goal but not reached")
			end
			if state.reached then
				for participant in state.participants do
					if present[participant] then
						Testkit.expectEqual(eggs[participant], 1, `participant {participant}`)
					end
				end
			end
		end
		for userId, count in eggs do
			Testkit.expectTrue(count <= 1, `{userId}: {count} eggs in one storm`)
		end
	end
end)

return t
