-- Runs every stage 1 balance simulation and writes a single combined
-- report to reports/stage1.md (the reference player's section also holds
-- SPEC_SYSTEMS §11 sims 7 and 8). Exit code is non-zero if any invariant
-- from CLAUDE.md's stage 1 acceptance criteria failed, so this is safe to
-- wire into CI or a pre-commit check.

local fs = require("@lune/fs")
local process = require("@lune/process")

local openEggs = require("./OpenEggs").run()
local mergeChains = require("./MergeChains").run()
local gateTiming = require("./GateTiming").run()
local chestPity = require("./ChestPity").run()
local referencePlayer = require("./ReferencePlayer").run()
local eggStream = require("./EggStream").run()
local marketCrowding = require("./MarketCrowding").run()
local sensitivity = require("./Sensitivity").run()
local ftueEstimate = require("./FtueEstimate").run()

local sections = {
	openEggs,
	mergeChains,
	gateTiming,
	chestPity,
	referencePlayer,
	eggStream,
	marketCrowding,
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
	"crowding and resource-switching (MarketCrowding), and K/decay",
	"sensitivity (Sensitivity), and an early estimate of the stage 2",
	"first-minutes window (FtueEstimate). ReferencePlayer sails ship classes",
	"(stage 3 part 1, with §11 sim 8: the class of every sea is needed);",
	"it wears items and buys eggs (stage 3, commit D) -- see its own section.",
	"EggStream: the owner's egg check with the forge's free kind change and",
	"the slot limit (stage 3 commit 5.5, owner's answer 19).",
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

print("")
print(`RunAll: {if allPassed then "PASS" else "FAIL"} -- wrote reports/stage1.md`)

if not allPassed then
	process.exit(1)
end
