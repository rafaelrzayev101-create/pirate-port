-- SPEC_SYSTEMS §11 sim 8's "never rebuilds" in full -- 3000 minutes of play
-- on 50 trajectories of the report's seeds -- apart from RunAll (owner,
-- 2026-11-19): run it when k or the rebuild rules change, before RunAll,
-- and commit reports/slow.md with them. RunAll runs a smoke version and
-- checks that reports/slow.md was made with the config's classes
-- (ReferencePlayer.rebuildFingerprint) and passed.
--
-- The trajectories go to the pool of tools/sim/Parallel in pieces
-- (ReferencePlayer.slowJobs), with run (b) for the medians; the report
-- doesn't depend on the pool's size. The time goes to the console only.
--
-- Usage: lune run tools/sim/RunSlow.luau [--jobs J]

local fs = require("@lune/fs")
local process = require("@lune/process")

local Parallel = require("./Parallel")
local ReferencePlayer = require("./ReferencePlayer")

local started = os.clock()
local jobCount = Parallel.jobCount()
local jobs = ReferencePlayer.slowJobs()
local pooled = Parallel.run(jobs, jobCount)
local report = ReferencePlayer.slowReport(pooled.ReferencePlayer)
fs.writeFile("reports/slow.md", report.markdown)

local total = os.clock() - started
print("")
print(
	string.format(
		"[time] %6.1f s  RunSlow in all (%d:%02d), %d jobs in a pool of %d",
		total,
		total // 60,
		total % 60,
		#jobs,
		jobCount
	)
)
print(`RunSlow: {if report.passed then "PASS" else "FAIL"} -- wrote reports/slow.md`)

if not report.passed then
	process.exit(1)
end
