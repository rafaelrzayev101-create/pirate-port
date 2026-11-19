-- The warehouse's table by the furthest sea (tools/sim/WarehouseCapacity;
-- owner's answer 8, stage 3 plan, commit F) on made-up fleet returns.
local Testkit = require("./testkit")
local WarehouseCapacity = require("../tools/sim/WarehouseCapacity")
local config = require("../src/shared/data/config")

local t = Testkit.new("WarehouseCapacity")

t:test("rounded up to two significant digits: 14 064 -> 15 000, 1 568 -> 1 600, 540 -> 540", function()
	Testkit.expectEqual(WarehouseCapacity.roundUp2(14064), 15000)
	Testkit.expectEqual(WarehouseCapacity.roundUp2(1568), 1600)
	Testkit.expectEqual(WarehouseCapacity.roundUp2(540), 540)
	Testkit.expectEqual(WarehouseCapacity.roundUp2(93386), 94000)
	Testkit.expectEqual(WarehouseCapacity.roundUp2(0), 0)
end)

-- A run of trajectories whose largest returns by sea are `bySea[sea]`.
local function runOf(bySea: { { number } })
	local trajectories = {}
	for index = 1, #bySea[1] do
		local fleetReturn = {}
		for seaIndex, values in bySea do
			fleetReturn[seaIndex] = values[index]
		end
		table.insert(trajectories, { fleetReturn = fleetReturn })
	end
	return { trajectories = trajectories }
end

t:test("the table: two of the largest, never under 200 nor under the sea before, sea 10 as sea 9", function()
	local run = runOf({
		{ 20, 28 }, -- sea 1: 56 -> the base 200
		{ 150, 270 }, -- sea 2: 540
		{ 700, 784 }, -- sea 3: 1 568 -> 1 600
		{ 2000, 2488 }, -- 5 000
		{ 7032, 4000 }, -- 15 000
		{ 27587, 9000 }, -- 56 000
		{ 46693, 15000 }, -- 94 000
		{ 35063, 15000 }, -- 71 000 < 94 000: held at 94 000
		{ 31550, 10000 }, -- 64 000: 94 000
	})
	local capacities = WarehouseCapacity.tableOf(run, config)
	Testkit.expectEqual(#capacities, #config.seas)
	local expected = { 200, 540, 1600, 5000, 15000, 56000, 94000, 94000, 94000, 94000 }
	for seaIndex, capacity in expected do
		Testkit.expectEqual(capacities[seaIndex], capacity, `sea {seaIndex}`)
	end
	Testkit.expectEqual(WarehouseCapacity.percentile({ 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 }, 0.9), 9)
	Testkit.expectEqual(WarehouseCapacity.percentile({}, 0.5), 0)
end)

-- The owner's storm return (2026-11-19; stage 4 plan, W1) on a real short
-- run: the departures in a storm are a part of all departures, so a
-- trajectory's largest return in a storm is never above its largest, and
-- the table -- two of the largest -- holds two of the storm's.
t:test("a real run: the largest return in a storm never above the largest, and storms do come", function()
	local CostCurve = require("../src/shared/logic/CostCurve")
	local ReferenceModel = require("../tools/sim/ReferenceModel")
	local run = ReferenceModel.run({
		costFn = function(level, sea)
			return CostCurve.upgradePrice(level, sea, config.costCurve)
		end,
		resetLevelsPerSea = true,
		canPurchase = true,
		seedBase = WarehouseCapacity.SEED,
		trials = 3,
		lastSea = 4,
		cfg = config,
	})
	local stormed = 0
	for index, trajectory in run.trajectories do
		for seaIndex, value in trajectory.stormFleetReturn do
			stormed += 1
			Testkit.expectTrue(
				value <= trajectory.fleetReturn[seaIndex],
				`trajectory {index}, sea {seaIndex}: {value} in a storm over {trajectory.fleetReturn[seaIndex]}`
			)
		end
	end
	Testkit.expectTrue(stormed > 0, "some departure in a storm")
	-- The storm filter itself: no storm before 10:00 (sea 1), and somewhere
	-- the storm's largest is strictly below the largest (seeds 444: the third
	-- trajectory's sea 4).
	local below = false
	for index, trajectory in run.trajectories do
		Testkit.expectEqual(trajectory.stormFleetReturn[1], nil, `trajectory {index}: a storm in sea 1`)
		for seaIndex, value in trajectory.stormFleetReturn do
			below = below or value < trajectory.fleetReturn[seaIndex]
		end
	end
	Testkit.expectTrue(below, "some storm return below its sea's largest")
	local storm = WarehouseCapacity.largest(run, 3, "stormFleetReturn")
	local all = WarehouseCapacity.largest(run, 3)
	Testkit.expectTrue(#storm == 0 or storm[#storm] <= all[#all], "the storm's largest of sea 3 within the largest")
end)

return t
