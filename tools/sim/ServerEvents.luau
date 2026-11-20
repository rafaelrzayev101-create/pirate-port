-- The server's events against the reference (stage 4 plan, «Ранняя
-- оценка»; later RunAll's ServerEvents section): one reference player
-- with storms, barrels and the market event (SPEC_SYSTEMS §7-§8), the
-- friends' bonus (SPEC_ENGAGEMENT §4), and crowds of reference players in
-- step on every shared market (§11 sim 4), on the reference's seeds. A
-- variant is a job of tools/sim/Parallel: "<variant>|<trials>|<seed>".
-- The storm's shared goal: every storm window after 10:00 with the
-- player's sales in it and the goal for this player alone, and
-- ServerEvents.goalStats over them.
--
-- RunAll's section (SPEC_SYSTEMS §11 sim 4; stage 4 plan, M1): crowds of
-- 3 and 8 reference players with items in step, against run (b) of
-- ReferencePlayer on the same seeds (its trajectories are the same up to
-- gate 8). Checks: a crowd never speeds a sea up (median), its time to
-- every gate 3-8 is never shorter (median, p10 and p90), and sea 1 (fish,
-- an own market) takes exactly the same minutes in every trajectory. A
-- single sea's p10 may be shorter in a crowd: a slower sea opens more
-- eggs, and their items speed up the next one -- the eggs by sea show it.

local ReferenceModel = require("./ReferenceModel")
local CostCurve = require("../../src/shared/logic/CostCurve")
local config = require("../../src/shared/data/config")

local ServerEvents = {}

-- The numbers of SPEC_SYSTEMS §7-§8 and SPEC_ENGAGEMENT §4; the storms'
-- from config.storms (stage 4 plan, S1), the barrels' from config.barrels
-- (S3), the rest until their commits.
-- The storms are the reference's since the owner's answer 24 (S2b): every
-- variant gets them but "noStorms".
local STORMS = ReferenceModel.stormOptions(config)
-- The expected coins of a departure's voyage events, in V (the voyage's
-- value): the chests' coins (their coin entries' mean) and the mutations'
-- extra -- 0.285 with the documents' table (0.133 + 0.152).
function ServerEvents.eventCoinsPerVoyage(cfg): number
	local chances, extra = cfg.voyage.eventChances, cfg.voyage.mutationMultiplier
	local total = 0
	for outcome, mult in extra do
		total += (chances[outcome] or 0) * (mult - 1)
	end
	for chestId, entries in cfg.voyage.chestContents do
		local chance = chances[chestId] or 0
		for _, entry in entries do
			if entry.kind == "coins" then
				total += chance * entry.chance * (entry.min + entry.max) / 2
			end
		end
	end
	return total
end

