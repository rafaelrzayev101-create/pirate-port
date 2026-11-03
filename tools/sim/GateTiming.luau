-- Confirms the central stage 1 acceptance criterion from CLAUDE.md: "время
-- до ворот растёт вдвое от моря к морю" (time to the gate doubles from sea
-- to sea). Checked at several base income rates to show the doubling is
-- not an artifact of one particular rate.

local Voyage = require("../../src/shared/logic/Voyage")
local config = require("../../src/shared/data/config")

local GateTiming = {}

local BASE_INCOME_RATES = { 1, 10, 1234.5 }
local RATIO_TOLERANCE = 1e-6

local function secondsToReadable(seconds: number): string
	if seconds < 60 then
		return string.format("%.1fs", seconds)
	elseif seconds < 3600 then
		return string.format("%.1fmin", seconds / 60)
	else
		return string.format("%.1fh", seconds / 3600)
	end
end

function GateTiming.run()
	local lines = { "## Voyage: time-to-gate doubling across seas", "" }
	local passed = true

	for _, baseIncome in BASE_INCOME_RATES do
		table.insert(lines, `### baseIncomePerSecond = {baseIncome}`)
		table.insert(lines, "")
		table.insert(lines, "| Sea | Gate cost | Time to gate | Ratio to previous | OK |")
		table.insert(lines, "| --- | --- | --- | --- | --- |")

		local previousTime = nil
		for seaIndex = 2, #config.seas do
			local sea = config.seas[seaIndex]
			local timeSeconds = Voyage.timeToGateSeconds(seaIndex, baseIncome, config)
			local ratio = if previousTime then timeSeconds / previousTime else nil
			local ok = ratio == nil or math.abs(ratio - 2) <= RATIO_TOLERANCE
			passed = passed and ok
			table.insert(
				lines,
				string.format(
					"| %d. %s | %.0f | %s | %s | %s |",
					seaIndex,
					sea.name,
					sea.gateCostToEnter,
					secondsToReadable(timeSeconds),
					if ratio then string.format("%.6f", ratio) else "n/a (first gate)",
					if ok then "PASS" else "FAIL"
				)
			)
			previousTime = timeSeconds
		end
		table.insert(lines, "")
	end

	return { markdown = table.concat(lines, "\n"), passed = passed }
end

local result = GateTiming.run()
print(result.markdown)
print(if result.passed then "GateTiming: PASS" else "GateTiming: FAIL")

return {
	run = function()
		return result
	end,
}
