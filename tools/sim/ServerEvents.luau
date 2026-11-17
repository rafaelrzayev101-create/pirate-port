-- The server's events against the reference (stage 4 plan, «Ранняя
-- оценка»; later RunAll's ServerEvents section): one reference player
-- with storms, barrels and the market event (SPEC_SYSTEMS §7-§8), the
-- friends' bonus (SPEC_ENGAGEMENT §4), and crowds of reference players in
-- step on every shared market (§11 sim 4), on the reference's seeds. A
-- variant is a job of tools/sim/Parallel: "<variant>|<trials>|<seed>".
-- The storm's shared goal: every storm window after 10:00 with the
-- player's sales in it and the goal for this player alone, and
-- ServerEvents.goalStats over them.

local ReferenceModel = require("./ReferenceModel")
local CostCurve = require("../../src/shared/logic/CostCurve")
local config = require("../../src/shared/data/config")

local ServerEvents = {}

-- The numbers of SPEC_SYSTEMS §7-§8 and SPEC_ENGAGEMENT §4.
local STORMS = { everyMin = 15, everyMax = 20, duration = 5, eventMult = 3, goalMinutes = 10 }
local BARRELS = { everyMin = 20, everyMax = 30, coinsMinM = 0.03, coinsMaxM = 0.1, eggChance = 0.03 }
local MARKET = { every = 60, duration = 20, mult = 2 }

ServerEvents.LAST_SEA = 7
ServerEvents.VARIANTS = {
	"base",
	"storm",
	"barrels",
	"market",
	"f105",
	"f125",
	"solo",
	"soloF125",
	"crowd3",
	"crowd4",
	"crowd8",
	"crowd3solo",
	"crowd8solo",
}
local OPTIONS: { [string]: ReferenceModel.ServerOptions } = {
	base = {},
	storm = { storms = STORMS },
	barrels = { barrels = BARRELS },
	market = { marketEvent = MARKET },
	f105 = { friendsMult = 1.05 },
	f125 = { friendsMult = 1.25 },
	solo = { storms = STORMS, barrels = BARRELS, marketEvent = MARKET },
	soloF125 = { storms = STORMS, barrels = BARRELS, marketEvent = MARKET, friendsMult = 1.25 },
	crowd3 = { crowd = 3 },
	crowd4 = { crowd = 4 },
	crowd8 = { crowd = 8 },
	crowd3solo = { storms = STORMS, barrels = BARRELS, marketEvent = MARKET, crowd = 3 },
	crowd8solo = { storms = STORMS, barrels = BARRELS, marketEvent = MARKET, crowd = 8 },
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
	local income, barrel, market = {}, {}, {}
	local eggs, stormDepartures, windows = 0, 0, {}
	for _, trajectory in run.trajectories do
		for sea = 1, ServerEvents.LAST_SEA do
			income[sea] = (income[sea] or 0) + (trajectory.income[sea] or 0)
			barrel[sea] = (barrel[sea] or 0) + (trajectory.barrelValue[sea] or 0)
			market[sea] = (market[sea] or 0) + (trajectory.marketEventValue[sea] or 0)
		end
		eggs += trajectory.barrelEggs
		stormDepartures += trajectory.stormDepartures
		for _, window in trajectory.stormWindows do
			table.insert(windows, { window.sea, window.sales, window.goal })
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
		windows = windows,
	}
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