-- "The departure waits for the storm" (plan, S1): in a storm a departure's
-- events are worth eventMult x E instead of E, so waiting w of a voyage
-- (losing w x (1 + E) of the voyage's value) pays while the storm comes
-- within (eventMult - 1) E / (1 + E) of the voyage: 0.44 at x3, 0.67 at x4
-- (S2b); the waiter knows the next storm's start -- an upper bound.
function ServerEvents.waitShare(cfg): number
	local events = ServerEvents.eventCoinsPerVoyage(cfg)
	return (cfg.storms.eventMult - 1) * events / (1 + events)
end
local WAIT_SHARE = ServerEvents.waitShare(config)
local STORM_WAIT = table.clone(STORMS)
STORM_WAIT.waitShare = WAIT_SHARE
-- "Holds the goods for the storm" (plan, S2): every sale from 10:00
-- waits for the next storm -- the most a player can put into the goal.
local STORM_HOLD = table.clone(STORMS)
STORM_HOLD.holdSales = true
-- Barrels from config.barrels (S3); they need clicks, so they stay out of
-- the reference (owner's answer 29) and are shown against it.
local BARRELS = config.barrels
-- The market event from config.market.event (M2): the reference has it by
-- default (owner's answer 29), `noMarket` turns it off.
local MARKET = ReferenceModel.marketOptions(config)

ServerEvents.LAST_SEA = 7
ServerEvents.VARIANTS = {
	"base",
	"noStorms",
	"barrels",
	"noMarket",
	"f105",
	"f125",
	"solo",
	"soloF125",
	"crowd3",
	"crowd4",
	"crowd8",
	"crowd3solo",
	"crowd8solo",
	"stormWait",
	"stormHold",
}
-- "base" is the reference (run (b): its storms); "solo" adds the other
-- two events of the first kind (plan, reading 1), barrels and the market
-- event.
local OPTIONS: { [string]: ReferenceModel.ServerOptions } = {
	base = {},
	noStorms = { storms = false },
	barrels = { barrels = BARRELS },
	noMarket = { marketEvent = false },
	f105 = { friendsMult = 1.05 },
	f125 = { friendsMult = 1.25 },
	solo = { barrels = BARRELS, marketEvent = MARKET },
	soloF125 = { barrels = BARRELS, marketEvent = MARKET, friendsMult = 1.25 },
	crowd3 = { crowd = 3 },
	crowd4 = { crowd = 4 },
	crowd8 = { crowd = 8 },
	crowd3solo = { barrels = BARRELS, marketEvent = MARKET, crowd = 3 },
	crowd8solo = { barrels = BARRELS, marketEvent = MARKET, crowd = 8 },
	stormWait = { storms = STORM_WAIT },
	stormHold = { storms = STORM_HOLD },
}
ServerEvents.OPTIONS = OPTIONS

-- The reference run (b)'s options with `server`, as ReferencePlayer has them.
function ServerEvents.options(server: ReferenceModel.ServerOptions, trials: number, seed: number, lastSea: number?)
	return {
		costFn = function(level: number, seaIndex: number): number
			return CostCurve.upgradePrice(level, seaIndex, config.costCurve)
		end,
		resetLevelsPerSea = true,
		canPurchase = true,
		seedBase = seed,
		trials = trials,
		lastSea = lastSea or ServerEvents.LAST_SEA,
		cfg = config,
		server = server,
	}
end

-- One variant: per sea the median, p10, p90 and target; the time to sea
-- 7; the barrels' and the market event's coins by sea against the sea's
-- income; barrel eggs; departures in a storm; every storm window.
function ServerEvents.measure(name: string, trials: number, seed: number)
	local server = OPTIONS[name]
	assert(server ~= nil, `unknown variant {name}`)
	local run = ReferenceModel.run(ServerEvents.options(server, trials, seed))
	local seas = {}
	for _, row in run.rows do
		seas[row.seaIndex] = {
			median = row.medianMinutes,
			p10 = row.p10Minutes,
			p90 = row.p90Minutes,
			target = row.targetMinutes,
		}
	end
	local income, barrel, market, sea1 = {}, {}, {}, {}
	local seaMinutes, eggsBySea = {}, {}
	local eggs, stormDepartures, windows = 0, 0, {}
	local stormWaits, stormWaitSeconds = 0, 0
	local earliestStormDeparture = math.huge
	-- The least of (a departure in a storm - that trajectory's 10:00 on the
	-- scenario's clock): never negative when nothing comes before it.
	local quietMargin = math.huge
	for _, trajectory in run.trajectories do
		for sea = 1, ServerEvents.LAST_SEA do
			income[sea] = (income[sea] or 0) + (trajectory.income[sea] or 0)
			barrel[sea] = (barrel[sea] or 0) + (trajectory.barrelValue[sea] or 0)
			market[sea] = (market[sea] or 0) + (trajectory.marketEventValue[sea] or 0)
		end
		table.insert(sea1, trajectory.seaMinutes[1])
		table.insert(seaMinutes, trajectory.seaMinutes)
		for sea, count in trajectory.eggsOpenedBySea do
			eggsBySea[sea] = (eggsBySea[sea] or 0) + count
		end
		eggs += trajectory.barrelEggs
		stormDepartures += trajectory.stormDepartures
		stormWaits += trajectory.stormWaits
		stormWaitSeconds += trajectory.stormWaitSeconds
		for _, at in trajectory.stormDepartureTimes do
			earliestStormDeparture = math.min(earliestStormDeparture, at)
			quietMargin = math.min(quietMargin, at - trajectory.serverQuietUntil)
		end
		for _, window in trajectory.stormWindows do
			if window.sea <= ServerEvents.LAST_SEA then
				table.insert(windows, { window.sea, window.sales, window.goal })
			end
		end
	end
	return {
		seas = seas,
		toSea7 = run.cumulativeSpread,
		income = income,
		barrel = barrel,
		market = market,
		barrelEggs = eggs,
		stormDepartures = stormDepartures,
		stormWaits = stormWaits,
		stormWaitSeconds = stormWaitSeconds,
		earliestStormDeparture = earliestStormDeparture,
		quietMargin = quietMargin,
		windows = windows,
		sea1 = sea1,
		seaMinutes = seaMinutes,
		eggsBySea = eggsBySea,
	}
end

-- The time to gate g (seas 1..g-1) of every trajectory that got there.
local function toGate(trajectories: { { [number]: number } }, gate: number): { number }
	local list = {}
	for _, minutes in trajectories do
		local total, complete = 0, true
		for sea = 1, gate - 1 do
			local value = minutes[sea]
			if value == nil then
				complete = false
				break
			end
			total += value
		end
		if complete then
			table.insert(list, total)
		end
	end
	return list
end

-- RunAll's variants and their jobs for the pool (cost: seconds of a core,
-- as ReferencePlayer's jobs give theirs): the crowds (M1) and one player
-- with the server's events, for information (S1 on; question 24).
ServerEvents.REPORT_VARIANTS = { "crowd3", "crowd8" }
ServerEvents.EVENT_VARIANTS = { "noStorms", "noMarket", "stormWait", "stormHold", "barrels" }

function ServerEvents.jobs(trials: number, seed: number): { { module: string, key: string, cost: number } }
	local list = {}
	for _, names in { ServerEvents.REPORT_VARIANTS, ServerEvents.EVENT_VARIANTS } do
		for _, name in names do
			table.insert(list, { module = "ServerEvents", key = `{name}|{trials}|{seed}`, cost = 60 })
		end
	end
	return list
end

-- Run (b) runs to gate 10, the variants to gate 8 (LAST_SEA 7); its
-- trajectories are the same up to there, so its windows and departures in
-- a storm are counted on the variants' horizon: windows of seas up to
-- LAST_SEA, departures before the trajectory's gate LAST_SEA + 1.
function ServerEvents.windowsOf(trajectories: { any }): { { number } }
	local list = {}
	for _, trajectory in trajectories do
		for _, window in trajectory.stormWindows do
			if window.sea <= ServerEvents.LAST_SEA then
				table.insert(list, { window.sea, window.sales, window.goal })
			end
		end
	end
	return list
end

-- A trajectory's play seconds at its gate LAST_SEA + 1 (math.huge if it
-- never got there).
function ServerEvents.horizonOf(trajectory): number
	local total = 0
	for sea = 1, ServerEvents.LAST_SEA do
		local minutes = trajectory.seaMinutes[sea]
		if minutes == nil then
			return math.huge
		end
		total += minutes * 60
	end
	return total
end

-- RunAll's section of one player and the storms, for information: run (b)
-- gets them since the owner's answer 24 (S2b), so the variants are run (b)
-- without them (their pace), "the departure waits" and "goods held". Checks
-- only that nothing of the server reaches a player before 10:00 of play on
-- the scenario's clock (ReferenceModel's quietUntil): no departure in a
-- storm before it in run (b) or any variant, and sea 1 takes the same
-- minutes in every trajectory of every variant as in run (b) (nothing of
-- the server comes before gate 2).
function ServerEvents.eventsSection(results: { [string]: any }, reference: any, trials: number, seed: number)
	local labels = {
		noStorms = "without storms",
		noMarket = "without the market event",
		stormWait = "storms, the departure waits",
		stormHold = "storms, goods held for them",
		barrels = "storms, the market event and barrels",
	}
	local storms = config.storms
	local barrels = config.barrels
	local lines = {
		"## Server events, one player (information; SPEC_SYSTEMS §8)",
		"",
		`Run (b) gets the server's storms (owner's answer 24, stage 4 plan, S2b; config.storms: every {storms.everyMinMinutes}-{storms.everyMaxMinutes} min start to start, {storms.durationMinutes} min, events x{storms.eventMult}) from 10:00 of play on the scenario's clock: 10:00 plus the reference's sea-1 lag behind the scenario's gate 2, as the sea-2 boss's floor. Against it on its seeds ({trials} trajectories from {seed}): "without storms" -- their pace; "the departure waits": a ship leaving outside a storm waits for the next if it starts within {string.format(
			"%.2f",
			WAIT_SHARE
		)} of its voyage (the break-even of x{storms.eventMult}), knowing when -- a ceiling for this waiting rule; "goods held": from 10:00 every sale waits for the next storm (the warehouse's capacity not modelled -- a ceiling of the shared goal's share); "barrels" (S3; config.barrels: one every {barrels.everyMinSeconds}-{barrels.everyMaxSeconds} s, coins {barrels.coinsMinM}-{barrels.coinsMaxM} M of the furthest sea, a basic egg in {string.format(
			"%g",
			100 * barrels.eggChance
		)}%): this player takes every one -- a ceiling; they need clicks, so they stay out of the reference (owner's answer 29). Median minutes (p10-p90; against T(n) / against run (b)).`,
		"",
	}
	local header = { "| Sea | T(n) | Run (b)" }
	local rule = { "| --- | --- | ---" }
	for _, name in ServerEvents.EVENT_VARIANTS do
		table.insert(header, labels[name] or name)
		table.insert(rule, "---")
	end
	table.insert(lines, table.concat(header, " | ") .. " |")
	table.insert(lines, table.concat(rule, " | ") .. " |")
	local baseRows = {}
	for _, row in reference.rows do
		baseRows[row.seaIndex] = row
	end
	for sea = 2, ServerEvents.LAST_SEA do
		local row = baseRows[sea]
		local cells = {
			string.format(
				"| %d | %.1f | %.2f (%.1f-%.1f; %+.1f%%)",
				sea,
				row.targetMinutes,
				row.medianMinutes,
				row.p10Minutes,
				row.p90Minutes,
				100 * (row.medianMinutes / row.targetMinutes - 1)
			),
		}
		for _, name in ServerEvents.EVENT_VARIANTS do
			local spread = results[`{name}|{trials}|{seed}`].seas[sea]
			local median = spread.median
			table.insert(
				cells,
				string.format(
					"%.2f (%.1f-%.1f; %+.1f%% / %+.1f%%)",
					median,
					spread.p10,
					spread.p90,
					100 * (median / row.targetMinutes - 1),
					100 * (median / row.medianMinutes - 1)
				)
			)
		end
		table.insert(lines, table.concat(cells, " | ") .. " |")
	end
	table.insert(lines, "")
	local base7 = reference.cumulativeSpread
	local baseStormDepartures, baseMargin = 0, math.huge
	for _, trajectory in reference.trajectories do
		local horizon = ServerEvents.horizonOf(trajectory)
		for _, at in trajectory.stormDepartureTimes do
			baseMargin = math.min(baseMargin, at - trajectory.serverQuietUntil)
			if at <= horizon then
				baseStormDepartures += 1
			end
		end
	end
	local toSea7 = {
		string.format(
			"Minutes to sea 7, median (p10-p90): run (b) %.1f (%.0f-%.0f); %d departures in a storm",
			base7.median,
			base7.p10,
			base7.p90,
			baseStormDepartures
		),
	}
	for _, name in ServerEvents.EVENT_VARIANTS do
		local r = results[`{name}|{trials}|{seed}`]
		local spread = r.toSea7
		local extra = ""
		if r.stormWaits > 0 then
			extra = string.format("; %d waits, %.0f s each on average", r.stormWaits, r.stormWaitSeconds / r.stormWaits)
		end
		table.insert(
			toSea7,
			string.format(
				"%s %.1f (%.0f-%.0f); %d departures in a storm%s",
				labels[name] or name,
				spread.median,
				spread.p10,
				spread.p90,
				r.stormDepartures,
				extra
			)
		)
	end
	table.insert(lines, table.concat(toSea7, "; ") .. ".")
	local barrelRun = results[`barrels|{trials}|{seed}`]
	local shares = {}
	for sea = 2, ServerEvents.LAST_SEA do
		table.insert(
			shares,
			string.format("%d: %.1f%%", sea, 100 * (barrelRun.barrel[sea] or 0) / barrelRun.income[sea])
		)
	end
	table.insert(lines, "")
	table.insert(
		lines,
		string.format(
			"Barrels' coins against the income of each sea (all trajectories): %s; %d basic eggs from barrels in %d trajectories.",
			table.concat(shares, ", "),
			barrelRun.barrelEggs,
			trials
		)
	)
	-- Paired differences (S3; the S1 review's tail): each trajectory of a
	-- variant against the same trajectory of run (b) (same seed and the
	-- same storms). Once the two paths part (a barrel's egg, a purchase at
	-- another time) the voyage events are rolled anew, so the spread holds
	-- that reroll too, not the variant alone.
	table.insert(lines, "")
	table.insert(
		lines,
		"Paired differences against run (b): each trajectory's minutes in a sea against the same trajectory's in run (b), median (p10..p90) of the change; trajectories that didn't reach the sea are left out."
	)
	table.insert(lines, "")
	local pairedHeader = { "| Sea" }
	local pairedRule = { "| ---" }
	for _, name in ServerEvents.EVENT_VARIANTS do
		table.insert(pairedHeader, labels[name] or name)
		table.insert(pairedRule, "---")
	end
	table.insert(lines, table.concat(pairedHeader, " | ") .. " |")
	table.insert(lines, table.concat(pairedRule, " | ") .. " |")
	for sea = 2, ServerEvents.LAST_SEA do
		local cells = { `| {sea}` }
		for _, name in ServerEvents.EVENT_VARIANTS do
			local changes = {}
			for index, minutes in results[`{name}|{trials}|{seed}`].seaMinutes do
				local base = reference.trajectories[index] and reference.trajectories[index].seaMinutes[sea]
				local value = minutes[sea]
				if base ~= nil and value ~= nil and base > 0 then
					table.insert(changes, 100 * (value / base - 1))
				end
			end
			local spread = ReferenceModel.spreadOf(changes)
			table.insert(cells, string.format("%+.1f%% (%+.1f..%+.1f)", spread.median, spread.p10, spread.p90))
		end
		table.insert(lines, table.concat(cells, " | ") .. " |")
	end
	-- The storm's shared goal (S2): goalMinutes x the present players'
	-- reference income, filled by their sales in the storm; windows of one
	-- player alone, and of 1 / 3 / 8 players at random points of their play
	-- (goalStats: draws on an LCG, seed 444). Run (b)'s lone player gets the
	-- silver egg of each goal reached (S2b).
	table.insert(lines, "")
	table.insert(
		lines,
		`The storm's shared goal ({storms.goalMinutes} minutes of the present players' reference income; the plan's threshold for a question: under 5% or over 95% for a lone player):`
	)
	table.insert(lines, "")
	local goalRuns = {
		{ label = "run (b)", windows = ServerEvents.windowsOf(reference.trajectories) },
		{ label = labels.stormHold, windows = results[`stormHold|{trials}|{seed}`].windows },
	}
	for _, goalRun in goalRuns do
		local stats = ServerEvents.goalStats(goalRun.windows, { 1, 3, 8 }, 20000, 444)
		local bySea = {}
		for sea = 1, ServerEvents.LAST_SEA do
			local entry = stats.bySea[sea]
			if entry ~= nil then
				table.insert(bySea, string.format("%d: %.0f%%", sea, 100 * entry.reached))
			end
		end
		table.insert(
			lines,
			string.format(
				"- %s: %d windows, reached by one player %.1f%% (sales/goal median %.2f, p10-p90 %.2f-%.2f; by sea %s); players at random points of their play: 1 / 3 / 8 -- %.1f / %.1f / %.1f%%.",
				goalRun.label,
				stats.count,
				100 * stats.reached,
				stats.median,
				stats.p10,
				stats.p90,
				table.concat(bySea, ", "),
				100 * stats.together[1],
				100 * stats.together[3],
				100 * stats.together[8]
			)
		)
	end
	local quiet = baseMargin >= 0
	for _, name in ServerEvents.EVENT_VARIANTS do
		local r = results[`{name}|{trials}|{seed}`]
		quiet = quiet and r.quietMargin >= 0 and #r.sea1 == #reference.trajectories
		for index, trajectory in reference.trajectories do
			quiet = quiet and r.sea1[index] == trajectory.seaMinutes[1]
		end
	end
	table.insert(lines, "")
	table.insert(
		lines,
		`Before 10:00 of play on the scenario's clock nothing of the server reaches the player: no departure in a storm before it in run (b) or any variant, and sea 1 takes run (b)'s minutes in every trajectory of every variant -- {if quiet
			then "PASS"
			else "FAIL"}`
	)
	table.insert(lines, "")
	return { markdown = table.concat(lines, "\n"), passed = quiet }
end

-- RunAll's section from the pool's results and run (b) (ReferenceModel.run's
-- result on the same seeds and trials).
function ServerEvents.section(results: { [string]: any }, reference: any, trials: number, seed: number)
	local lines = {
		"## Market: crowds of reference players with items (SPEC_SYSTEMS §11 sim 4)",
		"",
		`N reference players in step on every shared market (seas 2-10; fish, sea 1's own market, is not shared): each sale puts N times the cargo into the shared S and pays the player 1/N of it. Run (b)'s options, seeds and trials ({trials} trajectories, seeds from {seed}): without the crowd, the same trajectories as run (b) up to gate 8. Median minutes (p10-p90); the check is on the median (SPEC_SYSTEMS §11 sim 4). Stage 4 plan, early estimate and M1.`,
		"",
		"| Sea | Run (b), min | 3 players, min | Slowdown | 8 players, min | Slowdown |",
		"| --- | --- | --- | --- | --- | --- |",
	}
	local baseRows = {}
	for _, row in reference.rows do
		baseRows[row.seaIndex] = row
	end
	local neverFaster = true
	for sea = 2, ServerEvents.LAST_SEA do
		local row = baseRows[sea]
		local base = row.medianMinutes
		local cells = { string.format("| %d | %.2f (%.1f-%.1f)", sea, base, row.p10Minutes, row.p90Minutes) }
		for _, name in ServerEvents.REPORT_VARIANTS do
			local crowd = results[`{name}|{trials}|{seed}`].seas[sea]
			neverFaster = neverFaster and crowd.median >= base - 1e-9
			table.insert(
				cells,
				string.format("%.2f (%.1f-%.1f) | %.2fx", crowd.median, crowd.p10, crowd.p90, crowd.median / base)
			)
		end
		table.insert(lines, table.concat(cells, " | ") .. " |")
	end
	-- Sea 1: every trajectory's minutes, not only the median.
	local ownSame = true
	for _, name in ServerEvents.REPORT_VARIANTS do
		local crowd = results[`{name}|{trials}|{seed}`].sea1
		ownSame = ownSame and #crowd == #reference.trajectories
		for index, trajectory in reference.trajectories do
			ownSame = ownSame and crowd[index] == trajectory.seaMinutes[1]
		end
	end
	local variants = table.concat(ServerEvents.REPORT_VARIANTS, " and ")
	-- The time to every gate 3-8: median, p10 and p90 never shorter.
	local baseMinutes = {}
	for _, trajectory in reference.trajectories do
		table.insert(baseMinutes, trajectory.seaMinutes)
	end
	table.insert(lines, "")
	table.insert(lines, "Time to each gate from the start, min: median (p10-p90).")
	table.insert(lines, "")
	table.insert(lines, "| Gate | Run (b) | 3 players | 8 players |")
	table.insert(lines, "| --- | --- | --- | --- |")
	local gatesNotShorter = true
	for gate = 3, ServerEvents.LAST_SEA + 1 do
		local base = ReferenceModel.spreadOf(toGate(baseMinutes, gate))
		local cells = { string.format("| %d | %.1f (%.1f-%.1f)", gate, base.median, base.p10, base.p90) }
		for _, name in ServerEvents.REPORT_VARIANTS do
			local crowd = ReferenceModel.spreadOf(toGate(results[`{name}|{trials}|{seed}`].seaMinutes, gate))
			for _, key in { "median", "p10", "p90" } do
				gatesNotShorter = gatesNotShorter and (crowd :: any)[key] >= (base :: any)[key] - 1e-9
			end
			table.insert(cells, string.format("%.1f (%.1f-%.1f)", crowd.median, crowd.p10, crowd.p90))
		end
		table.insert(lines, table.concat(cells, " | ") .. " |")
	end
	-- Eggs opened by sea: a crowd's slower sea opens more of them.
	local baseEggs = {}
	for _, trajectory in reference.trajectories do
		for sea, count in trajectory.eggsOpenedBySea do
			baseEggs[sea] = (baseEggs[sea] or 0) + count
		end
	end
	local eggCells = {}
	for sea = 3, ServerEvents.LAST_SEA do
		local crowdCells = {}
		for _, name in ServerEvents.REPORT_VARIANTS do
			table.insert(crowdCells, tostring(results[`{name}|{trials}|{seed}`].eggsBySea[sea] or 0))
		end
		table.insert(eggCells, `sea {sea} {baseEggs[sea] or 0} -> {table.concat(crowdCells, " / ")}`)
	end
	table.insert(lines, "")
	table.insert(
		lines,
		`A single sea's p10 can be shorter in a crowd: a slower sea opens more eggs, and their items speed up the next sea. Eggs opened over the {trials} trajectories, run (b) -> {variants}: {table.concat(
			eggCells,
			"; "
		)}.`
	)
	local passed = neverFaster and ownSame and gatesNotShorter
	table.insert(lines, "")
	table.insert(
		lines,
		`A crowd never speeds a sea up (median at least run (b)'s in every sea 2-{ServerEvents.LAST_SEA}, {variants}) -- {if neverFaster
			then "PASS"
			else "FAIL"}`
	)
	table.insert(
		lines,
		`A crowd never reaches a gate sooner (median, p10 and p90 of the time to every gate 3-{ServerEvents.LAST_SEA + 1} at least run (b)'s) -- {if gatesNotShorter
			then "PASS"
			else "FAIL"}`
	)
	table.insert(
		lines,
		`Sea 1's own market: the same minutes as run (b) in every trajectory (1.00x) -- {if ownSame
			then "PASS"
			else "FAIL"}`
	)
	table.insert(lines, "")
	return { markdown = table.concat(lines, "\n"), passed = passed }
end

function ServerEvents.job(key: string): any
	local name, trials, seed = string.match(key, "^(%w+)|(%d+)|(%d+)$")
	assert(name ~= nil, `bad job key {key}`)
	return ServerEvents.measure(name :: string, tonumber(trials) :: number, tonumber(seed) :: number)
end

-- The storm's goal over the windows { sea, sales, goal } of a variant:
-- the share one player reaches, by sea, and `players` players at random
-- points of their play (each draw `players` windows of any trajectory and
-- sea; reached when their sales together reach their goals together),
-- `draws` draws from an LCG on `seed`.
function ServerEvents.goalStats(windows: { { number } }, players: { number }, draws: number, seed: number)
	local ratios = {}
	local bySea: { [number]: { reached: number, count: number, ratios: { number } } } = {}
	for _, window in windows do
		local sea, sales, goal = window[1], window[2], window[3]
		local ratio = sales / goal
		table.insert(ratios, ratio)
		local entry = bySea[sea] or { reached = 0, count = 0, ratios = {} }
		bySea[sea] = entry
		entry.count += 1
		entry.reached += if ratio >= 1 then 1 else 0
		table.insert(entry.ratios, ratio)
	end
	table.sort(ratios)
	local function at(sorted: { number }, p: number): number
		return sorted[math.min(#sorted, math.floor(p * #sorted) + 1)]
	end
	local reached = 0
	for _, ratio in ratios do
		reached += if ratio >= 1 then 1 else 0
	end
	local seaStats = {}
	for sea, entry in bySea do
		table.sort(entry.ratios)
		seaStats[sea] = { median = at(entry.ratios, 0.5), reached = entry.reached / entry.count, count = entry.count }
	end
	local rng = ReferenceModel.makeLcg(seed)
	local together = {}
	for _, count in players do
		local hits = 0
		for _ = 1, draws do
			local sales, goal = 0, 0
			for _ = 1, count do
				local window = windows[math.floor(rng:NextNumber() * #windows) + 1]
				sales += window[2]
				goal += window[3]
			end
			hits += if sales >= goal then 1 else 0
		end
		together[count] = hits / draws
	end
	return {
		count = #ratios,
		median = at(ratios, 0.5),
		p10 = at(ratios, 0.1),
		p90 = at(ratios, 0.9),
		reached = reached / #ratios,
		bySea = seaStats,
		together = together,
	}
end

return ServerEvents
