-- One job of tools/sim/Parallel in a child process:
--   lune run tools/sim/Job.luau <module> <key>
-- prints the job's own lines, then Parallel.MARKER and its result as a
-- Luau literal for the parent.

local process = require("@lune/process")
local stdio = require("@lune/stdio")
local Parallel = require("./Parallel")

-- A child never writes a report or starts a pool of its own, whatever
-- environment it was given.
process.env.FTUE_NO_REPORT = "1"
process.env.SIM_JOBS = "1"

local moduleName, key = process.args[1], process.args[2]
assert(moduleName ~= nil and key ~= nil, "usage: lune run tools/sim/Job.luau <module> <key>")
local result = Parallel.call(moduleName, key)
stdio.write(Parallel.MARKER)
stdio.write(Parallel.encode(result))
stdio.write("\n")
