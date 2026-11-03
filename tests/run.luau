-- Entry point for Lune-based tests. Each test module under tests/ should
-- return a function; add them here as the project grows.

local process = require("@lune/process")

local testModules = {}

local failed = 0

for _, path in testModules do
	local ok, err = pcall(require, path)
	if not ok then
		failed += 1
		print(`FAIL {path}: {err}`)
	end
end

if failed > 0 then
	print(`{failed} test module(s) failed`)
	process.exit(1)
end

print("all tests passed (0 test modules yet)")
