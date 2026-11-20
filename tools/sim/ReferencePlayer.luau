-- SPEC_SYSTEMS §1/§11 simulations 3 and 8: the reference player's time to
-- each gate, with ship classes (stage 3 plan, part 1, decisions 5-6). The
-- model lives in ReferenceModel.luau; this file runs its variants and
-- renders the report section:
--   (a) no level purchases (rebuilds into the sea's class still bought:
--       without them the boats never leave sea 2);
--   (b) the game: levels per class (GAME_DESIGN §13, CostCurve.upgradePrice,
--       c0 * 1.15^L * 10^(m-1)), rebuilds, ships on their class's route.
--       THIS is the run SPEC_SYSTEMS §11's +/-20% criterion (on the median)
--       is checked against, seas 2-9; sea 1 is checked by the first-minutes
--       scenario with ftueBoost (§11 sim 9), so its row is info only here;
--   (c) comparison only, never tuned: the disproven flat cost (100 * 1.15^L,
--       no sea scaling) with one level table carried over every class;
--   (d) run (b) with no voyage events (chests and mutations): the spread's
--       share from events;
--   §11 sim 8: "never rebuilds" and "skips the class of sea n" (n = 3-9),
--       each no faster than (b) by the median. "Never rebuilds" in full
--       (3000 minutes, 50 trajectories) is tools/sim/RunSlow.luau's
--       (owner, 2026-11-19); here a smoke version, and the check that
--       reports/slow.md was made with this config's classes.
-- k of each class is calibrated on seeds 444 without the bosses of seas
-- 2-7 (CalibrateReference.luau, commit E); the verdict is on these seeds
-- (222), with them.

local fs = require("@lune/fs")
local CostCurve = require("../../src/shared/logic/CostCurve")
local Ships = require("../../src/shared/logic/Ships")
local WarehouseCapacity = require("./WarehouseCapacity")
local Voyage = require("../../src/shared/logic/Voyage")
local VoyageEvents = require("../../src/shared/logic/VoyageEvents")
local Economy = require("../../src/shared/logic/Economy")
local Boss = require("../../src/shared/logic/Boss")
local NumberFormat = require("../../src/shared/logic/NumberFormat")
local itemDefs = require("../../src/shared/data/items")
local config = require("../../src/shared/data/config")
local ReferenceModel = require("./ReferenceModel")
local CatalogEggs = require("./CatalogEggs")

-- Commit K: each reference run's and measure's time to the console, never
-- to the report (it must not depend on the machine).
local function timed<T>(label: string, run: () -> T): T
	local started = os.clock()
	local result = run()
	print(string.format("[time] %6.1f s  %s", os.clock() - started, label))
	return result
end
local function timedRun(opts)
	local keys = {}
	for key, value in opts do
		if type(value) ~= "table" and type(value) ~= "function" then
			table.insert(keys, `{key}={tostring(value)}`)
		end
	end
	table.sort(keys)
	return timed(`reference run {table.concat(keys, " ")}`, function()
		return ReferenceModel.run(opts)
	end)
end

-- Commit K: the section's runs and measures are jobs of tools/sim/Parallel
-- built by key (JOBS, filled below the helpers, each on its own seeds);
-- RESULTS holds what the pool brought, and got() builds a missing one here.
local JOBS: { [string]: () -> any } = {}
local RESULTS: { [string]: any } = {}
local function got(key: string): any
	local value = RESULTS[key]
	if value == nil then
		local build = JOBS[key]
		assert(build ~= nil, `ReferencePlayer: no job {key}`)
		value = build()
		RESULTS[key] = value
	end
	return value
end
local eggDefs = require("../../src/shared/data/eggs")

local ReferencePlayer = {}

