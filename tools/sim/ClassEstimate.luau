-- Early estimate for stage 3 part 1 (docs/plans/stage3.md, "Ранняя
-- оценка"): the reference player with ship classes. Separate ships, a
-- rebuild only at a ship's return, levels per class, coins carried over a
-- gate, purchases effective from the next departure. A draft of the model
-- that commit 2 turns into ReferenceModel; nothing else reads it.
--
-- Usage: lune run tools/sim/ClassEstimate.luau <mode> [trials] [p] [share]
--   base -- the "same cargo per voyage" rule vs the x0.2-per-sea rule
--   p    -- penalties 0.2 / 0.25 and a free class
--   fit  -- bisect k per class for seas 3-9 on seeds 444, report on 222
local CostCurve = require("../../src/shared/logic/CostCurve")
local Market = require("../../src/shared/logic/Market")
local Voyage = require("../../src/shared/logic/Voyage")
local VoyageEvents = require("../../src/shared/logic/VoyageEvents")
local Chests = require("../../src/shared/logic/Chests")
local Economy = require("../../src/shared/logic/Economy")
local config = require("../../src/shared/data/config")

local CLASS_SEA = { 2, 3, 4, 5, 6, 7, 8, 9, 10 } -- class index -> its own sea
local function classOfSea(m)
	for i, s in CLASS_SEA do
		if s >= m then
			return i
		end
	end
	return #CLASS_SEA
end

local function makeRng(seed)
	math.randomseed(seed)
	return {
		NextNumber = function()
			return math.random()
		end,
	}
end

local function median(t)
	local s = table.clone(t)
	table.sort(s)
	return s[math.clamp(math.floor(0.5 * (#s - 1) + 0.5) + 1, 1, #s)]
end
local function pct(t, p)
	local s = table.clone(t)
	table.sort(s)
	return s[math.clamp(math.floor(p * (#s - 1) + 0.5) + 1, 1, #s)]
end

-- opts: rule ("min" | "penalty"), p, k (table by class index), price share, events (bool), skipClassSea (n or nil), neverRebuild
local function trajectory(opts, rng)
	local cfg = config
	local r = cfg.economy.shipUnitsPerMinute
	local cc = cfg.costCurve
	local t = 0
	local coins = 0
	local m = 1
	local S = {}
	local lastSaleAt = {}
	local chestPity = 0
	local levels = {}
	local function lv(c)
		levels[c] = levels[c] or { cargo = 0, speed = 0 }
		return levels[c]
	end
	local boost = { until_ = -1, mult = 1 }
	local seaStart = 0
	local seaTimes = {}
	local rebuildAt = {}

	local function voyageSec(s)
		return cfg.seas[s].voyageSeconds
	end
	local function baseCargo(c, s)
		local k = opts.k[c] or 1
		local own = CLASS_SEA[c]
		if opts.rule == "min" then
			return r * k * voyageSec(math.min(s, own)) / 60
		else
			local beyond = math.max(0, s - own)
			return r * k * voyageSec(s) / 60 * opts.p ^ beyond
		end
	end
	local function cargoOf(c, s, L)
		return math.floor(
			baseCargo(c, s) * CostCurve.smoothMilestoneMultiplier(L, cc.milestoneInterval, cc.milestoneFactor) + 1e-9
		)
	end
	local function durOf(s, L)
		return Voyage.duration(voyageSec(s), L, cc.timeDecay)
	end

	local ships = {}
	local sales = {} -- { at, sea, qty, mult }
	local function depart(ship)
		local L = lv(ship.class)
		ship.sea = m
		ship.cargo = cargoOf(ship.class, m, L.cargo)
		ship.duration = durOf(m, L.speed)
		ship.returnAt = t + ship.duration
		if opts.events and t >= 0 then
			local rolled = VoyageEvents.roll(rng, chestPity, cfg)
			chestPity = rolled.chestPityNext
			ship.event = rolled.outcome
		else
			ship.event = "nothing"
		end
	end

	local function income()
		local total = 0
		local price = Market.price(S[m] or 0, cfg.seas[m].baseValue, cfg.market.K)
		for _, ship in ships do
			local L = lv(ship.class)
			total += cargoOf(ship.class, m, L.cargo) * price / (durOf(m, L.speed) / 60)
		end
		return total
	end
	local function incomeWith(fn)
		local saved = {}
		for c, L in levels do
			saved[c] = { cargo = L.cargo, speed = L.speed }
		end
		local savedClasses = {}
		for i, ship in ships do
			savedClasses[i] = ship.class
		end
		fn()
		local v = income()
		for c, L in saved do
			levels[c] = L
		end
		for i, ship in ships do
			ship.class = savedClasses[i]
		end
		return v
	end

	local function tryPurchases(idleShip)
		while true do
			if m < cfg.ftue.upgradesUnlockSea or m > opts.lastSea then
				return
			end
			local G = Voyage.gateCost(m + 1, cfg)
			local inc = income()
			local remaining = G - coins
			if remaining <= 0 then
				return
			end
			local oldTime = remaining / inc
			local best
			local function consider(kind, cost, newInc, arg)
				if coins >= cost and newInc > inc then
					local gain = oldTime - (remaining + cost) / newInc
					if gain > 0 and (best == nil or gain > best.gain) then
						best = { kind = kind, cost = cost, gain = gain, arg = arg }
					end
				end
			end
			local classes = {}
			for _, ship in ships do
				classes[ship.class] = true
			end
			for c in classes do
				local L = lv(c)
				consider(
					"cargo",
					CostCurve.upgradePrice(L.cargo, m, cc),
					incomeWith(function()
						lv(c).cargo += 1
					end),
					c
				)
				consider(
					"speed",
					CostCurve.upgradePrice(L.speed, m, cc),
					incomeWith(function()
						lv(c).speed += 1
					end),
					c
				)
			end
			local target = classOfSea(m)
			if idleShip and idleShip.class < target and not opts.neverRebuild and opts.skipClassSea ~= m then
				local price = opts.share * Voyage.gateCost(CLASS_SEA[target], cfg)
				consider(
					"rebuild",
					price,
					incomeWith(function()
						idleShip.class = target
					end),
					idleShip
				)
			end
			if best == nil then
				return
			end
			coins -= best.cost
			if best.kind == "cargo" then
				lv(best.arg).cargo += 1
			elseif best.kind == "speed" then
				lv(best.arg).speed += 1
			else
				best.arg.class = target
				rebuildAt[m] = rebuildAt[m] or {}
				table.insert(rebuildAt[m], (t - seaStart) / 60)
			end
		end
	end

	local function checkGate()
		while m < opts.lastSea + 1 do
			local G = Voyage.gateCost(m + 1, cfg)
			if coins < G then
				return
			end
			coins -= G
			seaTimes[m] = (t - seaStart) / 60
			m += 1
			seaStart = t
			if m == 2 then
				local ship2 = { class = 1 }
				table.insert(ships, ship2)
				depart(ship2)
			end
		end
	end

	local units = {}
	local function sell(sale)
		t = math.max(t, sale.at)
		local s = sale.sea
		local minutes = (t - (lastSaleAt[s] or t)) / 60
		S[s] = Market.decaySupply(S[s] or 0, minutes, cfg.market.decayPerMinute)
		lastSaleAt[s] = t
		local revenue, newS = Market.sell(S[s], sale.qty, cfg.seas[s].baseValue, cfg.market.K)
		S[s] = newS
		revenue *= sale.mult
		if t < boost.until_ then
			revenue *= boost.mult
		end
		coins += revenue
		units[s] = (units[s] or 0) + sale.qty
	end
	-- Sales already due at time `now` (the first part of a returned
	-- ship's cargo): sold before the rebuild decision, as in the game
	-- (claim -> sell -> rebuild -> send).
	local function sellDue(now)
		local i = 1
		while i <= #sales do
			if sales[i].at <= now then
				sell(table.remove(sales, i))
			else
				i += 1
			end
		end
	end

	local first = { class = 1 }
	table.insert(ships, first)
	depart(first)

	while m <= opts.lastSea do
		-- next event
		local nextShip, nextAt = nil, math.huge
		for _, ship in ships do
			if ship.returnAt < nextAt then
				nextShip, nextAt = ship, ship.returnAt
			end
		end
		local saleIdx, saleAt = nil, math.huge
		for i, sale in sales do
			if sale.at < saleAt then
				saleIdx, saleAt = i, sale.at
			end
		end
		if saleAt <= nextAt then
			sell(table.remove(sales, saleIdx))
			checkGate()
			tryPurchases(nil)
		else
			t = nextAt
			local ship = nextShip
			local mult = config.voyage.mutationMultiplier[ship.event] or 1
			local gap = ship.duration / #ships
			local chunks = math.max(1, math.floor(gap / 60 + 0.5))
			local base = math.floor(ship.cargo / chunks)
			local rem = ship.cargo - base * chunks
			for j = 1, chunks do
				local q = base + (if j <= rem then 1 else 0)
				if q > 0 then
					table.insert(sales, { at = t + (j - 1) * 60, sea = ship.sea, qty = q, mult = mult })
				end
			end
			if
				Chests
				and (
					ship.event == "wooden_chest"
					or ship.event == "silver_chest"
					or ship.event == "gold_chest"
					or ship.event == "cursed_chest"
				)
			then
				local V = ship.cargo * cfg.seas[ship.sea].baseValue
				local content = Chests.open(ship.event, V, rng, cfg)
				if content.kind == "coins" then
					coins += content.coins
				elseif content.kind == "egg" then
					coins += (content.count or 1) * Economy.eggPrice(ship.sea, content.tier, cfg)
				elseif content.kind == "item" then
					coins += Economy.sellValue(content.minRarity, "normal", ship.sea, cfg)
				elseif content.kind == "coins_boost" then
					boost.until_ = t + content.durationMinutes * 60
					boost.mult = content.multiplier
				end
			end
			sellDue(t)
			checkGate()
			tryPurchases(ship)
			depart(ship)
		end
	end
	return seaTimes, rebuildAt, units
end

local function run(opts, seedBase, trials)
	local per = {}
	local cum = {}
	local rebuilds = {}
	local flow = {}
	for trial = 1, trials do
		local rng = makeRng(seedBase + trial)
		local times, rb, units = trajectory(opts, rng)
		local c = 0
		for s = 1, opts.lastSea do
			per[s] = per[s] or {}
			table.insert(per[s], times[s])
			if s <= 6 then
				c += times[s]
			end
			flow[s] = flow[s] or {}
			table.insert(flow[s], (units[s] or 0) / math.max(times[s], 1e-9))
			rebuilds[s] = rebuilds[s] or { n = 0, first = {} }
			if rb[s] then
				rebuilds[s].n += #rb[s]
				table.insert(rebuilds[s].first, rb[s][1])
			end
		end
		table.insert(cum, c)
	end
	return per, cum, rebuilds, flow
end

local function report(title, opts, seedBase, trials)
	local per, cum, rebuilds, flow = run(opts, seedBase, trials)
	print("== " .. title)
	for s = 1, opts.lastSea do
		local target = config.seas[s + 1].gateTimeMinutesRef
		local med = median(per[s])
		local rb = rebuilds[s]
		print(
			string.format(
				"sea %d: median %7.1f (%+6.1f%%) p10..p90 %.1f..%.1f (%+.0f%%..%+.0f%%)  rebuilds/traj %.2f first@ %s  units/min %.0f",
				s,
				med,
				(med - target) / target * 100,
				pct(per[s], 0.1),
				pct(per[s], 0.9),
				(pct(per[s], 0.1) - target) / target * 100,
				(pct(per[s], 0.9) - target) / target * 100,
				rb.n / trials,
				if #rb.first > 0 then string.format("%.1f", median(rb.first)) else "-",
				median(flow[s])
			)
		)
	end
	local mc = median(cum)
	print(string.format("to sea 7: median %.1f (%+.1f%%)", mc, (mc - 189) / 189 * 100))
end

local process = require("@lune/process")
local mode = process.args[1] or "base"
local trials = tonumber(process.args[2] or "60") or 60
local ones = {}
if mode == "p" then
	for _, pv in { 0.2, 0.25 } do
		report(
			`penalty {pv}, k=1, share 0.2`,
			{ rule = "penalty", p = pv, k = ones, share = 0.2, events = true, lastSea = 9 },
			222,
			trials
		)
	end
	report(
		"penalty 0.2, k=1, share 0 (free class)",
		{ rule = "penalty", p = 0.2, k = ones, share = 0, events = true, lastSea = 9 },
		222,
		trials
	)
end
if mode == "fit" then
	local pv = tonumber(process.args[3] or "0.2")
	local share = tonumber(process.args[4] or "0.2")
	local k = {}
	for c = 2, 8 do
		local sea = c + 1
		local target = config.seas[sea + 1].gateTimeMinutesRef
		local lo, hi = 0.5, 4
		for _ = 1, 12 do
			local mid = (lo + hi) / 2
			k[c] = mid
			local per =
				run({ rule = "penalty", p = pv, k = k, share = share, events = true, lastSea = sea }, 444, trials)
			if median(per[sea]) > target then
				lo = mid
			else
				hi = mid
			end
		end
		k[c] = math.floor((lo + hi) / 2 * 100 + 0.5) / 100
		print(string.format("class %d (sea %d): k = %.2f", c, sea, k[c]))
	end
	report(
		`fitted, penalty {pv}, share {share}, report seeds`,
		{ rule = "penalty", p = pv, k = k, share = share, events = true, lastSea = 9 },
		222,
		trials
	)
	report("fitted, no events", { rule = "penalty", p = pv, k = k, share = share, events = false, lastSea = 9 }, 222, 1)
end
if mode == "base" then
	report(
		"min rule, k=1, share 0.2, events",
		{ rule = "min", k = ones, share = 0.2, events = true, lastSea = 9 },
		222,
		trials
	)
	report(
		"penalty 0.4, k=1, share 0.2, events",
		{ rule = "penalty", p = 0.4, k = ones, share = 0.2, events = true, lastSea = 9 },
		222,
		trials
	)
	report(
		"penalty 0.4, never rebuild",
		{ rule = "penalty", p = 0.4, k = ones, share = 0.2, events = true, lastSea = 9, neverRebuild = true },
		222,
		trials
	)
end
return { run = run, report = report, trajectory = trajectory }
