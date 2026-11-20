-- Prints the warehouse's table (tools/sim/WarehouseCapacity.luau; owner's answer 8,
-- stage 3 plan, commit F) with the spread of the trajectories' largest
-- fleet return. Changes nothing on disk (the numbers go into
-- config.warehouse.capacityBySea by hand; the report checks they match).
--
-- Usage: lune run tools/sim/WarehouseTable.luau [trials] [seed]

local process = require("@lune/process")
local config = require("../../src/shared/data/config")
local WarehouseCapacity = require("./WarehouseCapacity")

local TRIALS = tonumber(process.args[1]) or WarehouseCapacity.TRIALS
local SEED = tonumber(process.args[2]) or WarehouseCapacity.SEED

local run = WarehouseCapacity.run(config, TRIALS, SEED)
local capacities = WarehouseCapacity.tableOf(run, config)

print(`{TRIALS} trajectories, seeds {SEED}`)
print(
	"| Sea | Largest return: p10 / median / p90 / p99 / second / max | Need: max(2 x second, max) | Capacity | One fits | Two fit |"
)
print("| --- | --- | --- | --- | --- | --- |")
for seaIndex = 1, WarehouseCapacity.LAST_SEA do
	local values = WarehouseCapacity.largest(run, seaIndex)
	local capacity = capacities[seaIndex]
	local one, two = 0, 0
	for _, value in values do
		one += if value <= capacity then 1 else 0
		two += if 2 * value <= capacity then 1 else 0
	end
	print(
		string.format(
			"| %d | %d / %d / %d / %d / %d / %d | %d | %d | %d of %d | %d of %d |",
			seaIndex,
			WarehouseCapacity.percentile(values, 0.1),
			WarehouseCapacity.percentile(values, 0.5),
			WarehouseCapacity.percentile(values, 0.9),
			WarehouseCapacity.percentile(values, 0.99),
			values[#values - 1] or 0,
			values[#values] or 0,
			WarehouseCapacity.need(values),
			capacity,
			one,
			#values,
			two,
			#values
		)
	)
end
local parts = {}
for _, capacity in capacities do
	table.insert(parts, tostring(capacity))
end
print(`capacityBySea = \{ {table.concat(parts, ", ")} \}`)