local TOLERANCE = 0.20 -- +/-20% per SPEC_SYSTEMS §1
local LAST_SEA_TO_SIMULATE = 9 -- crossing into sea 10, the last gated sea
local FIRST_CHECKED_SEA = 2 -- sea 1 is the FTUE scenario's job
local TRIALS = 200
-- Seas whose time to the next gate is the owner's expected deviation
-- (docs/plans/stage2.md, edit 10, owner question 2), shown outside the
-- verdict until stage 3's per-sea lever. The lever (k) came with stage 3
-- part 1 and seas 6-7 are back inside +/-20%, so the mark is lifted (the
-- owner allowed it in advance, DECISIONS 2026-11-07).
local EXPECTED_DEVIATION_SEAS: { [number]: boolean } = {}
-- p10 .. p90 width of each sea in points of its target, from
-- reports/stage1.md before stage 3 (the stage 1 model), to compare with
-- (stage 3 plan, part 1, decision 6).
local STAGE1_WIDTH = { [2] = 38.3, [3] = 51.7, [4] = 49.6, [5] = 59.0, [6] = 65.8, [7] = 52.1, [8] = 59.7, [9] = 38.5 }
-- The stage 1 closest fit by the median on seas 2-3 (r = 86); shown for
-- information with the same k (SPEC_SYSTEMS §1, edit 10: the owner keeps 84).
local CLOSEST_FIT_R = 86
-- Sea 1 of the first-minutes scenario: gate 2 at 3:01 in
-- reports/stage2_ftue.md (tools/sim/Ftue.luau); update it with that gate.
local SCENARIO_SEA1_MINUTES = 181 / 60
-- §11 sim 8 "never rebuilds" stops a trajectory after this much play:
-- boats buying eggs for thousands of minutes cost more than the rest of
-- the report (commit D; with the storms in the reference, S2b, a boat's
-- trajectory opens four times the eggs). The full check -- 3000 minutes
-- on 50 trajectories -- is tools/sim/RunSlow.luau, run when k or the
-- rebuild rules change (owner, 2026-11-19). RunAll keeps a smoke version
-- (my numbers, stage 4 plan, RS1): its margin is huge -- sea 5 alone takes
-- the variant some 20 times the reference's -- so 10 trajectories and
-- 1000 minutes still see seas 3-4, and RunSlow the rest.
local NEVER_SMOKE_CAP_MINUTES = 1000
local NEVER_SMOKE_TRIALS = 10
local NEVER_FULL_CAP_MINUTES = 3000
local NEVER_FULL_TRIALS = 50
-- RunSlow's trajectories go to the pool in pieces of this many (trajectory
-- i is seed REFERENCE_SEED + i in any piece, so the pieces add up to one
-- run).
local NEVER_PIECE = 2
local SLOW_REPORT = "reports/slow.md"
-- The storms in the reference (owner's answer 24): their share of income,
-- the mean over seas 3-9, within this band (stage 4 plan, reading 16).
local STORM_FIRST_SEA = 3
local STORM_SHARE_LOW, STORM_SHARE_HIGH = 0.10, 0.15
-- The report's seeds: trajectory i runs on seed REFERENCE_SEED + i.
local REFERENCE_SEED = 222
-- Run (b)'s trials and seeds, for runs compared with it trajectory by
-- trajectory (ServerEvents' crowds in RunAll).
ReferencePlayer.TRIALS = TRIALS
ReferencePlayer.REFERENCE_SEED = REFERENCE_SEED

local function renderRun(title: string, run, checkPassFail: boolean): ({ string }, boolean)
	local lines = { `### {title}`, "" }
	table.insert(
		lines,
		"| Sea -> gate | Target T(n), min | Mean, min | Delta (mean) | Median, min | Delta (median) | p10 .. p90, min | Cargo L | Speed L | new goods, units/min | Chest share | Storm share | First-entry event share | All ships rebuilt | First rebuild, min | OK (median) |"
	)
	table.insert(
		lines,
		"| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |"
	)

	local passed = true
	local expectedNotes = {}
	for _, row in run.rows do
		local expected = checkPassFail and EXPECTED_DEVIATION_SEAS[row.seaIndex] == true
		local checked = checkPassFail and row.seaIndex >= FIRST_CHECKED_SEA and not expected
		local inside = math.abs(row.medianDelta) <= TOLERANCE and row.reached == TRIALS
		local ok = not checked or inside
		passed = passed and ok
		if expected then
			table.insert(
				expectedNotes,
				string.format("%d -> %d %+.1f%%", row.seaIndex, row.seaIndex + 1, row.medianDelta * 100)
			)
		end
		table.insert(
			lines,
			string.format(
				"| %d -> %d | %.0f | %.1f | %+.1f%% | %.1f | %+.1f%% | %.1f .. %.1f | %.1f | %.1f | %.0f | %.1f%% | %.1f%% | %.1f%% | %.0f%% | %s | %s |",
				row.seaIndex,
				row.seaIndex + 1,
				row.targetMinutes,
				row.measuredMinutes,
				row.delta * 100,
				row.medianMinutes,
				row.medianDelta * 100,
				row.p10Minutes,
				row.p90Minutes,
				row.cargoLevel,
				row.speedLevel,
				row.unitsPerMinute,
				row.chestShare * 100,
				row.stormShare * 100,
				row.seaEventShare * 100,
				row.allRebuiltShare * 100,
				if row.firstRebuildMinute then string.format("%.1f", row.firstRebuildMinute) else "--",
				if expected then "expected" elseif not checked then "info" elseif ok then "PASS" else "FAIL"
			)
		)
	end

	local spread = run.cumulativeSpread
	local cumulativeOk = spread ~= nil and math.abs(spread.median - 189) / 189 <= TOLERANCE
	passed = passed and (not checkPassFail or cumulativeOk)
	table.insert(
		lines,
		string.format(
			"Cumulative time to sea 7: mean %.1f min, median %.1f (p10 .. p90 %.1f .. %.1f) (target ~189 min)%s",
			run.cumulativeToSea7 or -1,
			if spread then spread.median else -1,
			if spread then spread.p10 else -1,
			if spread then spread.p90 else -1,
			if checkPassFail then ` -- by the median: {if cumulativeOk then "PASS" else "FAIL"}` else " (info)"
		)
	)
	if checkPassFail and #expectedNotes > 0 then
		table.insert(lines, "")
		table.insert(lines, `Expected deviation, outside the verdict: {table.concat(expectedNotes, ", ")}.`)
	end
	table.insert(lines, "")
	return lines, passed
end

local function rowOf(run, seaIndex: number)
	for _, row in run.rows do
		if row.seaIndex == seaIndex then
			return row
		end
	end
	error(`no row for sea {seaIndex}`)
end

local function savingsRange(withUpgrades, noPurchases): (number, number)
	local low, high = math.huge, -math.huge
	for index, row in withUpgrades.rows do
		if row.seaIndex >= FIRST_CHECKED_SEA then
			local savings = 1 - row.measuredMinutes / noPurchases.rows[index].measuredMinutes
			low, high = math.min(low, savings), math.max(high, savings)
		end
	end
	return low, high
end

local function gameCost(cfg)
	return function(level, seaIndex)
		return CostCurve.upgradePrice(level, seaIndex, cfg.costCurve)
	end
end

-- SPEC_SYSTEMS §11 sim 7 (stage 3 plan, part 6, task 1), for information:
-- the reference with the gifts for play time against run (b), on the same
-- seeds, so the gain is a difference per trajectory.
-- The reference's eggs (stage 3 plan, commit D), for information: by sea,
-- the coins it spends on eggs against levels and classes, the eggs it
-- buys, and the share of the fleet's income its worn items give at the
-- gate (medians over the trajectories that reached the gate). "The main
-- purchase" (GAME_DESIGN §3) is read as eggs over levels and classes
-- together; the owner's budget sets the numbers, so this is a finding,
-- not a verdict.
local function eggLines(reference, noEvents, lastSea: number): { string }
	local lines = {
		"### The reference buys eggs (commit D, info)",
		"",
		"SPEC_SYSTEMS §1: an egg is bought when it brings the gate nearer, by its expected gain (the pool by the rarity shares at the player's luck, each find where «Надеть» would put it). Finds are merged and worn, never sold; chest and gift eggs open too.",
		"",
		"| Sea | Eggs bought, median | Eggs opened (bought, chests, gifts), median (p10 .. p90) | Coins on eggs / (levels + classes + eggs), median | Eggs the main purchase | Worn items' share of income at the gate, median |",
		"| --- | --- | --- | --- | --- | --- |",
	}
	local totals = {}
	for seaIndex = 2, lastSea do
		local bought, opened, shares, items = {}, {}, {}, {}
		local main = 0
		local counted = 0
		for index, trajectory in reference.trajectories do
			if trajectory.seaMinutes[seaIndex] ~= nil then
				counted += 1
				table.insert(bought, trajectory.eggsBought[seaIndex] or 0)
				table.insert(opened, trajectory.eggsOpenedBySea[seaIndex] or 0)
				local spend = trajectory.spend[seaIndex]
					or { levels = 0, classes = 0, eggs = 0, shipyard = 0, tavern = 0 }
				-- The shipyard's goods (5.6b) and the tavern (5.4) count with
				-- the levels and classes.
				local other = spend.levels + spend.classes + (spend.shipyard or 0) + (spend.tavern or 0)
				local all = other + spend.eggs
				table.insert(shares, if all > 0 then spend.eggs / all * 100 else 0)
				main += if spend.eggs > other then 1 else 0
				table.insert(items, (trajectory.itemShareAtGate[seaIndex] or 0) * 100)
				-- Over the launch's seas: later seas' coins (x10 a sea)
				-- would swamp the rest.
				if seaIndex <= config.launchLastSea then
					local total = totals[index] or { eggs = 0, other = 0 }
					total.eggs += spend.eggs
					total.other += other
					totals[index] = total
				end
			end
		end
		if counted > 0 then
			table.insert(
				lines,
				string.format(
					"| %d | %.0f | %.0f (%.0f .. %.0f) | %.0f%% | %d of %d | %.0f%% |",
					seaIndex,
					ReferenceModel.spreadOf(bought).median,
					ReferenceModel.spreadOf(opened).median,
					ReferenceModel.spreadOf(opened).p10,
					ReferenceModel.spreadOf(opened).p90,
					ReferenceModel.spreadOf(shares).median,
					main,
					counted,
					ReferenceModel.spreadOf(items).median
				)
			)
		end
	end
	local overall = {}
	for _, total in totals do
		local all = total.eggs + total.other
		table.insert(overall, if all > 0 then total.eggs / all * 100 else 0)
	end
	table.insert(lines, "")
	table.insert(
		lines,
		string.format(
			"Over the launch's seas 2-%d, eggs take a median %.0f%% of the coins spent on purchases.",
			config.launchLastSea,
			if #overall > 0 then ReferenceModel.spreadOf(overall).median else 0
		)
	)
	-- Shop eggs at one instant (commit 5.1): no shop egg while a find that
	-- raises the income waits for a ship (the expectation counts what is
	-- worn), so coins pile up until the ship docks and go at once.
	local bursts, most, mostIndex = {}, nil, 0
	for index, trajectory in reference.trajectories do
		local burst = trajectory.eggBurst
		table.insert(bursts, burst.count)
		if most == nil or burst.count > most.count then
			most, mostIndex = burst, index
		end
	end
	local burstSpread = ReferenceModel.spreadOf(bursts)
	table.insert(
		lines,
		string.format(
			"Most shop eggs at one instant, per trajectory: median %d (p10 .. p90 %d .. %d); the most %d (seed %d, sea %d, minute %.0f). No shop egg while a find that raises the income waits for a ship at sea (the expectation counts what is worn), so the coins saved meanwhile go at once when the ship docks.",
			burstSpread.median,
			burstSpread.p10,
			burstSpread.p90,
			if most then most.count else 0,
			REFERENCE_SEED + mostIndex,
			if most then most.sea else 0,
			if most then most.minute else 0
		)
	)
	-- The model's own check: no hold copy «Надеть» or a merge would still
	-- take at any gate, over every trajectory.
	local missed = 0
	for _, trajectory in reference.trajectories do
		missed += trajectory.missedAtGate
	end
	table.insert(
		lines,
		string.format(
			"Model check: hold copies «Надеть» or a merge would still take at a gate, over all %d trajectories: %d -- %s.",
			#reference.trajectories,
			missed,
			if missed == 0 then "PASS" else "FAIL"
		)
	)
	-- The spread: run (d) has no voyage events, and with items its rest is
	-- the luck of the finds (egg rolls, event and chest items).
	local widths = {}
	for seaIndex = 2, lastSea do
		local b, d = rowOf(reference, seaIndex), rowOf(noEvents, seaIndex)
		table.insert(
			widths,
			string.format("%d: %.0f / %.0f", seaIndex, b.p90Minutes - b.p10Minutes, d.p90Minutes - d.p10Minutes)
		)
	end
	table.insert(
		lines,
		`p10 .. p90 width by sea, min, run (b) / run (d) without voyage events -- the rest of (d) is the finds' luck: {table.concat(
			widths,
			"; "
		)}.`
	)
	table.insert(lines, "")
	return lines
end

-- The bosses of seas 2-7 (commit E; owner's answer 7, question 12), for
-- information: their coins' share of each sea's income, the minute of the
-- first win after its sea's gate, how often the boss opened before the
-- next gate, the eggs bought for a boss's power; and run (b) with the
-- bosses opening at T(n)/2 instead of T(n) (owner question 12's numbers).
local function bossLines(reference, half, bare): { string }
	local lines = {
		"### The bosses of seas 2-7 (commit E, info)",
		"",
		`A sea's boss opens {config.bossRules.openAfterSeaTimes} x T(n) of play after its gate (sea 2: not before 11:00 of the scenario's clock); the requirement is its class in the sea's weakest commons; the first win pays 10 M of its sea and a rare find. The reference fights as soon as its fleet is strong enough; an egg for a boss is the purchase of the eggs that reach the requirement, paid back by the boss's coins, not while a find that raises the power waits for a ship at sea. One day: no repeats.`,
		"",
		"| Sea | Requirement | Bosses' share of the sea's income, median (p10 .. p90) | First win, min after the sea's gate, median (p10 .. p90) | Opened before the next gate | Eggs bought for it, median (p10 .. p90, max) | Won |",
		"| --- | --- | --- | --- | --- | --- | --- |",
	}
	for seaIndex = 2, config.launchLastSea do
		local bossId = config.seas[seaIndex].bossId
		local def = bossId and config.bosses[bossId]
		if def ~= nil then
			local shares, minutes, eggsFor = {}, {}, {}
			local opened, won, counted = 0, 0, 0
			for _, trajectory in reference.trajectories do
				if trajectory.seaMinutes[seaIndex] ~= nil then
					counted += 1
					local income = trajectory.income[seaIndex] or 0
					table.insert(shares, if income > 0 then (trajectory.bossValue[seaIndex] or 0) / income * 100 else 0)
					opened += if trajectory.bossOpenBeforeGate[seaIndex] then 1 else 0
					table.insert(eggsFor, trajectory.bossEggs[seaIndex] or 0)
				end
				local minute = trajectory.bossWinMinute[seaIndex]
				if minute ~= nil then
					won += 1
					table.insert(minutes, minute)
				end
			end
			local spread = if #minutes > 0 then ReferenceModel.spreadOf(minutes) else nil
			local share = if #shares > 0 then ReferenceModel.spreadOf(shares) else nil
			local eggSpread = if #eggsFor > 0 then ReferenceModel.spreadOf(eggsFor) else nil
			local most = 0
			for _, n in eggsFor do
				most = math.max(most, n)
			end
			table.insert(
				lines,
				string.format(
					"| %d | %s | %s | %s | %d of %d | %s | %d of %d |",
					seaIndex,
					NumberFormat.shortUp(Boss.requiredPower(def, config, itemDefs)),
					if share then string.format("%.0f%% (%.0f .. %.0f%%)", share.median, share.p10, share.p90) else "--",
					if spread then string.format("%.1f (%.1f .. %.1f)", spread.median, spread.p10, spread.p90) else "--",
					opened,
					counted,
					if eggSpread
						then string.format(
							"%.0f (%.0f .. %.0f, %d)",
							eggSpread.median,
							eggSpread.p10,
							eggSpread.p90,
							most
						)
						else "--",
					won,
					#reference.trajectories
				)
			)
		end
	end
	-- The boarders (commit 5.2): within one trajectory, the first wins the
	-- bare fleet power alone would have missed; and the same seeds without
	-- their damage in the check -- the first win earlier, later or the same
	-- (the trajectories part once the boss eggs differ).
	table.insert(lines, "")
	table.insert(
		lines,
		"Boarders (seas 5+, commit 5.2): the effective power is the fleet power x (1 + their boss damage). Decided by them: at the first win the bare fleet power fell short. And the same seeds, as far, with the bare fleet power in the check:"
	)
	table.insert(lines, "")
	table.insert(
		lines,
		"| Sea | Decided by the boarders | First win with them, median (p10 .. p90) | Without, median (p10 .. p90) | Earlier / later / same |"
	)
	table.insert(lines, "| --- | --- | --- | --- | --- |")
	for seaIndex = 5, config.launchLastSea do
		local with, without, decided, won = {}, {}, 0, 0
		local earlier, later, same = 0, 0, 0
		for index, trajectory in reference.trajectories do
			local a = trajectory.bossWinMinute[seaIndex]
			local b = bare.trajectories[index].bossWinMinute[seaIndex]
			if a ~= nil then
				table.insert(with, a)
				won += 1
				if trajectory.bossWonByDamage[seaIndex] then
					decided += 1
				end
			end
			if b ~= nil then
				table.insert(without, b)
			end
			if a ~= nil and b ~= nil then
				if a < b - 1e-9 then
					earlier += 1
				elseif a > b + 1e-9 then
					later += 1
				else
					same += 1
				end
			end
		end
		local function spreadText(list: { number }): string
			if #list == 0 then
				return "--"
			end
			local spread = ReferenceModel.spreadOf(list)
			return string.format("%.1f (%.1f .. %.1f)", spread.median, spread.p10, spread.p90)
		end
		table.insert(
			lines,
			string.format(
				"| %d | %d of %d | %s | %s | %d / %d / %d |",
				seaIndex,
				decided,
				won,
				spreadText(with),
				spreadText(without),
				earlier,
				later,
				same
			)
		)
	end
	local medians = {}
	for seaIndex = 3, config.launchLastSea do
		table.insert(medians, string.format("%d: %+.0f%%", seaIndex, rowOf(half, seaIndex).medianDelta * 100))
	end
	table.insert(lines, "")
	table.insert(
		lines,
		`With the bosses opening at T(n)/2 (question 12's variant (а)), same k: {table.concat(medians, "; ")} by the median.`
	)
	table.insert(lines, "")
	return lines
end

-- Commit 5.3: the worn pets' bonuses at each gate from gate 4 -- coins
-- (every ship's cargo; the share of the fleet's income is 1 - 1/(1 + it))
-- and luck, median and p10-p90 -- and the trajectories at the owner's caps.
local function petLines(reference): { string }
	local lines = {
		"### Pets (stage 3 commit 5.3)",
		"",
		"| Gate | Coins bonus, median (p10 .. p90) | Share of the fleet's income | Luck bonus, median (p10 .. p90) | At the coins cap | At the luck cap |",
		"| --- | --- | --- | --- | --- | --- |",
	}
	for gate = 4, LAST_SEA_TO_SIMULATE + 1 do
		local coins, luck, share = {}, {}, {}
		local coinsCapped, luckCapped = 0, 0
		for _, trajectory in reference.trajectories do
			local pets = trajectory.petsAtGate and trajectory.petsAtGate[gate - 1]
			if pets ~= nil then
				table.insert(coins, pets.coins * 100)
				table.insert(luck, pets.luck * 100)
				table.insert(share, (1 - 1 / (1 + pets.coins)) * 100)
				coinsCapped += if pets.coins >= config.pets.coinCap - 1e-9 then 1 else 0
				luckCapped += if pets.luck >= config.pets.luckCap - 1e-9 then 1 else 0
			end
		end
		if #coins > 0 then
			local c, l, sh =
				ReferenceModel.spreadOf(coins), ReferenceModel.spreadOf(luck), ReferenceModel.spreadOf(share)
			table.insert(
				lines,
				string.format(
					"| %d | +%.1f%% (%.1f .. %.1f) | %.1f%% | +%.1f%% (%.1f .. %.1f) | %d of %d | %d of %d |",
					gate,
					c.median,
					c.p10,
					c.p90,
					sh.median,
					l.median,
					l.p10,
					l.p90,
					coinsCapped,
					#coins,
					luckCapped,
					#coins
				)
			)
		end
	end
	table.insert(lines, "")
	return lines
end

-- Commit 5.4: the captains' share of the fleet's income at each gate from
-- gate 5 (from eggs and the tavern), the tavern's share of the coins spent
-- in seas 4-7 and its captains bought, and the bosses the legendaries'
-- skills decided (without Anne Bonny's and Zheng Shi's multipliers the
-- first win's effective power fell short).
local function captainLines(reference): { string }
	local lines = {
		"### Captains and the tavern (stage 3 commit 5.4)",
		"",
		"| Gate | Captains' share of the fleet's income, median (p10 .. p90) |",
		"| --- | --- |",
	}
	for gate = config.tavern.opensAtSea + 1, LAST_SEA_TO_SIMULATE + 1 do
		local shares = {}
		for _, trajectory in reference.trajectories do
			local share = trajectory.captainShareAtGate and trajectory.captainShareAtGate[gate - 1]
			if share ~= nil then
				table.insert(shares, share * 100)
			end
		end
		if #shares > 0 then
			local spread = ReferenceModel.spreadOf(shares)
			table.insert(
				lines,
				string.format("| %d | %.1f%% (%.1f .. %.1f) |", gate, spread.median, spread.p10, spread.p90)
			)
		end
	end
	local tavernShare, bought = {}, {}
	for _, trajectory in reference.trajectories do
		local tavern, all = 0, 0
		for seaIndex = config.tavern.opensAtSea, config.launchLastSea do
			local spend = trajectory.spend[seaIndex]
			if spend ~= nil then
				tavern += spend.tavern or 0
				all += spend.levels + spend.classes + spend.eggs + (spend.shipyard or 0) + (spend.tavern or 0)
			end
		end
		if all > 0 then
			table.insert(tavernShare, tavern / all * 100)
			table.insert(bought, trajectory.tavernBought or 0)
		end
	end
	if #tavernShare > 0 then
		local share, count = ReferenceModel.spreadOf(tavernShare), ReferenceModel.spreadOf(bought)
		table.insert(lines, "")
		table.insert(
			lines,
			string.format(
				"The tavern takes a median %.1f%% (p10 .. p90 %.1f .. %.1f) of the coins spent in seas %d-%d; captains bought there: median %.0f (p10 .. p90 %.0f .. %.0f) (info).",
				share.median,
				share.p10,
				share.p90,
				config.tavern.opensAtSea,
				config.launchLastSea,
				count.median,
				count.p10,
				count.p90
			)
		)
	end
	local decided = {}
	for seaIndex = 5, config.launchLastSea do
		local won, bySkill = 0, 0
		for _, trajectory in reference.trajectories do
			if trajectory.bossWinMinute[seaIndex] ~= nil then
				won += 1
				bySkill += if trajectory.bossWonBySkill and trajectory.bossWonBySkill[seaIndex] then 1 else 0
			end
		end
		table.insert(decided, string.format("sea %d: %d of %d", seaIndex, bySkill, won))
	end
	table.insert(lines, "")
	table.insert(lines, `First boss wins the captains' skills decided: {table.concat(decided, "; ")} (info).`)
	table.insert(lines, "")
	return lines
end

-- Commit 5.5: the forge -- kind changes and rarity ups per trajectory,
-- the kind changes of copies of a sea past the furthest, the forge's share
-- of the coins spent in its seas; validate's worst rarity up against the
-- best first level. The owner's egg check with the kind change and the
-- slot limit is EggStream's own section (owner's answer 19).
local function forgeLines(reference): { string }
	local Validate = require("../validate/Validate")
	local lines = { "### The forge (stage 3 commit 5.5; info)", "" }
	local kinds, past, ups, shares = {}, 0, {}, {}
	local allKinds = 0
	for _, trajectory in reference.trajectories do
		table.insert(kinds, trajectory.forgeKinds or 0)
		table.insert(ups, trajectory.forgeRarity or 0)
		allKinds += trajectory.forgeKinds or 0
		past += trajectory.forgeKindsPastSea or 0
		local forge, all = 0, 0
		for seaIndex = config.forge.opensAtSea, config.launchLastSea do
			local spend = trajectory.spend[seaIndex]
			if spend ~= nil then
				forge += spend.forge or 0
				all += spend.levels + spend.classes + spend.eggs + (spend.shipyard or 0) + (spend.tavern or 0) + (spend.forge or 0)
			end
		end
		if all > 0 then
			table.insert(shares, forge / all * 100)
		end
	end
	local k, u = ReferenceModel.spreadOf(kinds), ReferenceModel.spreadOf(ups)
	table.insert(
		lines,
		string.format(
			"Kind changes a trajectory: median %.0f (p10 .. p90 %.0f .. %.0f), %.0f%% of them of copies of a sea past the furthest; rarity ups: median %.0f (p10 .. p90 %.0f .. %.0f).",
			k.median,
			k.p10,
			k.p90,
			if allKinds > 0 then past / allKinds * 100 else 0,
			u.median,
			u.p10,
			u.p90
		)
	)
	if #shares > 0 then
		local share = ReferenceModel.spreadOf(shares)
		table.insert(lines, "")
		table.insert(
			lines,
			string.format(
				"The forge takes a median %.1f%% (p10 .. p90 %.1f .. %.1f) of the coins spent in seas %d-%d.",
				share.median,
				share.p10,
				share.p90,
				config.forge.opensAtSea,
				config.launchLastSea
			)
		)
	end
	local problems = {}
	Validate.forgeProblems(function(message)
		table.insert(problems, message)
	end)
	local worst = Validate.forgeWorstRarity
	table.insert(lines, "")
	table.insert(
		lines,
		string.format(
			"validate: the best rarity up a coin is %.2f of the best first level (%s); %d problem(s).",
			worst.ratio,
			worst.label,
			#problems
		)
	)
	table.insert(lines, "")
	return lines
end

-- Commit G: the book's thresholds 25 / 50 / 75 / 100% of each launch
-- sea's section at the reference -- the trajectories that reach each, the
-- minute of play (median, p10-p90) and the eggs of that sea opened by
-- then (bought, from chests and gifts; their price in basic eggs).
local function thresholdHeader(): string
	local cells = { "Section", "Rows" }
	for _, pct in config.catalog.rewards.thresholds do
		table.insert(cells, `{pct}%`)
	end
	return "| " .. table.concat(cells, " | ") .. " |"
end

local function catalogLines(reference): { string }
	local lines = {
		"### The item book's thresholds (stage 3 commit G; info)",
		"",
		"(a) The measure of question 11: basic eggs of sea n to bring sea n's section to each threshold -- a section counts its normal rows of rarities common .. legendary (commit I), found by a row's first normal copy; eggs only, luck 1, the golden drop a gold copy; the rows no basic egg holds (the pine) and sea 1's start marks found from the start (the shipyard's engine of sea 7 is in the basic egg's pool and counted by eggs); no pity. 200 runs a sea: eggs, median (p10 .. p90), and the same in hours of the sea's reference income (eggs x the basic egg's price / the income a minute / 60).",
		"",
		thresholdHeader(),
		"| --- | --- | --- | --- | --- | --- |",
	}
	-- The table's rows; with `forge` the forge's kind change (commit 5.5).
	local function measureRows(forge: boolean)
		for seaId = 1, config.launchLastSea do
			local measured = got(`catalog:{seaId}:{tostring(forge)}`)
			local cells = {}
			local perHour = Economy.eggPrice(seaId, "basic", config) / Economy.incomePerMinute(seaId, config) / 60
			local function hours(eggCount: number): string
				local value = eggCount * perHour
				return if value < 10 then string.format("%.1f", value) else string.format("%.0f", value)
			end
			for _, threshold in CatalogEggs.thresholds(config) do
				local list = measured.eggs[threshold]
				if #list > 0 then
					local spread = ReferenceModel.spreadOf(list)
					table.insert(
						cells,
						string.format(
							"%.0f (%.0f .. %.0f) eggs; %s h (%s .. %s)",
							spread.median,
							spread.p10,
							spread.p90,
							hours(spread.median),
							hours(spread.p10),
							hours(spread.p90)
						)
					)
				else
					table.insert(cells, "--")
				end
				if measured.capped[threshold] > 0 then
					cells[#cells] ..= string.format(", %d past the cap", measured.capped[threshold])
				end
			end
			table.insert(
				lines,
				string.format(
					"| %d | %d | %s | %s | %s | %s |",
					seaId,
					measured.total,
					cells[1],
					cells[2],
					cells[3],
					cells[4]
				)
			)
		end
	end
	measureRows(false)
	table.insert(lines, "")
	for _, line in
		{
			"(a') The same with the forge's kind change (commit 5.5), free and lazy (commit I, reading 8): normal copies aren't merged, a row's mark stays when its copy is spent, so a rarity's copies of its non-captain items reach min(N, d + max(0, floor((m - 1) / 2))) rows (three copies make one new row, the result the next change's spare), and a threshold counts once that many rows are reachable. Captains come by drops only.",
			"",
			thresholdHeader(),
			"| --- | --- | --- | --- | --- | --- |",
		}
	do
		table.insert(lines, line)
	end
	measureRows(true)
	table.insert(lines, "")
	-- Commit H: the section rewards' coins in the income of the sea they
	-- arrive in, as the bosses'.
	table.insert(
		lines,
		"The book's rewards (commit H) in the income of the sea they arrive in: the trajectories with one, and the share, median (p10 .. p90) over those."
	)
	table.insert(lines, "")
	table.insert(lines, "| Sea | With a reward | Share of the sea's income, median (p10 .. p90) |")
	table.insert(lines, "| --- | --- | --- |")
	-- Every sea the trajectories play, the update seas too (a section's
	-- reward can come after its sea's gate).
	for seaIndex = 1, #config.seas do
		local shares, counted = {}, 0
		for _, trajectory in reference.trajectories do
			local income = trajectory.income and trajectory.income[seaIndex] or 0
			if income > 0 then
				counted += 1
				local value = trajectory.catalogValue and trajectory.catalogValue[seaIndex] or 0
				if value > 0 then
					table.insert(shares, value / income * 100)
				end
			end
		end
		if counted > 0 then
			local spread = if #shares > 0 then ReferenceModel.spreadOf(shares) else nil
			table.insert(
				lines,
				string.format(
					"| %d | %d of %d | %s |",
					seaIndex,
					#shares,
					counted,
					if spread
						then string.format("%.1f%% (%.1f .. %.1f)", spread.median, spread.p10, spread.p90)
						else "--"
				)
			)
		end
	end
	table.insert(lines, "")
	table.insert(
		lines,
		"(b) At the reference: the trajectories that reach each threshold, those that reach it in its own sea (before the gate into sea n + 1), the minute and the eggs of that sea opened by then."
	)
	for _, line in
		{
			"",
			"| Section | Threshold | Reached | In its own sea | Minute of play, median (p10 .. p90) | Eggs of the sea opened by then, median (p10 .. p90) |",
			"| --- | --- | --- | --- | --- | --- |",
		}
	do
		table.insert(lines, line)
	end
	for seaId = 1, config.launchLastSea do
		for _, threshold in ReferenceModel.catalogThresholds(config) do
			local minutes, eggsOpened, counted, ownSea = {}, {}, 0, 0
			for _, trajectory in reference.trajectories do
				local marks = trajectory.catalogThresholds and trajectory.catalogThresholds[seaId]
				if marks ~= nil then
					counted += 1
					local mark = marks[threshold]
					if mark ~= nil then
						table.insert(minutes, mark.minute)
						table.insert(eggsOpened, mark.eggs)
						-- The gate into sea n + 1: the minutes of seas 1 .. n.
						local gate = 0
						for seaIndex = 1, seaId do
							gate += trajectory.seaMinutes[seaIndex] or math.huge
						end
						if mark.minute <= gate then
							ownSea += 1
						end
					end
				end
			end
			if counted > 0 then
				local m = if #minutes > 0 then ReferenceModel.spreadOf(minutes) else nil
				local e = if #eggsOpened > 0 then ReferenceModel.spreadOf(eggsOpened) else nil
				table.insert(
					lines,
					string.format(
						"| %d | %d%% | %d of %d | %d | %s | %s |",
						seaId,
						math.floor(threshold * 100 + 0.5),
						#minutes,
						counted,
						ownSea,
						if m then string.format("%.1f (%.1f .. %.1f)", m.median, m.p10, m.p90) else "--",
						if e then string.format("%.0f (%.0f .. %.0f)", e.median, e.p10, e.p90) else "--"
					)
				)
			end
		end
	end
	table.insert(lines, "")
	return lines
end

-- Commit 5.6b: the shipyard's engine of sea 7, one a ship's engine slot --
-- when the fleet has two engines worn (from the shipyard or eggs), minutes
-- after gate 7, and how many the reference bought there.
local function engineLines(reference): { string }
	local minutes, never, bought = {}, 0, {}
	for _, trajectory in reference.trajectories do
		if trajectory.seaMinutes[7] ~= nil then
			if trajectory.twoEnginesMinute ~= nil then
				table.insert(minutes, trajectory.twoEnginesMinute)
			else
				never += 1
			end
			table.insert(bought, trajectory.enginesBoughtAtShipyard or 0)
		end
	end
	if #minutes == 0 and never == 0 then
		return {}
	end
	local spread = if #minutes > 0 then ReferenceModel.spreadOf(minutes) else nil
	local boughtSpread = ReferenceModel.spreadOf(bought)
	return {
		"### The shipyard's engine (stage 3 commit 5.6b)",
		"",
		string.format(
			"Two engines worn on the fleet, minutes after gate 7: median %s (p10 .. p90 %s); never: %d of %d trajectories in sea 7. Engines bought at the shipyard: median %.0f (p10 .. p90 %.0f .. %.0f) (info).",
			if spread then string.format("%.1f", spread.median) else "--",
			if spread then string.format("%.1f .. %.1f", spread.p10, spread.p90) else "--",
			never,
			#minutes + never,
			boughtSpread.median,
			boughtSpread.p10,
			boughtSpread.p90
		),
		"",
	}
end

-- The first rainbow merge (stage 3 part 5, reading 2): GAME_DESIGN §6
-- names rainbow merging sea 6's mechanic while §5 opens it from sea 1; the
-- reading holds if the reference's median sea of its first gold -> rainbow
-- merge is 5 or later (a trajectory without one by sea launchLastSea
-- counts as never, past sea launchLastSea, as SPEC_SYSTEMS §11 sim 8). A
-- check of the reading, not of the balance: not in the report's overall
-- verdict.
local function rainbowLines(reference): { string }
	local seas, minutes = {}, {}
	local byLaunch, earliest = 0, math.huge
	for _, trajectory in reference.trajectories do
		local sea = trajectory.firstRainbowSea
		local counted = sea ~= nil and sea <= config.launchLastSea
		table.insert(seas, if counted then sea else math.huge)
		if counted then
			table.insert(minutes, trajectory.firstRainbowMinute)
			byLaunch += 1
			earliest = math.min(earliest, sea)
		end
	end
	local function seaText(value: number): string
		return if value == math.huge then "never" else tostring(value)
	end
	local seaSpread = ReferenceModel.spreadOf(seas)
	local median = seaSpread.median
	local minuteText = if #minutes > 0
		then (function()
			local spread = ReferenceModel.spreadOf(minutes)
			return string.format("%.0f (%.0f .. %.0f)", spread.median, spread.p10, spread.p90)
		end)()
		else "--"
	return {
		"### The first rainbow merge (stage 3 part 5, reading 2)",
		"",
		string.format(
			"The furthest open sea at the reference's first gold -> rainbow merge: median %s (p10 .. p90 %s .. %s, earliest %s); minute of play, of those with one: %s; with one by sea %d: %d of %d. Reading 2 (rainbow merging stays open from sea 1: the median sea is 5 or later): %s -- a check of the reading, not in the overall verdict.",
			seaText(median),
			seaText(seaSpread.p10),
			seaText(seaSpread.p90),
			seaText(earliest),
			minuteText,
			config.launchLastSea,
			byLaunch,
			#seas,
			if median >= 5 then "PASS" else "FAIL"
		),
		"",
	}
end

-- The warehouse (owner's answer 8; commit F): each trajectory's largest
-- fleet return of one resource in each sea against the capacity of that
-- sea -- one «Продать всё» a fleet return is enough when the largest fits
-- (checked); and the config holds the table re-derived on seeds 444
-- (tools/sim/WarehouseCapacity.luau, checked, as Ftue checks its tuned numbers).
local function warehouseLines(reference): ({ string }, boolean)
	local derived = WarehouseCapacity.tableOf(got("warehouse"), config)
	local held = config.warehouse.capacityBySea
	local tableOk = #derived == #held
	for seaIndex, capacity in derived do
		tableOk = tableOk and held[seaIndex] == capacity
	end
	local lines = {
		"### The warehouse by the furthest sea (commit F, checked)",
		"",
		"A fleet return: the cargo of every ship sailing for one resource, one voyage each, at each departure; a trajectory's largest over the sea. One «Продать всё» a return is enough when it fits the capacity (the owner's check, on every trajectory). The table, over 200 trajectories on seeds 444 (tools/sim/WarehouseCapacity.luau; the owner's rule of 2026-11-20, stage 4 plan M2b): the larger of two of the second largest and the largest -- the largest of 200 is a tail value, the luckiest finds, and one trajectory alone must not set the capacity; the largest still fits once. On these seeds a sea can hold fewer than two of its largest.",
		"",
		"In a storm (owner, 2026-11-19; stage 4 plan, W1), for information: the same largest return over the departures in a storm only, and how many trajectories that met a storm in the sea fit it into the capacity. A storm multiplies the chances of the voyage events, not the units: a chest brings coins, an egg, an item or a boost, a mutation turns the same units golden or rainbow. The departures in a storm are a part of all departures, so the storm's largest is never above the largest, and the table -- never under the largest -- holds one of the storm's too (a table of the storm's alone would be lower in sea 2, which few trajectories reach after 10:00: the owner's storm rule comes on top of the rule for returns of any kind, stage 4 plan, W1); the PASS stays the column «One fits».",
		"",
		"| Sea | Largest return: p10 .. p90 (median) | p99 | Max | In a storm: median, p99, max (trajectories) | Capacity | Max returns it holds | One fits | One fits in a storm | Two fit | Two fit in a storm | OK |",
		"| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |",
	}
	local passed = tableOk
	local underTwo = {}
	for seaIndex = 1, LAST_SEA_TO_SIMULATE do
		local values = WarehouseCapacity.largest(reference, seaIndex)
		local most = values[#values] or 0
		local storm = WarehouseCapacity.largest(reference, seaIndex, "stormFleetReturn")
		local capacity = Ships.capacity(seaIndex, config)
		local one, two, oneStorm, twoStorm = 0, 0, 0, 0
		for _, value in values do
			one += if value <= capacity then 1 else 0
			two += if 2 * value <= capacity then 1 else 0
		end
		for _, value in storm do
			oneStorm += if value <= capacity then 1 else 0
			twoStorm += if 2 * value <= capacity then 1 else 0
		end
		local ok = one == #values
		passed = passed and ok
		if two < #values then
			table.insert(underTwo, string.format("sea %d (%d of %d)", seaIndex, #values - two, #values))
		end
		table.insert(
			lines,
			string.format(
				"| %d | %d .. %d (%d) | %d | %d | %s | %d | %.2f | %d of %d | %s | %d of %d | %s | %s |",
				seaIndex,
				WarehouseCapacity.percentile(values, 0.1),
				WarehouseCapacity.percentile(values, 0.9),
				WarehouseCapacity.percentile(values, 0.5),
				WarehouseCapacity.percentile(values, 0.99),
				most,
				if #storm == 0
					then "-"
					else string.format(
						"%d, %d, %d (%d)",
						WarehouseCapacity.percentile(storm, 0.5),
						WarehouseCapacity.percentile(storm, 0.99),
						storm[#storm],
						#storm
					),
				capacity,
				if most > 0 then capacity / most else 0,
				one,
				#values,
				if #storm == 0 then "-" else string.format("%d of %d", oneStorm, #storm),
				two,
				#values,
				if #storm == 0 then "-" else string.format("%d of %d", twoStorm, #storm),
				if ok then "PASS" else "FAIL"
			)
		)
	end
	table.insert(lines, "")
	table.insert(
		lines,
		if #underTwo == 0
			then "Two of the largest fit in every sea on these seeds."
			else `Fewer than two of a trajectory's largest fit: {table.concat(underTwo, ", ")} -- one always fits.`
	)
	local derivedText = {}
	for _, capacity in derived do
		table.insert(derivedText, tostring(capacity))
	end
	table.insert(
		lines,
		string.format(
			"The config holds the table re-derived on seeds 444 (%s): %s.",
			table.concat(derivedText, " / "),
			if tableOk then "PASS" else "FAIL"
		)
	)
	table.insert(lines, "")
	return lines, passed
end

local function sim7Lines(reference, noEvents): { string }
	local LAST = 7
	local gifts = got("gifts")
	local fromQuiet = got("giftsFromQuiet")
	local giftsNoEvents = got("giftsNoEvents")

	-- Minutes of seas 2-6 (gate 2 to gate 7) of one trajectory, or nil.
	local function seas2to6(trajectory): number?
		local total = 0
		for seaIndex = 2, 6 do
			local minutes = trajectory.seaMinutes[seaIndex]
			if minutes == nil then
				return nil
			end
			total += minutes
		end
		return total
	end
	-- The per-trajectory gain of `with` over `without` on seas 2-6.
	local function gain(with, without): string
		local diffs = {}
		for index, trajectory in with.trajectories do
			local a, b = seas2to6(without.trajectories[index]), seas2to6(trajectory)
			if a ~= nil and b ~= nil then
				table.insert(diffs, a - b)
			end
		end
		local spread = ReferenceModel.spreadOf(diffs)
		return string.format(
			"%.1f min faster (p10 .. p90 %.1f .. %.1f), %d pairs",
			spread.median,
			spread.p10,
			spread.p90,
			#diffs
		)
	end
	local function seaLine(run, seaIndex: number): string
		local row = rowOf(run, seaIndex)
		return string.format("%.1f (%.1f .. %.1f)", row.medianMinutes, row.p10Minutes, row.p90Minutes)
	end
	-- Gifts' share of a sea's income, over the trajectories where it got one.
	local shareParts = {}
	for seaIndex = 1, LAST do
		local shares = {}
		for _, trajectory in gifts.trajectories do
			local value = trajectory.giftValue[seaIndex]
			local income = trajectory.income[seaIndex]
			if value ~= nil and income ~= nil and income > 0 then
				table.insert(shares, value / income * 100)
			end
		end
		if #shares > 0 then
			table.insert(
				shareParts,
				string.format("%d: %.1f%% (%d trajectories)", seaIndex, ReferenceModel.spreadOf(shares).median, #shares)
			)
		end
	end
	-- The gift-12 chest (its coins boost's extra coins included): in minutes
	-- of income M of the sea it came in, and as a share of G(7) for those
	-- that came in sea 6.
	local chestInM, chestOfGate7, chestOfAll, chestSeas = {}, {}, {}, {}
	local gate7 = Voyage.gateCost(7, config)
	for _, trajectory in gifts.trajectories do
		local sea = trajectory.giftChestSea
		if sea ~= nil then
			chestSeas[sea] = (chestSeas[sea] or 0) + 1
			table.insert(chestInM, trajectory.giftChestValue / Economy.incomePerMinute(sea, config))
			if sea == 6 then
				table.insert(chestOfGate7, trajectory.giftChestValue / gate7 * 100)
			end
		end
		-- By sea in order: a dictionary's order differs after the pool.
		local total, seas = 0, {}
		for seaIndex in trajectory.giftValue do
			table.insert(seas, seaIndex)
		end
		table.sort(seas)
		for _, seaIndex in seas do
			total += trajectory.giftValue[seaIndex]
		end
		if total > 0 then
			table.insert(chestOfAll, trajectory.giftChestValue / total * 100)
		end
	end
	local chestM = ReferenceModel.spreadOf(chestInM)
	local chest6 = ReferenceModel.spreadOf(chestOfGate7)
	local seaCounts = {}
	for sea, count in chestSeas do
		table.insert(seaCounts, `sea {sea}: {count}`)
	end
	table.sort(seaCounts)

	local lines = {
		"### §11 sim 7: the reference with gifts for play time (info)",
		"",
		"SPEC_ENGAGEMENT §3.1, one day: 12 gifts in the first 120 minutes of play, each at its minute; M of the furthest sea at the moment; eggs open and their finds are worn (commit D), luck x2 acts on the rolls, the gold chest rolls with V = 10 M on its own generator. A player who crosses 00:00 UTC without a break gets a second set within the first 240 minutes: not modelled, so the gain is understated for them. Gifts stop at minute 120; later seas only carry the shift.",
		"",
		"| Sea -> gate | Median without gifts (p10 .. p90), min | With gifts | Gifts from 10:00 |",
		"| --- | --- | --- | --- |",
	}
	for seaIndex = 1, LAST - 1 do
		table.insert(
			lines,
			string.format(
				"| %d -> %d%s | %s | %s | %s |",
				seaIndex,
				seaIndex + 1,
				if seaIndex == 1 then " (info)" else "",
				seaLine(reference, seaIndex),
				seaLine(gifts, seaIndex),
				seaLine(fromQuiet, seaIndex)
			)
		)
	end
	table.insert(lines, "")
	table.insert(
		lines,
		`Seas 2-6 (gate 2 to gate 7), paired on seeds 222: with gifts {gain(gifts, reference)}; gifts from 10:00 {gain(
			fromQuiet,
			reference
		)}. Sea 1 is info: the reference lasts {string.format("%.1f", rowOf(reference, 1).medianMinutes)} min there without ftueBoost against the scenario's 3:01, and gift 1 (3 M(1) = 999.9) almost pays gate 2.`
	)
	table.insert(
		lines,
		string.format(
			"Time to sea 7 (info): %.1f min without gifts, %.1f with them, %.1f with gifts from 10:00 (medians).",
			if reference.cumulativeSpread then reference.cumulativeSpread.median else 0,
			if gifts.cumulativeSpread then gifts.cumulativeSpread.median else 0,
			if fromQuiet.cumulativeSpread then fromQuiet.cumulativeSpread.median else 0
		)
	)
	table.insert(
		lines,
		`Gifts' coins as a share of a sea's income, median (their eggs, items and luck bring no coins: their finds are worn): {table.concat(
			shareParts,
			"; "
		)}.`
	)
	table.insert(
		lines,
		string.format(
			"The gold chest of gift 12 (its coins x2 boost counted as the sales' extra coins; came in %s): median %.1f M of its sea (p10 .. p90 %.1f .. %.1f M); in sea 6, median %.0f%% of G(7) (p10 .. p90 %.0f .. %.0f%%; a boost's coins after gate 7 included); %.0f%% of all gifts' coins (median of trajectories).",
			table.concat(seaCounts, ", "),
			chestM.median,
			chestM.p10,
			chestM.p90,
			chest6.median,
			chest6.p10,
			chest6.p90,
			ReferenceModel.spreadOf(chestOfAll).median
		)
	)
	table.insert(
		lines,
		`The paired difference also carries voyage-event noise (gifts change the timing, so the draws diverge); the gifts' own spread, without voyage events (against run (d)): {gain(
			giftsNoEvents,
			noEvents
		)}.`
	)
	table.insert(lines, "")
	return lines
end

-- The reference runs' options: run (b)'s, changed by `extra`.
local function options(extra: { [string]: any })
	local opts = {
		costFn = gameCost(config),
		resetLevelsPerSea = true,
		canPurchase = true,
		seedBase = REFERENCE_SEED,
		trials = TRIALS,
		lastSea = LAST_SEA_TO_SIMULATE,
		cfg = config,
	}
	for key, value in extra do
		opts[key] = value
	end
	return opts
end

-- The jobs, with their cost here in seconds (the pool starts the dearest
-- first). Run (b), the comparison runs, §11 sims 7 and 8, the item book's
-- measures and the warehouse table.
local COSTS: { [string]: number } = {}
local ORDER: { string } = {}
local function job(key: string, cost: number, build: () -> any)
	JOBS[key] = build
	COSTS[key] = cost
	table.insert(ORDER, key)
end
job("reference", 80, function()
	return timedRun(options({}))
end)
job("noLevels", 17, function()
	return timedRun(options({ canPurchase = false, seedBase = 111 }))
end)
job("flatPersistent", 28, function()
	local flat = config.disprovenFlatCost
	return timedRun(options({
		costFn = function(level, _seaIndex)
			return math.ceil(CostCurve.cost(level, flat.baseCost, flat.growth))
		end,
		resetLevelsPerSea = false,
		seedBase = 333,
	}))
end)
-- Without voyage events, and so without the storms that multiply them
-- (and their goal's eggs).
job("noEvents", 100, function()
	return timedRun(options({ events = false, server = { storms = false, marketEvent = false } }))
end)
job("closestFit", 77, function()
	local closestCfg = table.clone(config)
	closestCfg.economy = table.clone(config.economy)
	closestCfg.economy.shipUnitsPerMinute = CLOSEST_FIT_R
	return timedRun(options({ cfg = closestCfg, costFn = gameCost(closestCfg) }))
end)
-- The seas' first-entry events (stage 3 plan, part 3, decision 2), for
-- information: run (b) without them at the same k (to sea 7).
job("noSeaEvents", 47, function()
	return timedRun(options({ seaEvents = false, lastSea = 7 }))
end)
-- The bosses opening at T(n)/2 (owner question 12), at the same k.
job("bossesAtHalf", 52, function()
	local halfCfg = table.clone(config)
	halfCfg.bossRules = table.clone(config.bossRules)
	halfCfg.bossRules.openAfterSeaTimes = 0.5
	return timedRun(options({ cfg = halfCfg, costFn = gameCost(halfCfg), lastSea = config.launchLastSea }))
end)
-- Without the boarders' boss damage in the check (commit 5.2), on the
-- same seeds and as far: a shorter run would leave the bosses opening
-- after its last gate unbeaten.
job("bareBosses", 79, function()
	return timedRun(options({ bossDamage = false }))
end)
-- §11 sim 8: never rebuilds, to sea 9 with a cap on play -- the smoke
-- version (RunSlow runs it in full).
job("never", 18, function()
	return timedRun(options({ rebuild = "never", maxMinutes = NEVER_SMOKE_CAP_MINUTES, trials = NEVER_SMOKE_TRIALS }))
end)
local SKIP_COST = { [3] = 3, [4] = 6, [5] = 10, [6] = 24, [7] = 43, [8] = 61, [9] = 93 }
for seaIndex = 3, LAST_SEA_TO_SIMULATE do
	job(`skip:{seaIndex}`, SKIP_COST[seaIndex] or 60, function()
		return timedRun(options({ skipClassSea = seaIndex, lastSea = seaIndex }))
	end)
end
-- §11 sim 7: the gifts for play time, to sea 7.
-- (sim7Lines reads them to its LAST, 7.)
job("gifts", 32, function()
	return timedRun(options({ timeGifts = true, lastSea = 7 }))
end)
job("giftsFromQuiet", 29, function()
	return timedRun(options({
		timeGifts = true,
		giftClock = "fromQuiet",
		scenarioGate2Seconds = SCENARIO_SEA1_MINUTES * 60,
		lastSea = 7,
	}))
end)
job("giftsNoEvents", 38, function()
	return timedRun(
		options({ timeGifts = true, events = false, server = { storms = false, marketEvent = false }, lastSea = 7 })
	)
end)
-- The item book's measure (a), and (a') with the forge (commit 5.5).
for _, forge in { false, true } do
	for seaId = 1, config.launchLastSea do
		job(`catalog:{seaId}:{tostring(forge)}`, 5 + 2 * seaId, function()
			return timed(`catalog measure sea {seaId} forge={tostring(forge)}`, function()
				return CatalogEggs.run(seaId, 200, 7000 + seaId, 5_000_000, config, itemDefs, eggDefs, forge)
			end)
		end)
	end
end
job("warehouse", 61, function()
	return timed("warehouse table (seeds 444)", function()
		return WarehouseCapacity.run(config)
	end)
end)

function ReferencePlayer.jobs(): { { module: string, key: string, cost: number } }
	local list = {}
	for _, key in ORDER do
		table.insert(list, { module = "ReferencePlayer", key = key, cost = COSTS[key] })
	end
	return list
end

-- A piece of RunSlow's "never rebuilds": trajectories from..to of the
-- full run, on their own seeds (seed REFERENCE_SEED + i for trajectory i),
-- `minutes` of play each; only their minutes by sea come back.
function ReferencePlayer.neverPiece(from: number, to: number, minutes: number?): { trajectories: { any } }
	local run = timedRun(options({
		rebuild = "never",
		maxMinutes = minutes or NEVER_FULL_CAP_MINUTES,
		seedBase = REFERENCE_SEED + from - 1,
		trials = to - from + 1,
	}))
	local trajectories = {}
	for _, trajectory in run.trajectories do
		table.insert(trajectories, { seaMinutes = trajectory.seaMinutes })
	end
	return { trajectories = trajectories }
end

function ReferencePlayer.job(key: string): any
	local from, to = key:match("^never:(%d+)%-(%d+)$")
	if from ~= nil then
		return ReferencePlayer.neverPiece(tonumber(from) :: number, tonumber(to) :: number)
	end
	local build = JOBS[key]
	assert(build ~= nil, `ReferencePlayer: no job {key}`)
	return build()
end

-- RunSlow's jobs: run (b) for its medians and the full "never rebuilds"
-- in pieces (each piece's cost: two of a boat's trajectories).
function ReferencePlayer.slowJobs(): { { module: string, key: string, cost: number } }
	local list = { { module = "ReferencePlayer", key = "reference", cost = COSTS.reference } }
	for from = 1, NEVER_FULL_TRIALS, NEVER_PIECE do
		local to = math.min(from + NEVER_PIECE - 1, NEVER_FULL_TRIALS)
		table.insert(list, { module = "ReferencePlayer", key = `never:{from}-{to}`, cost = 30 * (to - from + 1) })
	end
	return list
end

-- What the full check stands on among config's numbers: each class's k,
-- price and slots, and the cargo of a class sent past its own sea --
-- reports/slow.md carries it, and RunAll's report compares it with the
-- config (owner, 2026-11-19: RunSlow when k or the rebuild rules change;
-- the rules in code -- ReferenceModel's, Shipyard -- it cannot see).
function ReferencePlayer.rebuildFingerprint(cfg): string
	local classes = {}
	for classId, class in cfg.shipClasses do
		table.insert(classes, { id = classId, class = class })
	end
	table.sort(classes, function(a, b)
		if a.class.seaId ~= b.class.seaId then
			return a.class.seaId < b.class.seaId
		end
		return a.id < b.id
	end)
	local parts = {}
	for _, entry in classes do
		local slots = {}
		for slot, count in entry.class.slots do
			table.insert(slots, `{slot}{count}`)
		end
		table.sort(slots)
		table.insert(
			parts,
			-- tostring: Luau's shortest text that reads back to the same
			-- double, so no change hides in rounding (a 2e10 price + 1).
			string.format(
				"%s@%d k=%s price=%s slots=%s",
				entry.id,
				entry.class.seaId,
				tostring(entry.class.cargoFactor),
				tostring(entry.class.price or 0),
				table.concat(slots, ",")
			)
		)
	end
	table.insert(parts, `olderClassFactor={tostring(cfg.economy.olderClassFactor)}`)
	return table.concat(parts, "; ")
end

-- reports/slow.md's fingerprint and verdict (nil when a line is missing).
function ReferencePlayer.readSlowReport(text: string): (string?, boolean?)
	local fingerprint = text:match("\nFingerprint: `([^`]*)`")
	local verdict = text:match("\nOverall: %*%*(%u+)%*%*")
	return fingerprint, if verdict == nil then nil else verdict == "PASS"
end

-- Whether RunSlow's report is fresh for `cfg`: made with its classes and
-- passed; the detail says what to do when not.
function ReferencePlayer.slowFresh(text: string?, cfg): (boolean, string)
	if text == nil then
		return false, `no {SLOW_REPORT} -- run \`lune run tools/sim/RunSlow.luau\``
	end
	local fingerprint, passed = ReferencePlayer.readSlowReport(text)
	if fingerprint == nil or passed == nil then
		return false, `{SLOW_REPORT} has no fingerprint or verdict -- run \`lune run tools/sim/RunSlow.luau\``
	end
	if fingerprint ~= ReferencePlayer.rebuildFingerprint(cfg) then
		return false, "k or the rebuild rules changed since RunSlow -- run `lune run tools/sim/RunSlow.luau`"
	end
	if not passed then
		return false, `{SLOW_REPORT}: FAIL`
	end
	return true, `{SLOW_REPORT}: PASS with this config's classes`
end

-- RunSlow's report: the full "never rebuilds" against run (b), seas 3-9.
function ReferencePlayer.slowReport(results: { [string]: any }): { markdown: string, passed: boolean }
	local reference = results.reference
	local trajectories = {}
	for from = 1, NEVER_FULL_TRIALS, NEVER_PIECE do
		local to = math.min(from + NEVER_PIECE - 1, NEVER_FULL_TRIALS)
		local piece = results[`never:{from}-{to}`]
		assert(piece ~= nil, `RunSlow: no piece {from}-{to}`)
		for _, trajectory in piece.trajectories do
			table.insert(trajectories, trajectory)
		end
	end
	assert(#trajectories == NEVER_FULL_TRIALS, "RunSlow: the pieces don't add up to the run")
	local lines = {
		"# Slow check: never rebuilds (SPEC_SYSTEMS §11 sim 8)",
		"",
		`Generated {os.date("%Y-%m-%d %H:%M:%S")} by \`lune run tools/sim/RunSlow.luau\`.`,
		"",
		string.format(
			'A player who never rebuilds (the boats of sea 2 only, levels and eggs as the reference) against run (b), seas 3-9: %d trajectories on the report\'s seeds (%d + i), each stopped at %d minutes of play; one that did not open a gate by then counts as "never" there (the padded median). Run when k or the rebuild rules change (owner, 2026-11-19); RunAll checks the fingerprint below against the config and runs a smoke version.',
			NEVER_FULL_TRIALS,
			REFERENCE_SEED,
			NEVER_FULL_CAP_MINUTES
		),
		"",
		"| Sea | Median, min (never rebuilds) | Reached | Median, min (reference) | Not faster | OK |",
		"| --- | --- | --- | --- | --- | --- |",
	}
	local passed = true
	for seaIndex = 3, LAST_SEA_TO_SIMULATE do
		local median = ReferenceModel.paddedMedian(trajectories, seaIndex, NEVER_FULL_TRIALS)
		local reached = 0
		for _, trajectory in trajectories do
			reached += if trajectory.seaMinutes[seaIndex] ~= nil then 1 else 0
		end
		local base = rowOf(reference, seaIndex).medianMinutes
		local ok = median >= base
		passed = passed and ok
		table.insert(
			lines,
			string.format(
				"| %d | %s | %d of %d | %.1f | %s | %s |",
				seaIndex,
				if median == math.huge then "never" else string.format("%.1f", median),
				reached,
				NEVER_FULL_TRIALS,
				base,
				if ok then "yes" else "no",
				if ok then "PASS" else "FAIL"
			)
		)
	end
	table.insert(lines, "")
	table.insert(lines, `Fingerprint: \`{ReferencePlayer.rebuildFingerprint(config)}\``)
	table.insert(lines, "")
	table.insert(lines, `Overall: **{if passed then "PASS" else "FAIL"}**`)
	table.insert(lines, "")
	return { markdown = table.concat(lines, "\n"), passed = passed }
end

-- The section; `results` (by job key) from Parallel.run, the rest built
-- here.
function ReferencePlayer.run(results: { [string]: any }?)
	RESULTS = if results ~= nil then table.clone(results) else {}
	local reference = got("reference")
	local noLevels = got("noLevels")
	local flatPersistent = got("flatPersistent")
	local noEvents = got("noEvents")
	local closestFit = got("closestFit")
	local noSeaEvents = got("noSeaEvents")
	local bossesAtHalf = got("bossesAtHalf")
	local bareBosses = got("bareBosses")

	-- §11 sim 8: no variant is faster than the reference by the median.
	local sim8Lines = {
		"### §11 sim 8: the class of every sea is needed",
		"",
		"| Variant | Sea | Median, min (variant) | Median, min (reference) | Not faster | OK |",
		"| --- | --- | --- | --- | --- | --- |",
	}
	local sim8Passed = true
	-- Never rebuilds, the smoke version: to sea 9 with a cap on play; a
	-- trajectory that did not open a gate in time counts as never there (the
	-- padded median). It and the next row -- reports/slow.md fresh and
	-- passed -- both hold sim 8 here; the full verdict on seas 3-9 is
	-- RunSlow's, and its PASS doesn't excuse a smoke FAIL (the rules in code
	-- are seen only here).
	local never = got("never")
	local neverParts, neverOk = {}, true
	for seaIndex = 3, LAST_SEA_TO_SIMULATE do
		local variant, base = rowOf(never, seaIndex), rowOf(reference, seaIndex)
		neverOk = neverOk and variant.paddedMedianMinutes >= base.medianMinutes
		table.insert(
			neverParts,
			string.format(
				"%d: %s vs %.1f",
				seaIndex,
				if variant.paddedMedianMinutes == math.huge
					then "never"
					else string.format("%.1f", variant.paddedMedianMinutes),
				base.medianMinutes
			)
		)
	end
	sim8Passed = sim8Passed and neverOk
	table.insert(
		sim8Lines,
		string.format(
			'| never rebuilds, smoke (%d trajectories, stopped at %d min of play; "never": most did not get there; in full -- %d and %d -- reports/slow.md) | 3-9 | %s | (after "vs") | %s | %s |',
			NEVER_SMOKE_TRIALS,
			NEVER_SMOKE_CAP_MINUTES,
			NEVER_FULL_TRIALS,
			NEVER_FULL_CAP_MINUTES,
			table.concat(neverParts, "; "),
			if neverOk then "yes" else "no",
			if neverOk then "PASS" else "FAIL"
		)
	)
	local slowText = if fs.isFile(SLOW_REPORT) then fs.readFile(SLOW_REPORT) else nil
	local slowOk, slowDetail = ReferencePlayer.slowFresh(slowText, config)
	sim8Passed = sim8Passed and slowOk
	table.insert(
		sim8Lines,
		string.format(
			"| never rebuilds in full (RunSlow, made with this config's k and classes) | 3-9 | %s | | %s | %s |",
			slowDetail,
			if slowOk then "yes" else "no",
			if slowOk then "PASS" else "FAIL"
		)
	)
	for seaIndex = 3, LAST_SEA_TO_SIMULATE do
		local skipped = got(`skip:{seaIndex}`)
		local variant, base = rowOf(skipped, seaIndex), rowOf(reference, seaIndex)
		local ok = variant.reached == TRIALS and variant.medianMinutes >= base.medianMinutes
		sim8Passed = sim8Passed and ok
		table.insert(
			sim8Lines,
			string.format(
				"| skips the %s (sea %d) | %d | %.1f | %.1f | %s | %s |",
				Ships.classForSea(seaIndex, config),
				seaIndex,
				seaIndex,
				variant.medianMinutes,
				base.medianMinutes,
				if ok then "yes" else "no",
				if ok then "PASS" else "FAIL"
			)
		)
	end
	table.insert(sim8Lines, "")

	-- k of each class.
	local kLine = {}
	for seaIndex = 2, #config.seas do
		local classId = Ships.classForSea(seaIndex, config)
		if seaIndex == config.shipClasses[classId].seaId then
			table.insert(kLine, string.format("%s %.2f", classId, config.shipClasses[classId].cargoFactor))
		end
	end

	-- p10 .. p90 widths against stage 1.
	local widthRow, wider = {}, {}
	for seaIndex = 2, LAST_SEA_TO_SIMULATE do
		local row = rowOf(reference, seaIndex)
		local width = (row.p90Minutes - row.p10Minutes) / row.targetMinutes * 100
		table.insert(widthRow, string.format("%d: %.1f (stage 1 %.1f)", seaIndex, width, STAGE1_WIDTH[seaIndex]))
		if width > STAGE1_WIDTH[seaIndex] then
			table.insert(wider, tostring(seaIndex))
		end
	end

	local incomeOk = reference.minIncomeRatio >= 1 - 1e-9
	-- The storms' share of income (owner's answer 24; stage 4 plan, reading
	-- 16): the mean over seas 3-9 of each sea's share within 10-15%, as the
	-- chests'; the spread over trajectories (each one's share of a sea, and
	-- its mean over seas 3-9) for information.
	local stormCells, stormSum, stormSeas = {}, 0, 0
	local perTrajectory = {}
	for seaIndex = STORM_FIRST_SEA, LAST_SEA_TO_SIMULATE do
		local share = rowOf(reference, seaIndex).stormShare
		stormSum += share
		stormSeas += 1
		local shares = {}
		for index, trajectory in reference.trajectories do
			local income = trajectory.income[seaIndex] or 0
			if trajectory.seaMinutes[seaIndex] ~= nil and income > 0 then
				local value = (trajectory.stormValue[seaIndex] or 0) / income
				table.insert(shares, value)
				local entry = perTrajectory[index] or { sum = 0, count = 0 }
				entry.sum += value
				entry.count += 1
				perTrajectory[index] = entry
			end
		end
		local spread = ReferenceModel.spreadOf(shares)
		table.insert(
			stormCells,
			string.format(
				"%d: %.1f%% (median %.1f, p10-p90 %.1f-%.1f)",
				seaIndex,
				share * 100,
				spread.median * 100,
				spread.p10 * 100,
				spread.p90 * 100
			)
		)
	end
	local stormMean = stormSum / stormSeas
	local stormOk = stormMean >= STORM_SHARE_LOW and stormMean <= STORM_SHARE_HIGH
	local trajectoryMeans = {}
	for _, entry in perTrajectory do
		table.insert(trajectoryMeans, entry.sum / entry.count)
	end
	local meanSpread = ReferenceModel.spreadOf(trajectoryMeans)
	-- A spread of per-trajectory values over a gate's price, in percent.
	local function shareOf(values: { number }, gateSea: number): string
		local shares = {}
		for _, value in values do
			table.insert(shares, value / Voyage.gateCost(gateSea, config) * 100)
		end
		local spread = ReferenceModel.spreadOf(shares)
		return string.format("%.1f%% (p10 .. p90 %.1f .. %.1f%%)", spread.median, spread.p10, spread.p90)
	end
	-- How often the aurora's departures bring a mutation (analytic, from the
	-- event table): at least one golden or rainbow batch among them.
	local auroraReward = config.seaEvents.northern_lights.reward
	local auroraDepartures = auroraReward.departures
	local function anyMutation(mult: number): number
		local chances = VoyageEvents.chances(config, mult)
		return 1 - (1 - chances.golden_mutation - chances.rainbow_mutation) ^ auroraDepartures
	end
	local auroraAny, plainAny = anyMutation(auroraReward.mult), anyMutation(1)
	-- Seas `from`..`to`'s medians, "a / b / c".
	local function medians(run, from: number, to: number): string
		local list = {}
		for seaIndex = from, to do
			table.insert(list, string.format("%.1f", rowOf(run, seaIndex).medianMinutes))
		end
		return table.concat(list, " / ")
	end
	local sea1 = rowOf(reference, 1).medianMinutes
	local savingsLow, savingsHigh = savingsRange(reference, noLevels)
	local function deltas(run, seaIndex: number): string
		local row = rowOf(run, seaIndex)
		return string.format("%+.1f%% mean / %+.1f%% median", row.delta * 100, row.medianDelta * 100)
	end

	local lines = {
		"## Reference player: time to each gate (SPEC_SYSTEMS §1)",
		"",
		`Each row is over {TRIALS} independent trajectories: the mean, the median and`,
		"p10 .. p90; the +/-20% check uses the median. Median and percentiles:",
		"the round(p * (n - 1)) + 1-th of the n sorted trajectories.",
		"",
		"Ship classes (stage 3 plan, part 1): ships are simulated one by one,",
		"each on its class's route (Ships.routeSea), cargo and voyage length by",
		"the game's Ships functions, levels per class from the next departure,",
		"the rebuild into the sea's class only at a ship's return (claim, sell,",
		"rebuild, send). One boat in sea 1, the second boat from sea 2 at once.",
		"Runs: (a) no level purchases (rebuilds still bought); (b) the game --",
		"the run SPEC_SYSTEMS §11's +/-20% criterion is checked against, seas",
		"2-9, sea 1 being the first-minutes scenario's (§11 sim 9); (c)",
		"comparison only -- the disproven flat cost (100 * 1.15^L) with one",
		"level table for every class; (d) run (b) without voyage events and the server's.",
		"Every run gets the seas' first-entry events (stage 3 plan, part 3,",
		"decision 2): the gate marks one, it waits until 10:00 of play and",
		"comes with a gate or a return, one per trigger (SeaEvents).",
		"Every run but (d) gets the server's storms (owner's answer 24, stage 4",
		"plan, S2b): config.storms' interval, length and multiplier, from 10:00",
		"of play on the scenario's clock (10:00 plus the sea-1 lag behind the",
		"scenario's gate 2), and a lone player's storm goal with its silver egg;",
		"and the market event (owner's answer 29, M2): config.market.event, once",
		"an hour x2 to the base of a shared resource of a sea open to it, from",
		"10:00 of play on the same clock.",
		"The storm share: of a departure in a storm with an event, the storm's",
		"(mult - 1) / mult of its chest's coins and of its mutation's extra",
		"revenue, over the sea's income (the chest share counts coins the same",
		"way, and holds the storm's chests too: their storm part is in both).",
		"",
		`r = {config.economy.shipUnitsPerMinute} units/min per ship at level 0, c0 = {config.costCurve.c0} (owner). k of each`,
		`class (seeds 444, tools/sim/CalibrateReference.luau): {table.concat(kLine, ", ")}; the`,
		"class of sea 10 takes sea 9's k. k is fitted without the bosses of seas 2-7: a sea's",
		"boss opens T(n) after its gate and pays 10 M(n), so a trajectory slower than T(n) gets",
		"it before its gate -- a cap near T(n) a bisection with the bosses would sink k under",
		"(commit E). The verdict is on seeds 222, with the bosses.",
		string.format(
			"Owner's invariant: income in coins a minute right after each gate over right before, least over every gate and trajectory: x%.2f (>= 1) -- %s. Counted without the first-entry events' boosts (the caravan would hide a broken route at gate 4); with them: x%.2f (info).",
			reference.minIncomeRatio,
			if incomeOk then "PASS" else "FAIL",
			reference.minIncomeRatioBoosted
		),
		string.format(
			"The storms' share of income (owner's answer 24: within %.0f-%.0f%%, as the chests'), mean over seas %d-%d: %.1f%% -- %s; a trajectory's mean over seas %d-%d (info): median %.1f%%, p10-p90 %.1f-%.1f%%; by sea, the mean (info; over trajectories): %s.",
			STORM_SHARE_LOW * 100,
			STORM_SHARE_HIGH * 100,
			STORM_FIRST_SEA,
			LAST_SEA_TO_SIMULATE,
			stormMean * 100,
			if stormOk then "PASS" else "FAIL",
			STORM_FIRST_SEA,
			LAST_SEA_TO_SIMULATE,
			meanSpread.median * 100,
			meanSpread.p10 * 100,
			meanSpread.p90 * 100,
			table.concat(stormCells, ", ")
		),
		string.format(
			"Sea 1 of the model (no levels until gate 2, no ftueBoost): median %.1f min; the time to sea 7 with the scenario's sea 1 (%.2f min) instead: %.1f min (info).",
			sea1,
			SCENARIO_SEA1_MINUTES,
			(if reference.cumulativeSpread then reference.cumulativeSpread.median else 0) - sea1 + SCENARIO_SEA1_MINUTES
		),
		string.format(
			"Run (b) at r = %d (the stage 1 closest fit), same k and seeds: sea 2 -> 3 %s, sea 3 -> 4 %s (info).",
			CLOSEST_FIT_R,
			deltas(closestFit, 2),
			deltas(closestFit, 3)
		),
		string.format(
			"First-entry events (info): the caravan's coins over the coins boost, median %s of G(5); the northern lights' expected extra value on the fleet's next %d departures, median %s of G(8) -- those departures bring a mutation with it in %.1f%% of cases, without it %.1f%% (+%.1f pp). Run (b) without the events at the same k: seas 3-7 %s min (with them %s); to sea 7 %.1f min (with them %.1f).",
			shareOf(reference.caravanCoins, 5),
			auroraDepartures,
			shareOf(reference.auroraExpected, 8),
			auroraAny * 100,
			plainAny * 100,
			(auroraAny - plainAny) * 100,
			medians(noSeaEvents, 3, 7),
			medians(reference, 3, 7),
			if noSeaEvents.cumulativeSpread then noSeaEvents.cumulativeSpread.median else 0,
			if reference.cumulativeSpread then reference.cumulativeSpread.median else 0
		),
		string.format(
			"Level purchases cut time by %.1f%%-%.1f%% vs run (a) over seas 2-9.",
			savingsLow * 100,
			savingsHigh * 100
		),
		`p10 .. p90 width in points of the target, (b) vs stage 1: {table.concat(widthRow, ", ")}.`,
		if #wider > 0
			then `Wider than stage 1: seas {table.concat(wider, ", ")} -- the criterion is the median, p10 .. p90 is for information (SPEC_SYSTEMS §11 sim 3, stage 2 edit 10); see run (d) for the events' share; what is left in (d) is the finds' luck (the eggs' section).`
			else "No sea is wider than in stage 1.",
		"The reference wears items and buys the furthest sea's basic egg (commit D): chest, gift and bought eggs open, their finds are merged and worn, never sold; the chest share counts the chests' coins only.",
		"",
	}

	local chunks = {
		{ renderRun("(a) No level purchases (rebuilds still bought)", noLevels, false) },
		{ renderRun("(b) The game: levels per class, rebuilds, routes (checked)", reference, true) },
		{ renderRun("(c) Disproven flat cost, one level table (comparison only)", flatPersistent, false) },
		{
			renderRun(
				"(d) Run (b) without voyage events, storms and the market event (the events' share of the spread)",
				noEvents,
				false
			),
		},
	}
	local referencePassed = chunks[2][2]
	local holdChecked = true
	for _, trajectory in reference.trajectories do
		holdChecked = holdChecked and trajectory.missedAtGate == 0
	end
	for _, chunk in chunks do
		for _, line in chunk[1] do
			table.insert(lines, line)
		end
	end
	for _, line in eggLines(reference, noEvents, LAST_SEA_TO_SIMULATE) do
		table.insert(lines, line)
	end
	for _, line in bossLines(reference, bossesAtHalf, bareBosses) do
		table.insert(lines, line)
	end
	for _, line in rainbowLines(reference) do
		table.insert(lines, line)
	end
	for _, line in engineLines(reference) do
		table.insert(lines, line)
	end
	for _, line in petLines(reference) do
		table.insert(lines, line)
	end
	for _, line in captainLines(reference) do
		table.insert(lines, line)
	end
	for _, line in forgeLines(reference) do
		table.insert(lines, line)
	end
	for _, line in catalogLines(reference) do
		table.insert(lines, line)
	end
	local warehouse, warehouseOk = warehouseLines(reference)
	for _, line in warehouse do
		table.insert(lines, line)
	end
	for _, line in sim8Lines do
		table.insert(lines, line)
	end
	for _, line in sim7Lines(reference, noEvents) do
		table.insert(lines, line)
	end

	return {
		markdown = table.concat(lines, "\n"),
		passed = referencePassed and sim8Passed and incomeOk and holdChecked and warehouseOk and stormOk,
	}
end

return ReferencePlayer
