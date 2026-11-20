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

t:test(
	"the table: two of the second largest or the largest, never under 200 nor under the sea before, sea 10 as sea 9",
	function()
		local run = runOf({
			{ 20, 28 }, -- sea 1: 40 -> the base 200
			{ 150, 270 }, -- sea 2: two of 150 = 300
			{ 700, 784 }, -- sea 3: 1 400
			{ 2000, 2488 }, -- 4 000
			{ 7032, 4000 }, -- two of 4 000 = 8 000 over 7 032
			{ 27587, 9000 }, -- the largest 27 587 over two of 9 000 -> 28 000
			{ 46693, 15000 }, -- 46 693 -> 47 000
			{ 35063, 15000 }, -- 36 000 < 47 000: held at 47 000
			{ 31550, 10000 }, -- 32 000: 47 000
		})
		local capacities = WarehouseCapacity.tableOf(run, config)
		Testkit.expectEqual(#capacities, #config.seas)
		local expected = { 200, 300, 1400, 4000, 8000, 28000, 47000, 47000, 47000, 47000 }
		for seaIndex, capacity in expected do
			Testkit.expectEqual(capacities[seaIndex], capacity, `sea {seaIndex}`)
		end
		Testkit.expectEqual(WarehouseCapacity.percentile({ 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 }, 0.9), 9)
		Testkit.expectEqual(WarehouseCapacity.percentile({}, 0.5), 0)
	end
)

-- The owner's rule (2026-11-20, stage 4 plan, M2b; question 33 (б)): no
-- single trajectory sets the capacity. Sea 5 of M2b's derivation: the
-- largest 7 581, the next 4 969 -- two of the largest would be 16 000.
t:test("one lucky trajectory: two of the second largest, the largest still fits once", function()
	Testkit.expectEqual(WarehouseCapacity.need({ 3000, 4658, 4969, 7581 }), 9938)
	Testkit.expectEqual(WarehouseCapacity.roundUp2(WarehouseCapacity.need({ 3000, 4658, 4969, 7581 })), 10000)
	-- An outlier over two of the next: the largest itself.
	Testkit.expectEqual(WarehouseCapacity.need({ 1000, 1200, 5000 }), 5000)
	-- One trajectory in the sea: no second, the largest alone; none: nothing.
	Testkit.expectEqual(WarehouseCapacity.need({ 700 }), 700)
	Testkit.expectEqual(WarehouseCapacity.need({}), 0)
	-- The largest always fits once.
	for _, values in { { 10, 20, 30 }, { 5, 5, 100 }, { 1, 2 } } do
		Testkit.expectTrue(WarehouseCapacity.need(values) >= values[#values], "the largest fits")
	end
end)

-- The owner's storm return (2026-11-19; stage 4 plan, W1) on a real short
-- run: the departures in a storm are a part of all departures, so a
-- trajectory's largest return in a storm is never above its largest, and
-- the table -- never under the largest -- holds one of the storm's.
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
