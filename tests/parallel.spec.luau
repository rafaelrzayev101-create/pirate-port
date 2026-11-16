-- The sims' pool of child processes (tools/sim/Parallel; stage 3 plan,
-- commit K): a result crosses to the parent exactly, a failing child or a
-- program that can't start raises instead of hanging.
local Testkit = require("./testkit")
local Parallel = require("../tools/sim/Parallel")

local t = Testkit.new("Parallel")

local function same(a: any, b: any, path: string): (boolean, string)
	if type(a) ~= type(b) then
		return false, `{path}: {type(a)} vs {type(b)}`
	end
	if type(a) == "number" then
		if a ~= a then
			return b ~= b, path
		end
		-- -0 and 0 compare equal: tell them apart by 1 / x.
		return a == b and (a ~= 0 or 1 / a == 1 / b), path
	end
	if type(a) ~= "table" then
		return a == b, path
	end
	for key, value in a do
		local ok, where = same(value, b[key], `{path}.{tostring(key)}`)
		if not ok then
			return false, where
		end
	end
	for key in b do
		if a[key] == nil then
			return false, `{path}.{tostring(key)}: extra`
		end
	end
	return true, path
end

t:test("a result crosses exactly: doubles to the bit, inf, NaN, -0, strings, odd keys, holes", function()
	local value = {
		numbers = { math.huge, -math.huge, 0 / 0, -0, 5e-324, 2 ^ 53 + 2, 0.1 + 0.2, 1 / 3 },
		nested = { deeper = { 1, 2, 3 } },
		quote = 'a "b" \\ c\nd\re\0f',
		cyrillic = "Тихая бухта · 25%",
		[true] = "yes",
		[1.5] = "half",
		[-3] = "minus",
		holes = { [1] = "a", [2] = "b", [4] = "d", [10] = "j" },
		flag = false,
	}
	local back = Parallel.decode(Parallel.encode(value))
	local ok, where = same(value, back, "value")
	Testkit.expectTrue(ok, where)
	Testkit.expectEqual(#back.holes >= 2, true)
	-- Functions can't cross.
	Testkit.expectEqual(pcall(Parallel.encode, { f = print }), false)
end)

t:test("a child computes what this process does (two jobs, a pool of two)", function()
	local keys = { "rarity:gold", "rarity:silver" }
	local jobs = {}
	for _, key in keys do
		table.insert(jobs, { module = "OpenEggs", key = key })
	end
	local pooled = Parallel.run(jobs, 2)
	for _, key in keys do
		local ok, where = same(Parallel.call("OpenEggs", key), pooled.OpenEggs[key], key)
		Testkit.expectTrue(ok, where)
	end
end)

t:test("a failing child raises (an unknown job), with the job named", function()
	local ok, message = pcall(Parallel.run, { { module = "EggStream", key = "nope" } }, 2)
	Testkit.expectEqual(ok, false)
	Testkit.expectTrue(string.find(tostring(message), "EggStream nope failed", 1, true) ~= nil, tostring(message))
end)

t:test("a program that can't start raises, not hangs", function()
	local saved = Parallel.LUNE
	Parallel.LUNE = "no-such-lune-for-the-test"
	local ok, message = pcall(Parallel.run, { { module = "EggStream", key = "basic:7" } }, 2)
	Parallel.LUNE = saved
	Testkit.expectEqual(ok, false)
	Testkit.expectTrue(string.find(tostring(message), "failed", 1, true) ~= nil, tostring(message))
end)

return t
