-- Core of the SPEC_SYSTEMS §1 reference player, shared by ReferencePlayer
-- (the report) and the k calibration (CalibrateReference). No report
-- rendering here.
--
-- The player never pauses, claims voyages immediately, sells cargo at the
-- live market price, and buys only when it makes the next gate arrive
-- sooner ((G-coins+c)/(income+d) < (G-coins)/income, SPEC_SYSTEMS §1),
-- picking whichever affordable purchase saves the most time.
--
-- Ship classes (stage 3 plan, part 1, decisions 2 and 5). Ships are
-- simulated one by one, each with its class, voyage and return time:
--   * one boat in sea 1; on entering sea 2 the second boat leaves at once
--     (so the two sail almost in phase);
--   * a ship sails to its class's sea (Ships.routeSea): after a gate the
--     old ships keep their sea, its market and its price;
--   * cargo and voyage length are fixed at departure by the game's own
--     Ships.cargoUnits / Ships.duration (no items: the reference buys no
--     eggs before part 2); levels bought now act from the next departure;
--   * a returned ship's cargo sells in parts, one a minute until the
--     fleet's next return, the first at once -- claim, sell, rebuild, send;
--   * purchases from one list: a cargo or speed level of each class in the
--     fleet (levels belong to the class), and the rebuild of a ship into
--     the furthest sea's class, only when it is back at its dock;
--   * coins carry over a gate; a ship at sea at a gate comes back from the
--     sea it left for.
-- Chests, mutations and the chest pity as before; an egg from a chest is
-- counted as coins at the egg's price (part 2 replaces this).
--
-- A sea's first-entry event (stage 3 plan, part 3, decision 2) through the
-- game's SeaEvents: the gate marks it, it waits until 10:00 of play and
-- comes with a gate or a return, one per trigger. Coins are coins, an item
-- counts at its sell value (like a chest's), the caravan multiplies sales
-- (the bigger of it and a chest's coins boost), the aurora multiplies the
-- mutation chances of the fleet's next departures (owner's answer 6). The income invariant at a gate is
-- counted without these boosts (minIncomeRatio) and with them
-- (minIncomeRatioBoosted). The caravan's coins over the coins boost count
-- in the sea's first-entry share; the aurora's expected extra value is
-- kept per trajectory for the report.
--
-- Gifts for play time (SPEC_SYSTEMS §11 sim 7; stage 3 plan, part 6, task
-- 1), when `timeGifts` is on: config.timeGifts, one day, each at its
-- minute of play (`giftClock` "fromQuiet": counted from
-- ftue.quietEvents.untilSeconds of the scenario's clock, the reference's
-- sea-1 lag behind the scenario's gate 2 added). M is a minute of the
-- furthest sea's reference income at the moment; eggs count as coins at
-- their price (an upper bound), luck has no effect, the gold chest rolls
-- with V = offVoyageChestMinutes x M on its own generator, so it doesn't
-- spend the main stream (the streams still diverge: gifts change the
-- timing). The chest's coins boost counts as the sales' coins over what
-- they'd get without it.

local Market = require("../../src/shared/logic/Market")
local Ships = require("../../src/shared/logic/Ships")
local Voyage = require("../../src/shared/logic/Voyage")
local VoyageEvents = require("../../src/shared/logic/VoyageEvents")
local Chests = require("../../src/shared/logic/Chests")
local Economy = require("../../src/shared/logic/Economy")
local ProfileSchema = require("../../src/shared/logic/ProfileSchema")
local SeaEvents = require("../../src/shared/logic/SeaEvents")

local ReferenceModel = {}

export type CostFn = (level: number, seaIndex: number) -> number

export type Options = {
	costFn: CostFn,
	-- true: levels belong to the class and start at 0 on a new class (the
	-- game); false: one level table for every class (run (c), comparison).
	resetLevelsPerSea: boolean,
	canPurchase: boolean, -- level purchases
	rebuild: ("always" | "never")?, -- default "always"
	skipClassSea: number?, -- SPEC_SYSTEMS §11 sim 8: no rebuild in this sea
	events: boolean?, -- voyage events and chests; default true
	seaEvents: boolean?, -- the seas' first-entry events; default true
	timeGifts: boolean?, -- gifts for play time (sim 7); default false
	giftClock: ("play" | "fromQuiet")?, -- default "play"
	scenarioGate2Seconds: number?, -- the scenario's gate 2, for "fromQuiet"
	giftRng: any?, -- the gift chest's generator (tests); default an LCG per trajectory
	maxMinutes: number?, -- a trajectory stops after this much play
	-- When given (one trial), "sell <sea> <t>", "rebuild <class> <t>" and
	-- "depart <sea> <t>" in order, for the test of the claim -> sell ->
	-- rebuild -> send order.
	log: { string }?,
	seedBase: number,
	trials: number,
	lastSea: number,
	cfg: any,
}

export type Row = {
	seaIndex: number,
	targetMinutes: number,
	measuredMinutes: number,
	delta: number,
	cargoLevel: number,
	speedLevel: number,
	unitsPerMinute: number,
	chestShare: number,
	seaEventShare: number, -- share of the sea's income from first-entry events
	-- Spread over the trials (the mean is measuredMinutes).
	medianMinutes: number,
	p10Minutes: number,
	p90Minutes: number,
	medianDelta: number,
	-- Rebuilds in this sea: share of trajectories where every ship was
	-- rebuilt here, and the median minute after the gate of the first one.
	allRebuiltShare: number,
	firstRebuildMinute: number?,
	reached: number, -- trajectories that opened this sea's next gate
	-- The median with every trajectory that did not open the gate counted
	-- as never (math.huge): for runs stopped by maxMinutes.
	paddedMedianMinutes: number,
}

export type Spread = { median: number, p10: number, p90: number }

-- An independent generator with its own state (a small LCG): drawing from
-- it never touches math.random, so it doesn't spend the trajectory's main
-- stream. Every product stays below 2^53 (exact doubles) for any seed.
function ReferenceModel.makeLcg(seed: number)
	local state = ((seed % 4294967296) * 69069 + 12345) % 4294967296
	return {
		NextNumber = function(_self)
			state = (1664525 * state + 1013904223) % 4294967296
			return state / 4294967296
		end,
	}
end

-- What one gift is worth to the reference in sea `m` (coins; a boost is
-- applied through `boost`). `rng` rolls a chest's content.
function ReferenceModel.giftValue(gift, m: number, rng, cfg, boost: ((mult: number, minutes: number) -> ())?): number
	local M = Economy.incomePerMinute(m, cfg)
	if gift.kind == "coins" then
		return gift.minutesOfIncome * M
	elseif gift.kind == "egg" then
		return gift.count * Economy.eggPrice(m, gift.tier, cfg)
	elseif gift.kind == "luck_boost" then
		return 0 -- the reference buys no eggs: luck changes nothing
	elseif gift.kind == "chest" then
		local content = Chests.open(gift.chestId, cfg.voyage.offVoyageChestMinutes * M, rng, cfg)
		if content.kind == "coins" then
			return content.coins
		elseif content.kind == "egg" then
			return (content.count or 1) * Economy.eggPrice(m, content.tier, cfg)
		elseif content.kind == "item" then
			return Economy.sellValue(content.minRarity, "normal", m, cfg)
		elseif content.kind == "coins_boost" and boost ~= nil then
			boost(content.multiplier, content.durationMinutes)
		end
		return 0
	end
	error(`unknown gift kind {tostring(gift.kind)}`)
end

function ReferenceModel.makeRng(seed: number)
	math.randomseed(seed)
	return {
		NextNumber = function(_self)
			return math.random()
		end,
	}
end

local NO_ITEMS = {}

local function isChestOutcome(outcome: string): boolean
	return outcome == "wooden_chest"
		or outcome == "silver_chest"
		or outcome == "gold_chest"
		or outcome == "cursed_chest"
end

local function runTrajectory(opts: Options, rng, trialSeed: number)
	local cfg = opts.cfg
	local K = cfg.market.K
	local decay = cfg.market.decayPerMinute
	local events = opts.events ~= false
	local seaEvents = opts.seaEvents ~= false
	local maxSeconds = (opts.maxMinutes or math.huge) * 60

	-- A profile shape for the game's Ships functions.
	local shared = { cargo = 0, speed = 0 }
	local upgrades = if opts.resetLevelsPerSea
		then {}
		else setmetatable({}, {
			__index = function()
				return shared
			end,
		})
	local data = { upgrades = upgrades, seaUnlocked = 1, rewards = {}, stats = { playSeconds = 0 } }
	local function levels(class: string)
		if not opts.resetLevelsPerSea then
			return shared
		end
		local entry = upgrades[class]
		if entry == nil then
			entry = { cargo = 0, speed = 0 }
			upgrades[class] = entry
		end
		return entry
	end

	local t = 0
	local coins = 0
	local S, lastSaleAt = {}, {}
	local chestPity = 0
	local boostUntil, boostMult = -1, 1
	local caravanUntil, caravanMult = -1, 1
	local auroraLeft, auroraMult = 0, 1 -- the aurora: departures left
	local ships = {}
	data.ships = ships -- the fleet the game's income function sums over
	local sales = {} -- { at, sea, qty, mult }
	local seaStart = 0
	local gate2At: number? = nil -- when gate 2 opened (the "fromQuiet" gift clock)
	local result = {
		seaMinutes = {},
		levelsAtGate = {},
		rebuildMinutes = {},
		units = {}, -- units of sea n's own resource sold while n was the furthest
		chestValue = {},
		seaEventValue = {},
		-- The caravan's coins over what the coins boost alone would give,
		-- and the aurora's expected extra value at departure (the mutation
		-- chances' rise x the mutations' extra value of that voyage).
		caravanCoins = 0,
		auroraExpected = 0,
		giftValue = {}, -- by the sea the gift came in
		giftChestValue = 0, -- the gift chest's share of it (its boost's coins too)
		giftChestSea = nil :: number?, -- the sea the gift chest came in
		gifts = 0,
		income = {},
		minIncomeRatio = math.huge,
		minIncomeRatioBoosted = math.huge,
	}

	local function supplyNow(seaId: number): number
		local at = lastSaleAt[seaId]
		if at == nil then
			return S[seaId] or 0
		end
		return Market.decaySupply(S[seaId] or 0, (t - at) / 60, decay)
	end
	local function priceOf(seaId: number): number
		return Market.price(supplyNow(seaId), cfg.seas[seaId].baseValue, K)
	end
	local function income(): number
		return Ships.fleetIncomePerMinute(data, cfg, NO_ITEMS, priceOf)
	end

	local function note(text: string)
		if opts.log ~= nil then
			table.insert(opts.log, string.format("%s %.3f", text, t))
		end
	end

	local function depart(ship)
		local sea = Ships.routeSea(data, ship, cfg)
		note(`depart {sea}`)
		local event = "nothing"
		-- As Ships.send: the aurora covers the next departures that roll.
		local mutationMult = if events and auroraLeft > 0 then auroraMult else 1
		if mutationMult > 1 then
			auroraLeft -= 1
		end
		if events and mutationMult > 1 then
			local chances, extra = cfg.voyage.eventChances, cfg.voyage.mutationMultiplier
			local perValue = chances.golden_mutation * (extra.golden_mutation - 1)
				+ chances.rainbow_mutation * (extra.rainbow_mutation - 1)
			local V = Ships.cargoUnits(data, ship, sea, cfg, NO_ITEMS) * cfg.seas[sea].baseValue
			result.auroraExpected += (mutationMult - 1) * perValue * V
		end
		if events then
			local rolled = VoyageEvents.roll(rng, chestPity, cfg, mutationMult)
			chestPity = rolled.chestPityNext
			event = rolled.outcome
		end
		local duration = Ships.duration(data, ship, sea, cfg, NO_ITEMS)
		ship.voyage = {
			sea = sea,
			cargo = Ships.cargoUnits(data, ship, sea, cfg, NO_ITEMS),
			duration = duration,
			returnAt = t + duration,
			event = event,
		}
	end

	-- As Warehouse.saleMultiplier: the bigger of the coins boost and the
	-- caravan.
	-- The gift chest's coins boost (sim 7) is kept apart from a voyage
	-- chest's, so its coins can be counted as the gift's.
	local giftBoostUntil, giftBoostMult = -1, 1
	local function saleBoost(withGift: boolean?): number
		local coinsBoost = if t < boostUntil then boostMult else 1
		if withGift ~= false and t < giftBoostUntil then
			coinsBoost = math.max(coinsBoost, giftBoostMult)
		end
		return math.max(coinsBoost, if t < caravanUntil then caravanMult else 1)
	end

	-- A waiting first-entry event, granted as the game does (SeaEvents).
	local function grantSeaEvent()
		if not seaEvents then
			return
		end
		data.stats.playSeconds = t
		local due = SeaEvents.due(data, cfg)
		if due == nil then
			return
		end
		local reward = SeaEvents.reward(due, cfg)
		data.rewards[reward.key] = "claimed"
		local value = 0
		if reward.kind == "coins" then
			value = reward.amount
		elseif reward.kind == "randomItem" then
			value = Economy.sellValue(reward.minRarity, "normal", due, cfg)
		elseif reward.kind == "boost" and reward.boost == "caravan" then
			caravanUntil, caravanMult = t + reward.durationMinutes * 60, reward.mult
		elseif reward.kind == "boost" and reward.boost == "aurora" then
			-- As Rewards.grant: the bigger multiplier while one is running.
			auroraMult = if auroraLeft > 0 then math.max(auroraMult, reward.mult) else reward.mult
			auroraLeft += reward.departures
		else
			error(`the reference has no rule for a {reward.kind} first-entry event`)
		end
		coins += value
		local m = data.seaUnlocked
		result.seaEventValue[m] = (result.seaEventValue[m] or 0) + value
		result.income[m] = (result.income[m] or 0) + value
	end

	local function sell(sale)
		local s = sale.sea
		note(`sell {s}`)
		S[s] = supplyNow(s)
		lastSaleAt[s] = t
		local revenue, newS = Market.sell(S[s], sale.qty, cfg.seas[s].baseValue, K)
		S[s] = newS
		local plain = revenue * sale.mult
		local boost = saleBoost()
		revenue = plain * boost
		coins += revenue
		local m = data.seaUnlocked
		result.income[m] = (result.income[m] or 0) + revenue
		-- The gift chest's boost part: over what the sale gets without it.
		local giftPart = plain * (boost - saleBoost(false))
		if giftPart > 0 then
			result.giftValue[m] = (result.giftValue[m] or 0) + giftPart
			result.giftChestValue += giftPart
		end
		-- The caravan's part: over what the coins boosts alone give.
		local coinsOnly =
			math.max(if t < boostUntil then boostMult else 1, if t < giftBoostUntil then giftBoostMult else 1)
		local caravanPart = plain * (boost - math.max(coinsOnly, 1))
		if caravanPart > 0 then
			result.caravanCoins += caravanPart
			result.seaEventValue[m] = (result.seaEventValue[m] or 0) + caravanPart
		end
		if s == m then
			result.units[m] = (result.units[m] or 0) + sale.qty
		end
	end
	local function sellDue()
		local i = 1
		while i <= #sales do
			if sales[i].at <= t then
				sell(table.remove(sales, i))
			else
				i += 1
			end
		end
	end

	local function checkGate()
		while data.seaUnlocked <= opts.lastSea do
			local m = data.seaUnlocked
			local G = Voyage.gateCost(m + 1, cfg)
			if coins < G then
				return
			end
			coins -= G
			result.seaMinutes[m] = (t - seaStart) / 60
			local classLevels = levels(Ships.classForSea(m, cfg))
			result.levelsAtGate[m] = { cargo = classLevels.cargo, speed = classLevels.speed }
			-- Owner's invariant: income right before and after the gate,
			-- without the events' boosts and with them.
			local before = income()
			local boostBefore = saleBoost()
			data.seaUnlocked = m + 1
			SeaEvents.markReady(data, m + 1, cfg)
			grantSeaEvent()
			local after = income()
			if before > 0 then
				result.minIncomeRatio = math.min(result.minIncomeRatio, after / before)
				result.minIncomeRatioBoosted =
					math.min(result.minIncomeRatioBoosted, after * saleBoost() / (before * boostBefore))
			end
			seaStart = t
			if data.seaUnlocked == 2 then
				gate2At = t
				local second = { class = ProfileSchema.FIRST_SHIP_CLASS, equipped = {}, crew = {} }
				table.insert(ships, second)
				depart(second)
			end
		end
	end

	local function tryPurchases(returning)
		while true do
			local m = data.seaUnlocked
			if m < cfg.ftue.upgradesUnlockSea or m > opts.lastSea then
				return
			end
			local remaining = Voyage.gateCost(m + 1, cfg) - coins
			if remaining <= 0 then
				return
			end
			local inc = income()
			local oldTime = remaining / inc
			local best = nil
			local function consider(kind: string, cost: number, apply: () -> (), undo: () -> (), arg: any)
				if coins < cost then
					return
				end
				apply()
				local newInc = income()
				undo()
				if newInc > inc then
					local gain = oldTime - (remaining + cost) / newInc
					if gain > 0 and (best == nil or gain > best.gain) then
						best = { kind = kind, cost = cost, gain = gain, arg = arg }
					end
				end
			end
			if opts.canPurchase then
				local seen = {}
				for _, ship in ships do
					local class = ship.class
					if not seen[class] then
						seen[class] = true
						local L = levels(class)
						consider("cargo", opts.costFn(L.cargo, m), function()
							L.cargo += 1
						end, function()
							L.cargo -= 1
						end, L)
						consider("speed", opts.costFn(L.speed, m), function()
							L.speed += 1
						end, function()
							L.speed -= 1
						end, L)
					end
				end
			end
			local target = Ships.classForSea(m, cfg)
			local def = cfg.shipClasses[target]
			if
				returning ~= nil
				and opts.rebuild ~= "never"
				and opts.skipClassSea ~= m
				and def.price ~= nil
				and cfg.shipClasses[returning.class].seaId < def.seaId
			then
				local from = returning.class
				consider("rebuild", def.price, function()
					returning.class = target
				end, function()
					returning.class = from
				end, returning)
			end
			if best == nil then
				return
			end
			coins -= best.cost
			if best.kind == "cargo" then
				best.arg.cargo += 1
			elseif best.kind == "speed" then
				best.arg.speed += 1
			else
				best.arg.class = target
				note(`rebuild {target}`)
				result.rebuildMinutes[m] = result.rebuildMinutes[m] or {}
				table.insert(result.rebuildMinutes[m], (t - seaStart) / 60)
			end
		end
	end

	-- Gifts for play time (sim 7).
	local gifts = if opts.timeGifts then cfg.timeGifts else {}
	local nextGift = 1
	local giftRng = opts.giftRng or ReferenceModel.makeLcg(trialSeed * 7919 + 17)
	local function giftDueAt(index: number): number
		local gift = gifts[index]
		if gift == nil then
			return math.huge
		end
		local at = gift.minutes * 60
		if opts.giftClock == "fromQuiet" then
			-- The scenario's clock: from 10:00, the reference's sea-1 lag
			-- behind the scenario's gate 2 added once gate 2 is open.
			if gate2At == nil then
				return math.huge
			end
			at += cfg.ftue.quietEvents.untilSeconds + math.max(0, gate2At - (opts.scenarioGate2Seconds or 0))
		end
		return at
	end
	local function grantGift()
		local gift = gifts[nextGift]
		note(`gift {nextGift}`)
		nextGift += 1
		local m = data.seaUnlocked
		local value = ReferenceModel.giftValue(gift, m, giftRng, cfg, function(mult, minutes)
			giftBoostUntil = t + minutes * 60
			giftBoostMult = mult
		end)
		coins += value
		result.gifts += 1
		result.giftValue[m] = (result.giftValue[m] or 0) + value
		result.income[m] = (result.income[m] or 0) + value
		if gift.kind == "chest" then
			result.giftChestValue += value
			result.giftChestSea = m
		end
	end

	local first = { class = ProfileSchema.FIRST_SHIP_CLASS, equipped = {}, crew = {} }
	table.insert(ships, first)
	depart(first)

	while data.seaUnlocked <= opts.lastSea and t <= maxSeconds do
		local nextShip, nextAt = nil, math.huge
		for _, ship in ships do
			if ship.voyage.returnAt < nextAt then
				nextShip, nextAt = ship, ship.voyage.returnAt
			end
		end
		local saleAt = math.huge
		for _, sale in sales do
			saleAt = math.min(saleAt, sale.at)
		end
		local giftAt = giftDueAt(nextGift)
		if giftAt <= saleAt and giftAt <= nextAt then
			t = math.max(t, giftAt)
			grantGift()
			sellDue()
			checkGate()
			tryPurchases(nil)
		elseif saleAt <= nextAt then
			t = math.max(t, saleAt)
			sellDue()
			checkGate()
			tryPurchases(nil)
		else
			t = nextAt
			local ship = nextShip :: any
			local voyage = ship.voyage
			local mult = cfg.voyage.mutationMultiplier[voyage.event] or 1
			local gap = voyage.duration / #ships
			local parts = math.max(1, math.floor(gap / 60 + 0.5))
			local base = math.floor(voyage.cargo / parts)
			local rest = voyage.cargo - base * parts
			for j = 1, parts do
				local qty = base + (if j <= rest then 1 else 0)
				if qty > 0 then
					table.insert(sales, { at = t + (j - 1) * 60, sea = voyage.sea, qty = qty, mult = mult })
				end
			end
			if isChestOutcome(voyage.event) then
				local V = voyage.cargo * cfg.seas[voyage.sea].baseValue
				local content = Chests.open(voyage.event, V, rng, cfg)
				local value = 0
				if content.kind == "coins" then
					value = content.coins
				elseif content.kind == "egg" then
					value = (content.count or 1) * Economy.eggPrice(voyage.sea, content.tier, cfg)
				elseif content.kind == "item" then
					value = Economy.sellValue(content.minRarity, "normal", voyage.sea, cfg)
				elseif content.kind == "coins_boost" then
					boostUntil = t + content.durationMinutes * 60
					boostMult = content.multiplier
				end
				coins += value
				local m = data.seaUnlocked
				result.chestValue[m] = (result.chestValue[m] or 0) + value
				result.income[m] = (result.income[m] or 0) + value
			end
			grantSeaEvent()
			sellDue()
			checkGate()
			tryPurchases(ship)
			depart(ship)
		end
	end
	return result
