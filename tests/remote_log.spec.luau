-- Stage 4 plan, P2 (reading 11): the rejected-call log folds to at most a
-- line per player and Remote every window, blocks at once.
local Testkit = require("./testkit")
local RemoteLog = require("../src/server/Services/RemoteLog")

local t = Testkit.new("RemoteLog")

local WINDOW = 10

-- Rejections of one player and Remote at `times` (a 1 s flush between),
-- then flushes to `untilTime`: every line logged.
local function run(times: { number }, untilTime: number): { string }
	local log = RemoteLog.new(WINDOW)
	local lines = {}
	local index = 1
	for now = 0, untilTime, 0.5 do
		while times[index] ~= nil and times[index] <= now do
			local line = RemoteLog.reject(log, "Ann", "Voyage_Send", "invalid arguments", times[index])
			if line ~= nil then
				table.insert(lines, line)
			end
			index += 1
		end
		if now % 1 == 0 then
			for _, line in RemoteLog.flush(log, now) do
				table.insert(lines, line)
			end
		end
	end
	return lines
end

t:test("the first rejection is logged at once", function()
	local log = RemoteLog.new(WINDOW)
	Testkit.expectEqual(
		RemoteLog.reject(log, "Ann", "Voyage_Send", "invalid arguments", 0),
		"[Remotes] Voyage_Send from Ann: invalid arguments"
	)
	Testkit.expectEqual(RemoteLog.reject(log, "Ann", "Voyage_Send", "no_ship", 1), nil)
end)

t:test("fifty in a window: one more line with the count and reasons", function()
	local log = RemoteLog.new(WINDOW)
	RemoteLog.reject(log, "Ann", "Voyage_Send", "invalid arguments", 0)
	for i = 1, 49 do
		RemoteLog.reject(log, "Ann", "Voyage_Send", if i % 7 == 0 then "no_ship" else "invalid arguments", i * 0.1)
	end
	Testkit.expectEqual(#RemoteLog.flush(log, 9.9), 0, "nothing before the window ends")
	local lines = RemoteLog.flush(log, 10)
	Testkit.expectEqual(#lines, 1)
	Testkit.expectEqual(
		lines[1],
		"[Remotes] Voyage_Send from Ann: 49 more rejected in 10 s (invalid arguments x42, no_ship x7)"
	)
end)

t:test("steady garbage, one a second for a minute: a line per window", function()
	local times = {}
	for second = 0, 59 do
		table.insert(times, second)
	end
	local lines = run(times, 80)
	-- The first at once, then one per 10 s window while rejections come.
	Testkit.expectEqual(#lines, 7, table.concat(lines, "\n"))
end)

t:test("a quiet window closes: the next rejection is logged at once", function()
	local lines = run({ 0, 25 }, 40)
	Testkit.expectEqual(#lines, 2, table.concat(lines, "\n"))
	Testkit.expectEqual(lines[2], "[Remotes] Voyage_Send from Ann: invalid arguments")
end)

t:test("players and Remotes have their own windows", function()
	local log = RemoteLog.new(WINDOW)
	Testkit.expectTrue(RemoteLog.reject(log, "Ann", "Voyage_Send", "x", 0) ~= nil)
	Testkit.expectTrue(RemoteLog.reject(log, "Bob", "Voyage_Send", "x", 0) ~= nil)
	Testkit.expectTrue(RemoteLog.reject(log, "Ann", "Egg_Open", "x", 0) ~= nil)
	Testkit.expectEqual(RemoteLog.reject(log, "Ann", "Voyage_Send", "x", 1), nil)
end)

t:test("a player who left: their open window's count is logged, then nothing", function()
	local log = RemoteLog.new(WINDOW)
	RemoteLog.reject(log, "Ann", "Voyage_Send", "x", 0)
	for i = 1, 49 do
		RemoteLog.reject(log, "Ann", "Voyage_Send", "x", i * 0.1)
	end
	RemoteLog.reject(log, "Bob", "Voyage_Send", "x", 1)
	RemoteLog.reject(log, "Bob", "Voyage_Send", "x", 2)
	local lines = RemoteLog.forget(log, "Ann", 6)
	Testkit.expectEqual(#lines, 1)
	Testkit.expectEqual(lines[1], "[Remotes] Voyage_Send from Ann: 49 more rejected in 6 s (x x49)")
	-- Bob's window stays; Ann's is gone.
	local later = RemoteLog.flush(log, 20)
	Testkit.expectEqual(#later, 1)
	Testkit.expectTrue(string.find(later[1], "from Bob", 1, true) ~= nil, later[1])
	Testkit.expectTrue(RemoteLog.reject(log, "Ann", "Voyage_Send", "x", 21) ~= nil)
end)

-- Every rejection is in the log: one line at once counts 1, a folded
-- line its N.
local function counted(lines: { string }): number
	local total = 0
	for _, line in lines do
		local more = string.match(line, ": (%d+) more rejected in ")
		total += if more ~= nil then tonumber(more) :: number else 1
	end
	return total
end

t:test("the lines' counts add up to every rejection", function()
	-- Bursts and gaps on a fixed LCG: 0.5 s steps, 0 to 3 calls a step.
	local seed = 12345
	local times = {}
	for step = 0, 400 do
		seed = (seed * 1103515245 + 12345) % 2147483648
		for _ = 1, seed % 4 do
			table.insert(times, step * 0.5)
		end
	end
	local lines = run(times, 400 * 0.5 + 30)
	Testkit.expectEqual(counted(lines), #times, `{#lines} lines`)
end)

t:test("a late flush: the window's real length, and nothing lost", function()
	local log = RemoteLog.new(WINDOW)
	RemoteLog.reject(log, "Ann", "Voyage_Send", "x", 0)
	RemoteLog.reject(log, "Ann", "Voyage_Send", "x", 5)
	RemoteLog.reject(log, "Ann", "Voyage_Send", "x", 18)
	local lines = RemoteLog.flush(log, 25)
	Testkit.expectEqual(lines[1], "[Remotes] Voyage_Send from Ann: 2 more rejected in 25 s (x x2)")
	-- The next window opened at 25: empty, it closes at 35.
	Testkit.expectEqual(#RemoteLog.flush(log, 34), 0)
	Testkit.expectEqual(#RemoteLog.flush(log, 35), 0)
	Testkit.expectTrue(RemoteLog.reject(log, "Ann", "Voyage_Send", "x", 36) ~= nil, "closed: logged at once")
end)

t:test("a block is logged at once", function()
	local log = RemoteLog.new(WINDOW)
	Testkit.expectEqual(
		RemoteLog.blocked(log, "Ann", "Item_AutoSell", 30),
		"[Remotes] Item_AutoSell from Ann: blocked for 30 s"
	)
end)

return t
