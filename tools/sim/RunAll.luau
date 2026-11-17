-- Runs every stage 1 balance simulation and writes a single combined
-- report to reports/stage1.md (the reference player's section also holds
-- SPEC_SYSTEMS §11 sims 7 and 8). Exit code is non-zero if any invariant
-- from CLAUDE.md's stage 1 acceptance criteria failed, so this is safe to
-- wire into CI or a pre-commit check.

local fs = require("@lune/fs")
local process = require("@lune/process")

-- Commit K: the heavy sections' jobs (OpenEggs, ReferencePlayer,
-- EggStream) go first, in one pool of child processes (--jobs J, default
-- min(4, cores); tools/sim/Parallel); then every section writes its part
-- from their results, in the report's order. Each section's time and the
-- total go to the console, never to the report; a warning past five
-- minutes (the owner's rule: at most ten on the auditor's machine, about
-- twice as slow as the owner's).
local Parallel = require("./Parallel")
local OpenEggs = require("./OpenEggs")
local ReferencePlayer = require("./ReferencePlayer")
local EggStream = require("./EggStream")
local CatalogCaps = require("./CatalogCaps")
local ServerEvents = require("./ServerEvents")

local started = os.clock()
local function timedSection(name: string, run: () -> any)
	local from = os.clock()
	local result = run()
	print(string.format("[time] %6.1f s  section %s", os.clock() - from, name))
	return result
end
local jobCount = Parallel.jobCount()
local jobs = {}
local crowdTrials, crowdSeed = ReferencePlayer.TRIALS, ReferencePlayer.REFERENCE_SEED
for _, list in
	{
		OpenEggs.jobs(),
		ReferencePlayer.jobs(),
		EggStream.jobs(),
		CatalogCaps.jobs(),
		ServerEvents.jobs(crowdTrials, crowdSeed),
	}
do
	for _, job in list do
		table.insert(jobs, job)
	end
end
local pooled = timedSection(`jobs ({#jobs} in a pool of {jobCount})`, function()
	return Parallel.run(jobs, jobCount)
end)
local openEggs = timedSection("OpenEggs", function()
	return OpenEggs.run(pooled.OpenEggs)
end)
local mergeChains = timedSection("MergeChains", function()
	return require("./MergeChains").run()
end)
local gateTiming = timedSection("GateTiming", function()
	return require("./GateTiming").run()
end)
local chestPity = timedSection("ChestPity", function()
	return require("./ChestPity").run()
end)
local referencePlayer = timedSection("ReferencePlayer", function()
	return ReferencePlayer.run(pooled.ReferencePlayer)
end)
local eggStream = timedSection("EggStream", function()
	return EggStream.run({ results = pooled.EggStream })
end)
local catalogCaps = timedSection("CatalogCaps", function()
	return CatalogCaps.run(pooled.CatalogCaps)
end)
local marketCrowding = timedSection("MarketCrowding", function()
	return require("./MarketCrowding").run()
end)
local crowds = timedSection("ServerEvents", function()
	return ServerEvents.section(pooled.ServerEvents, pooled.ReferencePlayer.reference, crowdTrials, crowdSeed)
end)
local serverEvents = timedSection("ServerEvents (events)", function()
	return ServerEvents.eventsSection(pooled.ServerEvents, pooled.ReferencePlayer.reference, crowdTrials, crowdSeed)
end)
local sensitivity = timedSection("Sensitivity", function()
	return require("./Sensitivity").run()
end)
local ftueEstimate = timedSection("FtueEstimate", function()
	return require("./FtueEstimate").run()
end)

local sections = {
	openEggs,
	mergeChains,
	gateTiming,
	chestPity,
	referencePlayer,
	eggStream,
	catalogCaps,
	marketCrowding,
	crowds,
	serverEvents,
	sensitivity,
	ftueEstimate,
}

local allPassed = true
for _, section in sections do
	allPassed = allPassed and section.passed
end

local header = {
	"# Stage 1 balance report",
	"",
	`Generated {os.date("%Y-%m-%d %H:%M:%S")} by \`lune run tools/sim/RunAll.luau\`.`,
	"",
	"Verifies the SPEC_SYSTEMS §11 invariants: egg rarity shares and the pity",
	"guarantee hit rate (OpenEggs), merge combinatorics (MergeChains), gate",
	"time doubling (GateTiming), the chest pity guarantee (ChestPity), a",
	"reference player's time to each gate (ReferencePlayer), market",
	"prices and resource-switching (MarketCrowding), crowds of reference",
	"players with items on the shared markets and one player with the",
	"server's events for information (ServerEvents), and K/decay",
	"sensitivity (Sensitivity), and an early estimate of the stage 2",
	"first-minutes window (FtueEstimate). ReferencePlayer sails ship classes",
	"(stage 3 part 1, with §11 sim 8: the class of every sea is needed);",
	"it wears items and buys eggs (stage 3, commit D) -- see its own section.",
	"EggStream: the owner's egg check with the forge's free kind change and",
	"the slot limit (stage 3 commit 5.5, owner's answer 19). CatalogCaps:",
	"the book's section rewards against the cap of the owner's catalog rule",
	"(stage 3 commit I).",
	"",
	`Overall: **{if allPassed then "PASS" else "FAIL"}**`,
	"",
}

local bodyParts = { table.concat(header, "\n") }
for _, section in sections do
	table.insert(bodyParts, section.markdown)
end

local report = table.concat(bodyParts, "\n")
fs.writeFile("reports/stage1.md", report)

local total = os.clock() - started
print("")
print(string.format("[time] %6.1f s  RunAll in all (%d:%02d)", total, total // 60, total % 60))
if total > 300 then
	print("WARNING: RunAll took over 5:00 here -- the owner's rule is 10:00 on a machine twice as slow")
end
print(`RunAll: {if allPassed then "PASS" else "FAIL"} -- wrote reports/stage1.md`)

if not allPassed then
	process.exit(1)
end