end

local function percentile(sorted: { number }, p: number): number
	if #sorted == 0 then
		return 0
	end
	local index = math.clamp(math.floor(p * (#sorted - 1) + 0.5) + 1, 1, #sorted)
	return sorted[index]
end

function ReferenceModel.spreadOf(values: { number }): Spread
	local sorted = table.clone(values)
	table.sort(sorted)
	return { median = percentile(sorted, 0.5), p10 = percentile(sorted, 0.1), p90 = percentile(sorted, 0.9) }
end

-- Over opts.trials independent trajectories: the mean, the median and
-- p10-p90 of the time to each gate and to sea 7, plus the rebuilds and the
-- owner's income invariant (the least after/before ratio at any gate).
function ReferenceModel.run(opts: Options): {
	rows: { Row },
	cumulativeToSea7: number?,
	cumulativeSpread: Spread?,
	minIncomeRatio: number,
	minIncomeRatioBoosted: number,
	-- Per trajectory: the caravan's coins and the aurora's expected value.
	caravanCoins: { number },
	auroraExpected: { number },
	-- Per trajectory, in seed order (pairs runs on the same seeds): minutes
	-- of each sea, gifts' value by sea, the gift chest's value, gifts given,
	-- income by sea.
	trajectories: { any },
}
	local perSea: { [number]: { number } } = {}
	local sums = {}
	local cumulative: { number } = {}
	local minRatio, minRatioBoosted = math.huge, math.huge
	local caravanCoins, auroraExpected = {}, {}
	local trajectories = {}
	for trial = 1, opts.trials do
		local rng = ReferenceModel.makeRng(opts.seedBase + trial)
		local result = runTrajectory(opts, rng, opts.seedBase + trial)
		table.insert(trajectories, {
			seaMinutes = result.seaMinutes,
			giftValue = result.giftValue,
			giftChestValue = result.giftChestValue,
			giftChestSea = result.giftChestSea,
			gifts = result.gifts,
			income = result.income,
		})
		table.insert(caravanCoins, result.caravanCoins)
		table.insert(auroraExpected, result.auroraExpected)
		minRatio = math.min(minRatio, result.minIncomeRatio)
		minRatioBoosted = math.min(minRatioBoosted, result.minIncomeRatioBoosted)
		local total = 0
		for seaIndex = 1, opts.lastSea do
			local minutes = result.seaMinutes[seaIndex]
			local sum = sums[seaIndex]
			if sum == nil then
				sum = {
					minutes = 0,
					reached = 0,
					cargo = 0,
					speed = 0,
					units = 0,
					chestShare = 0,
					seaEventShare = 0,
					allRebuilt = 0,
					firstRebuild = {},
				}
				sums[seaIndex] = sum
			end
			if minutes ~= nil then
				sum.minutes += minutes
				sum.reached += 1
				perSea[seaIndex] = perSea[seaIndex] or {}
				table.insert(perSea[seaIndex], minutes)
				local at = result.levelsAtGate[seaIndex]
				sum.cargo += at.cargo
				sum.speed += at.speed
				sum.units += if minutes > 0 then (result.units[seaIndex] or 0) / minutes else 0
				local income = result.income[seaIndex] or 0
				sum.chestShare += if income > 0 then (result.chestValue[seaIndex] or 0) / income else 0
				sum.seaEventShare += if income > 0 then (result.seaEventValue[seaIndex] or 0) / income else 0
				total += minutes
				if seaIndex == 6 then
					table.insert(cumulative, total)
				end
			end
			local rebuilds = result.rebuildMinutes[seaIndex]
			if rebuilds ~= nil then
				if #rebuilds >= 2 then
					sum.allRebuilt += 1
				end
				table.insert(sum.firstRebuild, rebuilds[1])
			end
		end
	end

	local rows = {}
	local cumulativeSum = 0
	for _, value in cumulative do
		cumulativeSum += value
	end
	for seaIndex = 1, opts.lastSea do
		local sum = sums[seaIndex]
		local targetMinutes = opts.cfg.seas[seaIndex + 1].gateTimeMinutesRef
		local n = math.max(sum.reached, 1)
		local measuredMinutes = sum.minutes / n
		local spread = ReferenceModel.spreadOf(perSea[seaIndex] or {})
		local padded = table.clone(perSea[seaIndex] or {})
		for _ = sum.reached + 1, opts.trials do
			table.insert(padded, math.huge)
		end
		table.insert(rows, {
			seaIndex = seaIndex,
			targetMinutes = targetMinutes,
			measuredMinutes = measuredMinutes,
			delta = (measuredMinutes - targetMinutes) / targetMinutes,
			medianMinutes = spread.median,
			p10Minutes = spread.p10,
			p90Minutes = spread.p90,
			medianDelta = (spread.median - targetMinutes) / targetMinutes,
			cargoLevel = sum.cargo / n,
			speedLevel = sum.speed / n,
			unitsPerMinute = sum.units / n,
			chestShare = sum.chestShare / n,
			seaEventShare = sum.seaEventShare / n,
			allRebuiltShare = sum.allRebuilt / opts.trials,
			firstRebuildMinute = if #sum.firstRebuild > 0
				then ReferenceModel.spreadOf(sum.firstRebuild).median
				else nil,
			reached = sum.reached,
			paddedMedianMinutes = ReferenceModel.spreadOf(padded).median,
		})
	end

	local complete = #cumulative == opts.trials
	return {
		rows = rows,
		cumulativeToSea7 = if opts.lastSea >= 6 and complete then cumulativeSum / #cumulative else nil,
		cumulativeSpread = if opts.lastSea >= 6 and complete then ReferenceModel.spreadOf(cumulative) else nil,
		minIncomeRatio = minRatio,
		minIncomeRatioBoosted = minRatioBoosted,
		caravanCoins = caravanCoins,
		auroraExpected = auroraExpected,
		trajectories = trajectories,
	}
end

return ReferenceModel
