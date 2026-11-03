-- Discovers and runs every tests/*.spec.luau file, no hardcoded list.

local fs = require("@lune/fs")
local process = require("@lune/process")

local entries = fs.readDir("tests")
table.sort(entries)

local totalPassed = 0
local totalFailed = 0

for _, entry in entries do
	local specName = entry:match("^(.*)%.spec%.luau$")
	if specName then
		local ok, result = pcall(require, `./{specName}.spec`)
		if not ok then
			totalFailed += 1
			print(`FAIL (load) {entry}: {result}`)
		else
			totalPassed += result.passed
			totalFailed += result.failed
			for _, failure in result.failures do
				print(`FAIL {result.name} :: {failure.description}\n    {failure.error}`)
			end
		end
	end
end

print(`{totalPassed} passed, {totalFailed} failed`)

if totalFailed > 0 then
	process.exit(1)
end
