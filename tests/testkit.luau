-- Minimal self-contained test helper for Lune specs (no external framework).

export type Failure = {
	description: string,
	error: string,
}

export type Testkit = {
	name: string,
	passed: number,
	failed: number,
	failures: { Failure },
	test: (self: Testkit, description: string, fn: () -> ()) -> (),
}

local Testkit = {}
Testkit.__index = Testkit

function Testkit.new(name: string): Testkit
	return setmetatable({
		name = name,
		passed = 0,
		failed = 0,
		failures = {},
	}, Testkit) :: Testkit
end

function Testkit:test(description: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		self.passed += 1
	else
		self.failed += 1
		table.insert(self.failures, { description = description, error = tostring(err) })
	end
end

function Testkit.expectEqual<T>(actual: T, expected: T, message: string?)
	if actual ~= expected then
		error(`{message or "expectEqual failed"}: expected {expected}, got {actual}`, 0)
	end
end

function Testkit.expectClose(actual: number, expected: number, tolerance: number?, message: string?)
	local tol = tolerance or 1e-6
	if math.abs(actual - expected) > tol then
		error(`{message or "expectClose failed"}: expected {expected} +/- {tol}, got {actual}`, 0)
	end
end

function Testkit.expectTrue(value: boolean, message: string?)
	if not value then
		error(message or "expectTrue failed", 0)
	end
end

return Testkit
