-- RunSlow (tools/sim/RunSlow.luau; owner, 2026-11-19; stage 4 plan, RS1):
-- §11 sim 8's "never rebuilds" in full, in pieces of the pool that add up
-- to one run, and the fingerprint RunAll checks reports/slow.md by.
local Testkit = require("./testkit")
local config = require("../src/shared/data/config")
local ReferenceModel = require("../tools/sim/ReferenceModel")
local ReferencePlayer = require("../tools/sim/ReferencePlayer")

local t = Testkit.new("RunSlow")

-- 200 minutes: gate 4 opens on seeds 223-226 (minutes 128-188), so the
-- tavern's generator of sea 4 is in the pieces too.
t:test("two pieces add up to the whole: the same minutes by sea and the same padded median", function()
	local minutes = 200
	local first = ReferencePlayer.neverPiece(1, 2, minutes)
	local second = ReferencePlayer.neverPiece(3, 4, minutes)
	local whole = ReferencePlayer.neverPiece(1, 4, minutes)
	local pieces = {}
	for _, piece in { first, second } do
		for _, trajectory in piece.trajectories do
			table.insert(pieces, trajectory)
		end
	end
	Testkit.expectEqual(#pieces, 4)
	Testkit.expectEqual(#whole.trajectories, 4)
	local reachedAny = false
	for index, trajectory in whole.trajectories do
		for seaIndex = 1, 9 do
			Testkit.expectEqual(
				pieces[index].seaMinutes[seaIndex],
				trajectory.seaMinutes[seaIndex],
				`trajectory {index}, sea {seaIndex}`
			)
			reachedAny = reachedAny or trajectory.seaMinutes[seaIndex] ~= nil
		end
	end
	Testkit.expectTrue(reachedAny, "200 minutes open some gate")
	local sea4 = false
	for _, trajectory in whole.trajectories do
		sea4 = sea4 or trajectory.seaMinutes[3] ~= nil
	end
	Testkit.expectTrue(sea4, "some trajectory opens gate 4")
	for seaIndex = 1, 9 do
		Testkit.expectEqual(
			ReferenceModel.paddedMedian(pieces, seaIndex, 4),
			ReferenceModel.paddedMedian(whole.trajectories, seaIndex, 4),
			`padded median of sea {seaIndex}`
		)
	end
end)

t:test("the padded median counts a trajectory that never got there as never", function()
	local trajectories = { { seaMinutes = { 5 } }, { seaMinutes = { 7 } }, { seaMinutes = {} } }
	Testkit.expectEqual(ReferenceModel.paddedMedian(trajectories, 1, 3), 7)
	Testkit.expectEqual(ReferenceModel.paddedMedian(trajectories, 1, 5), math.huge)
end)

-- A copy of config with one change to its classes or the older-class factor.
local function changed(edit: (cfg: any) -> ())
	local cfg = table.clone(config)
	cfg.shipClasses = {}
	for classId, class in config.shipClasses do
		local copy = table.clone(class)
		copy.slots = table.clone(class.slots)
		cfg.shipClasses[classId] = copy
	end
	cfg.economy = table.clone(config.economy)
	edit(cfg)
	return cfg
end

t:test("the fingerprint changes with any class's k, price or slots and with olderClassFactor", function()
	local base = ReferencePlayer.rebuildFingerprint(config)
	Testkit.expectEqual(ReferencePlayer.rebuildFingerprint(changed(function() end)), base, "a plain copy")
	for classId, class in config.shipClasses do
		local edits = {
			k = function(cfg)
				cfg.shipClasses[classId].cargoFactor += 0.01
			end,
			price = function(cfg)
				cfg.shipClasses[classId].price = (class.price or 0) + 1
			end,
			slots = function(cfg)
				cfg.shipClasses[classId].slots.crew = (class.slots.crew or 0) + 1
			end,
		}
		for name, edit in edits do
			Testkit.expectTrue(
				ReferencePlayer.rebuildFingerprint(changed(edit)) ~= base,
				`{classId}'s {name} changes the fingerprint`
			)
		end
	end
	Testkit.expectTrue(ReferencePlayer.rebuildFingerprint(changed(function(cfg)
		cfg.economy.olderClassFactor = 0.25
	end)) ~= base, "olderClassFactor changes the fingerprint")
end)

local function slowReport(fingerprint: string, verdict: string): string
	return `# Slow check\n\n| a | b |\n\nFingerprint: \`{fingerprint}\`\n\nOverall: **{verdict}**\n`
end

t:test("RunAll's freshness check reads reports/slow.md's fingerprint and verdict", function()
	local fingerprint = ReferencePlayer.rebuildFingerprint(config)
	local read, passed = ReferencePlayer.readSlowReport(slowReport(fingerprint, "PASS"))
	Testkit.expectEqual(read, fingerprint)
	Testkit.expectEqual(passed, true)
	Testkit.expectTrue((ReferencePlayer.slowFresh(slowReport(fingerprint, "PASS"), config)), "fresh and passed")
	Testkit.expectTrue(not (ReferencePlayer.slowFresh(slowReport(fingerprint, "FAIL"), config)), "a FAIL")
	local brig = changed(function(cfg)
		cfg.shipClasses.brig.cargoFactor += 0.01
	end)
	Testkit.expectTrue(not (ReferencePlayer.slowFresh(slowReport(fingerprint, "PASS"), brig)), "k changed since")
	Testkit.expectTrue(not (ReferencePlayer.slowFresh("# Slow check\n\nOverall: **PASS**\n", config)), "no fingerprint")
	Testkit.expectTrue(not (ReferencePlayer.slowFresh(nil, config)), "no report")
end)

-- RunSlow's results from made-up runs: run (b)'s medians `base` on seas
-- 3-9 and every trajectory of the pieces at `minutes` a sea.
local function slowResults(base: number, minutes: { [number]: number })
	local rows = {}
	for seaIndex = 1, 9 do
		table.insert(rows, { seaIndex = seaIndex, medianMinutes = base })
	end
	local results: { [string]: any } = { reference = { rows = rows } }
	for _, job in ReferencePlayer.slowJobs() do
		local from, to = job.key:match("^never:(%d+)%-(%d+)$")
		if from ~= nil then
			local trajectories = {}
			for _ = tonumber(from) :: number, tonumber(to) :: number do
				table.insert(trajectories, { seaMinutes = table.clone(minutes) })
			end
			results[job.key] = { trajectories = trajectories }
		end
	end
	return results
end

t:test("RunSlow's own report passes RunAll's freshness check, and a faster variant fails it", function()
	local slow = { [3] = 20, [4] = 20, [5] = 20, [6] = 20, [7] = 20, [8] = 20, [9] = 20 }
	local report = ReferencePlayer.slowReport(slowResults(10, slow))
	Testkit.expectTrue(report.passed, "slower everywhere: PASS")
	Testkit.expectTrue((ReferencePlayer.slowFresh(report.markdown, config)), "its report is fresh")
	local faster = table.clone(slow)
	faster[5] = 5
	local failed = ReferencePlayer.slowReport(slowResults(10, faster))
	Testkit.expectTrue(not failed.passed, "faster in sea 5: FAIL")
	Testkit.expectTrue(string.find(failed.markdown, "Overall: **FAIL**", 1, true) ~= nil, "the report says FAIL")
	Testkit.expectTrue(not (ReferencePlayer.slowFresh(failed.markdown, config)), "a FAIL isn't fresh")
end)

return t
