-- The sims' heavy jobs in a pool of child Lune processes (stage 3 plan,
-- «Задачи владельца после аудита кода», commit K: RunAll and Ftue at most
-- ten minutes each). A job is a module's named piece of work on its own
-- seeds -- a reference run, a measure, a distribution -- so a child
-- (tools/sim/Job.luau) computes exactly what the parent would: the report
-- stays the same to the byte. The child prints its lines (the [time]
-- ones) and then the result as a Luau literal after MARKER; numbers go
-- through %.17g (a double's exact text) with math.huge and NaN spelled
-- out, so nothing is lost on the way. A decoded table iterates its keys in
-- another order than the child's: the sections read arrays and fixed key
-- lists, never a dictionary's order.
--
-- The pool is fixed, --jobs J (default min(4, the machine's cores)): the
-- time goal and the stop rule are judged at J = 4, so the time on the
-- owner's and the auditor's machines follows from one machine's.

local luau = require("@lune/luau")
local process = require("@lune/process")
local stdio = require("@lune/stdio")
local task = require("@lune/task")

local Parallel = {}

Parallel.DEFAULT_JOBS = 4
Parallel.MARKER = "@@PARALLEL-RESULT@@"
-- The program a child runs (tests point it elsewhere).
Parallel.LUNE = "lune"

export type Job = { module: string, key: string, cost: number? }

-- The modules a child may run a job of (Job.luau requires nothing else).
local MODULES: { [string]: () -> any } = {
	ReferencePlayer = function()
		return require("./ReferencePlayer")
	end,
	OpenEggs = function()
		return require("./OpenEggs")
	end,
	EggStream = function()
		return require("./EggStream")
	end,
	Ftue = function()
		return require("./Ftue")
	end,
	CatalogCaps = function()
		return require("./CatalogCaps")
	end,
	ServerEvents = function()
		return require("./ServerEvents")
	end,
}

local function cores(): number
	local ok, result = pcall(process.exec, "nproc", {})
	if ok and result.ok then
		return tonumber((result.stdout :: string):match("%d+")) or Parallel.DEFAULT_JOBS
	end
	return Parallel.DEFAULT_JOBS
end

-- The pool's size: --jobs N in the script's arguments, else SIM_JOBS,
-- else min(4, cores). 1 runs every job in this process.
function Parallel.jobCount(args: { string }?): number
	local list = args or process.args
	local at = table.find(list, "--jobs")
	local given = if at ~= nil then tonumber(list[at + 1]) else tonumber(process.env.SIM_JOBS)
	if given ~= nil then
		return math.max(1, math.floor(given))
	end
	return math.min(Parallel.DEFAULT_JOBS, cores())
end

local function encodeNumber(value: number): string
	if value ~= value then
		return "0/0"
	elseif value == math.huge then
		return "math.huge"
	elseif value == -math.huge then
		return "-math.huge"
	end
	return string.format("%.17g", value)
end

-- A value as a Luau literal: numbers, strings, booleans and tables of
-- them (no functions, no cycles).
function Parallel.encode(value: any): string
	local kind = type(value)
	if kind == "number" then
		return encodeNumber(value)
	elseif kind == "string" then
		return string.format("%q", value)
	elseif kind == "boolean" then
		return tostring(value)
	elseif kind == "nil" then
		return "nil"
	elseif kind ~= "table" then
		error(`Parallel.encode: a {kind} can't cross to the parent`)
	end
	local parts = {}
	local count = #value
	for index = 1, count do
		table.insert(parts, Parallel.encode(value[index]))
	end
	for key, item in value do
		local inArray = type(key) == "number" and key % 1 == 0 and key >= 1 and key <= count
		if not inArray then
			table.insert(parts, `[{Parallel.encode(key)}]={Parallel.encode(item)}`)
		end
	end
	return "{" .. table.concat(parts, ",") .. "}"
end

function Parallel.decode(text: string): any
	return luau.load("return " .. text, { debugName = "Parallel.decode" })()
end

-- A job in this process.
function Parallel.call(moduleName: string, key: string): any
	local load = MODULES[moduleName]
	assert(load ~= nil, `Parallel: no module {moduleName} for jobs`)
	return load().job(key)
end

-- Every job, results by module and key. Jobs go by cost, the dearest
-- first (the longest job sets the floor of the wall time); count 1 runs
-- them here in their order.
function Parallel.run(jobs: { Job }, count: number): { [string]: { [string]: any } }
	local results: { [string]: { [string]: any } } = {}
	local function store(job: Job, value: any)
		results[job.module] = results[job.module] or {}
		results[job.module][job.key] = value
	end
	if count <= 1 then
		for _, job in jobs do
			store(job, Parallel.call(job.module, job.key))
		end
		return results
	end
	local queue = table.clone(jobs)
	table.sort(queue, function(a, b)
		return (a.cost or 0) > (b.cost or 0)
	end)
	local nextIndex, running = 1, 0
	local failures: { string } = {}
	-- One job in a child: nil, or why it failed.
	local function runOne(job: Job): string?
		local result = process.exec(Parallel.LUNE, { "run", "tools/sim/Job.luau", job.module, job.key }, {
			env = { SIM_JOBS = "1", FTUE_NO_REPORT = "1" },
		})
		local stdout = result.stdout :: string
		local at = string.find(stdout, Parallel.MARKER, 1, true)
		if not result.ok or at == nil then
			return `job {job.module} {job.key} failed ({result.code}):\n{result.stderr}\n{stdout}`
		end
		local before = string.sub(stdout, 1, at - 1)
		if #before > 0 then
			stdio.write(before)
		end
		if #(result.stderr :: string) > 0 then
			stdio.ewrite(result.stderr)
		end
		store(job, Parallel.decode(string.sub(stdout, at + #Parallel.MARKER)))
		return nil
	end
	-- A thrown error (no program to run, a broken literal) counts as a
	-- failure too: the worker always ends, so the wait below ends.
	local function worker()
		while #failures == 0 and nextIndex <= #queue do
			local job = queue[nextIndex]
			nextIndex += 1
			local ok, failure = pcall(runOne, job)
			if not ok then
				failure = `job {job.module} {job.key} failed: {tostring(failure)}`
			end
			if failure ~= nil then
				table.insert(failures, failure)
			end
		end
		running -= 1
	end
	for _ = 1, math.min(count, #queue) do
		running += 1
		task.spawn(worker)
	end
	while running > 0 do
		task.wait(0.05)
	end
	if #failures > 0 then
		error(table.concat(failures, "\n"))
	end
	return results
end

return Parallel
