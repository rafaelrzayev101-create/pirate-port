-- Early estimate of the first-minutes window (stage 2 plan, commit 2): with
-- the calibrated r and c0, can the scripted player reach gate 2 at 3:00
-- +/- 20 s with ftueBoost < 5, and gate 3 at 9:00 +/- 30 s? Deterministic:
-- no voyage events or chests, no egg luck. The full scenario simulation
-- (stage 2 commit 19) replays the same FtuePolicy over hundreds of seeds.
--
-- Steps of DT seconds. Boats carry floor(r * voyageSeconds / 60 * (1 +
-- board bonus) * 2^(L/25)) units, fixed at departure (SPEC_SYSTEMS §6.2,
-- rule until stage 3). A claim moves what fits into the warehouse; the
-- rest waits on board until the next sale. Each claim schedules a "sell
-- everything" after the conveyor delay. ftueBoost multiplies fish revenue
-- until the first sale of sea-2 cargo.

local CostCurve = require("../../src/shared/logic/CostCurve")
local Market = require("../../src/shared/logic/Market")
local Voyage = require("../../src/shared/logic/Voyage")
local Economy = require("../../src/shared/logic/Economy")
local VoyageEvents = require("../../src/shared/logic/VoyageEvents")
local Chests = require("../../src/shared/logic/Chests")
local config = require("../../src/shared/data/config")
local FtuePolicy = require("./FtuePolicy")

local FtueEstimate = {}

local DT = 0.25
local MAX_SECONDS = 20 * 60
local GATE2_TARGET, GATE2_TOLERANCE = 180, 20
local GATE3_TARGET, GATE3_TOLERANCE = 540, 30

local timing = FtuePolicy.timing
local inputs = FtuePolicy.inputs

local function boardBonus(board: string?, cfg): number
	if board == nil then
		return 0
	end
	local tier = if board == "gold" then 2 elseif board == "rainbow" then 3 else 1
	return inputs.plankCargoBonus * cfg.merge.powerMultiplier[tier]
end

function FtueEstimate.boatCargo(seaIndex: number, board: string?, cargoLevel: number, cfg): number
	local costCurve = cfg.costCurve
	local units = cfg.economy.shipUnitsPerMinute
		* cfg.seas[seaIndex].voyageSeconds
		/ 60
		* (1 + boardBonus(board, cfg))
		* CostCurve.smoothMilestoneMultiplier(cargoLevel, costCurve.milestoneInterval, costCurve.milestoneFactor)
	return math.floor(units)
end

-- Expected value of the departure roll (SPEC_SYSTEMS §6.3), in coins only:
-- mutationFactor multiplies sale revenue, chestCoinsPerV is the chest
-- coins per voyage in units of V (cargo x base price). Eggs, items and
-- luck boosts from chests give no coins; the 30-minute coins boost is left
-- out. Sampled once with a fixed seed, chest pity included.
local expectedCache = nil
function FtueEstimate.expectedEvents(cfg): (number, number)
	if expectedCache ~= nil then
		return expectedCache.mutationFactor, expectedCache.chestCoinsPerV
	end
	math.randomseed(777)
	local rng = {
		NextNumber = function(_self)
			return math.random()
		end,
	}
	local samples, pity = 400000, 0
	local mutationExtra, chestCoins = 0, 0
	for _ = 1, samples do
		local rolled = VoyageEvents.roll(rng, pity, cfg)
		pity = rolled.chestPityNext
		local mutation = cfg.voyage.mutationMultiplier[rolled.outcome]
		if mutation ~= nil then
			mutationExtra += mutation - 1
		elseif cfg.voyage.chestContents[rolled.outcome] ~= nil then
			local content = Chests.open(rolled.outcome, 1, rng, cfg)
			if content.kind == "coins" then
				chestCoins += content.coins
			end
		end
	end
	expectedCache = { mutationFactor = 1 + mutationExtra / samples, chestCoinsPerV = chestCoins / samples }
	return expectedCache.mutationFactor, expectedCache.chestCoinsPerV
end

function FtueEstimate.firstVoyageRevenue(boost: number, cfg): number
	local units = FtueEstimate.boatCargo(1, nil, 0, cfg)
	return (Market.revenueForSale(0, units, cfg.seas[1].baseValue, cfg.market.K) :: number) * boost
end

function FtueEstimate.plankPriceFor(boost: number, cfg): number
	return math.floor(inputs.plankPriceShareOfFirstVoyage * FtueEstimate.firstVoyageRevenue(boost, cfg) + 0.5)
end

export type Options = {
	boost: number,
	plankPrice: number,
	stopAfterGate2: boolean,
	purchases: "greedy" | { string },
	events: "none" | "expected" | "random" | "current",
	seed: number?,
	cfg: any,
}

function FtueEstimate.simulate(opts: Options)
	local cfg = opts.cfg
	local K, decay = cfg.market.K, cfg.market.decayPerMinute
	local mutationFactor, chestCoinsPerV = 1, 0
	if opts.events == "expected" then
		mutationFactor, chestCoinsPerV = FtueEstimate.expectedEvents(cfg)
	end
	local pendingChestCoins = 0
	local scriptedGiven = false
	-- "random": real departure rolls (rolled at return here; same odds).
	local rng = nil
	if opts.events == "random" then
		math.randomseed(opts.seed or 1)
		rng = {
			NextNumber = function(_self)
				return math.random()
			end,
		}
	end
	local chestPity = 0
	local coinsBoostUntil, coinsBoostMultiplier = -1, 1

	local t = 0
	local coins, remainder = 0, 0
	local seaUnlocked = 1
	local cargoLevel, speedLevel = 0, 0
	local boostEnded, boostEndedAt = false, nil
	-- stockValue: units weighted by their mutation multiplier (golden x5,
	-- rainbow x20 sell as that many plain units' worth).
	local S, SAt, stock, stockValue = {}, {}, {}, {}
	for sea = 1, #cfg.seas do
		S[sea], SAt[sea], stock[sea], stockValue[sea] = 0, 0, 0, 0
	end
	local boats = {}
	local function addBoat()
		table.insert(boats, {
			board = nil,
			returnAt = nil,
			voyageSea = 1,
			voyageCargo = 0,
			voyageMultiplier = 1,
			onboard = 0,
			claimAt = nil,
		})
	end
	addBoat()
	local firstSendDone = false
	local saleTimes = {}
	local salesDone = 0
	local boardsBought, inventoryBoards = 0, 0
	local plankAffordableAt, plankBoughtAt = nil, nil
	local gateAffordableAt = nil
	local gate2At, gate3At = nil, nil
	local dockDueAt, dockBuiltAt = nil, nil
	local crabStartAt, chestAt, mergeDueAt, mergedAt = nil, nil, nil, nil
	local purchaseLog = {}
	local listIndex = 1
	local overflowClaims, maxCargo = 0, 0

	local function decayedS(sea: number): number
		S[sea] = Market.decaySupply(S[sea], (t - SAt[sea]) / 60, decay)
		SAt[sea] = t
		return S[sea]
	end

	local function sellAll()
		salesDone += 1
		for sea = 1, #cfg.seas do
			local units = stock[sea]
			if units > 0 then
				local base = cfg.seas[sea].baseValue
				local revenue = Market.revenueForSale(decayedS(sea), units, base, K) :: number
				S[sea] += units
				revenue *= mutationFactor * stockValue[sea] / units
				stock[sea], stockValue[sea] = 0, 0
				if t < coinsBoostUntil then
					revenue *= coinsBoostMultiplier
				end
				if sea == 1 and not boostEnded then
					revenue *= opts.boost
				end
				if sea >= 2 and not boostEnded then
					boostEnded, boostEndedAt = true, t
				end
				local gained
				gained, remainder = Market.applyRevenue(remainder, revenue)
				coins += gained
			end
		end
		local chestGained
		chestGained, remainder = Market.applyRevenue(remainder, pendingChestCoins)
		coins += chestGained
		pendingChestCoins = 0
	end

	local function send(boat)
		local sea = seaUnlocked
		boat.voyageSea = sea
		boat.voyageCargo = FtueEstimate.boatCargo(sea, boat.board, cargoLevel, cfg)
		maxCargo = math.max(maxCargo, boat.voyageCargo)
		boat.returnAt = t + Voyage.duration(cfg.seas[sea].voyageSeconds, speedLevel, cfg.costCurve.timeDecay)
	end

	local function claim(boat)
		local sea = boat.voyageSea
		local free = inputs.warehouseCapacityBySea[seaUnlocked] - stock[sea]
		local moved = math.min(boat.onboard, free)
		if moved < boat.onboard then
			overflowClaims += 1
		end
		stock[sea] += moved
		stockValue[sea] += moved * boat.voyageMultiplier
		boat.onboard -= moved
		-- The first sale is the server's (config.ftue), later ones by hand.
		local firstSale = salesDone == 0 and #saleTimes == 0
		table.insert(saleTimes, t + if firstSale then timing.firstSaleDelaySeconds else timing.sellDelaySeconds)
		boat.claimAt = nil
		if boat.onboard == 0 then
			send(boat)
		end
	end

	local function priceOf(kind: string): number
		if kind == "cargo" then
			return CostCurve.upgradePrice(cargoLevel, seaUnlocked, cfg.costCurve)
		elseif kind == "speed" then
			return CostCurve.upgradePrice(speedLevel, seaUnlocked, cfg.costCurve)
		end
		return opts.plankPrice
	end

	local function boardForBoat2Allowed(): boolean
		return #boats >= 2 and boats[2].board == nil and boardsBought < #boats * inputs.hullSlotsPerBoat
	end

	local function fleetIncome(cl: number, sl: number, boat2Board: string?): number
		local sea = seaUnlocked
		local price = Market.price(decayedS(sea), cfg.seas[sea].baseValue, K)
		local minutes = Voyage.duration(cfg.seas[sea].voyageSeconds, sl, cfg.costCurve.timeDecay) / 60
		local total = 0
		for index, boat in boats do
			local board = if index == 2 then boat2Board else boat.board
			total += FtueEstimate.boatCargo(sea, board, cl, cfg) * price / minutes
		end
		return total
	end

	local function buy(kind: string)
		coins -= priceOf(kind)
		if kind == "cargo" then
			cargoLevel += 1
		elseif kind == "speed" then
			speedLevel += 1
		else
			boats[2].board = "normal"
			boardsBought += 1
		end
		table.insert(purchaseLog, { t = t, kind = kind })
	end

	local function greedyPick(): string?
		local gate = Voyage.gateCost(seaUnlocked + 1, cfg)
		local boat2Board = if boats[2] then boats[2].board else nil
		local income = fleetIncome(cargoLevel, speedLevel, boat2Board)
		local remaining = gate - coins
		local oldTime = remaining / income
		local best, bestGain = nil, 0
		local candidates = { "cargo", "speed" }
		if boardForBoat2Allowed() then
			table.insert(candidates, "board_boat2")
		end
		for _, kind in candidates do
			local cost = priceOf(kind)
			if coins >= cost then
				local after = if kind == "cargo"
					then fleetIncome(cargoLevel + 1, speedLevel, boat2Board)
					elseif kind == "speed" then fleetIncome(cargoLevel, speedLevel + 1, boat2Board)
					else fleetIncome(cargoLevel, speedLevel, "normal")
				local gain = oldTime - (remaining + cost) / after
				if after > income and gain > bestGain then
					best, bestGain = kind, gain
				end
			end
		end
		return best
	end

	while t <= MAX_SECONDS do
		-- Boats: first departure, returns, claims.
		if not firstSendDone and t >= timing.firstSendSeconds then
			send(boats[1])
			firstSendDone = true
		end
		for _, boat in boats do
			if boat.returnAt ~= nil and t >= boat.returnAt then
				boat.onboard = boat.voyageCargo
				boat.returnAt = nil
				local V = boat.voyageCargo * cfg.seas[boat.voyageSea].baseValue
				pendingChestCoins += chestCoinsPerV * V
				-- The game now (config.ftue.quietEvents): no departure events in
				-- the first minutes, one scripted chest on the first unload after
				-- its time.
				local scripted = cfg.ftue.quietEvents.scriptedChest
				if
					opts.events == "current"
					and not scriptedGiven
					and t + timing.claimDelaySeconds >= scripted.afterSeconds
				then
					scriptedGiven = true
					pendingChestCoins += scripted.vMultiple * V
				end
				boat.voyageMultiplier = 1
				if rng ~= nil then
					local rolled = VoyageEvents.roll(rng, chestPity, cfg)
					chestPity = rolled.chestPityNext
					local mutation = cfg.voyage.mutationMultiplier[rolled.outcome]
					if mutation ~= nil then
						boat.voyageMultiplier = mutation
					elseif cfg.voyage.chestContents[rolled.outcome] ~= nil then
						local content = Chests.open(rolled.outcome, V, rng, cfg)
						if content.kind == "coins" then
							pendingChestCoins += content.coins
						elseif content.kind == "coins_boost" then
							coinsBoostUntil = t + content.durationMinutes * 60
							coinsBoostMultiplier = content.multiplier
						end
					end
				end
				boat.claimAt = t + timing.claimDelaySeconds
			end
			if boat.claimAt ~= nil and t >= boat.claimAt then
				claim(boat)
			end
		end

		-- Sales due now; boats still holding cargo claim again afterwards.
		local soldNow = false
		for index = #saleTimes, 1, -1 do
			if saleTimes[index] <= t then
				table.remove(saleTimes, index)
				soldNow = true
			end
		end
		if soldNow then
			sellAll()
			for _, boat in boats do
				if boat.onboard > 0 and boat.claimAt == nil and boat.returnAt == nil then
					boat.claimAt = t + timing.claimDelaySeconds
				end
			end
		end

		local nextGate = seaUnlocked + 1
		local gateCost = Voyage.gateCost(nextGate, cfg)
		local gateAffordable = coins >= gateCost

		if seaUnlocked == 1 then
			if plankBoughtAt == nil then
				if coins >= opts.plankPrice then
					plankAffordableAt = plankAffordableAt or t
					if t >= plankAffordableAt + timing.hintActionSeconds then
						coins -= opts.plankPrice
						boats[1].board = "normal"
						boardsBought += 1
						plankBoughtAt = t
					end
				else
					plankAffordableAt = nil
				end
			end
		else
			if dockBuiltAt == nil and t >= dockDueAt then
				addBoat()
				dockBuiltAt = t
				send(boats[2])
			end
			if dockBuiltAt ~= nil and crabStartAt == nil then
				crabStartAt = math.max(inputs.bossAtSeconds, dockBuiltAt) + timing.hintActionSeconds
				chestAt = crabStartAt + timing.crabFightSeconds
			end
			if chestAt ~= nil and t >= chestAt and mergeDueAt == nil then
				coins += math.floor(
					inputs.crabChestSeaMinutes * Economy.incomePerMinute(inputs.crabChestSea, cfg) + 0.5
				)
				inventoryBoards += inputs.crabChestBoards
				mergeDueAt = t + timing.hintActionSeconds
			end
			if mergeDueAt ~= nil and mergedAt == nil and t >= mergeDueAt then
				if boats[1].board == "normal" and inventoryBoards >= 2 then
					boats[1].board = "gold"
					inventoryBoards -= 2
				end
				mergedAt = t
			end
		end

		-- Gates first; purchases only when the gate is not affordable.
		if gateAffordable then
			gateAffordableAt = gateAffordableAt or t
			if t >= gateAffordableAt + timing.gateActionSeconds then
				coins -= gateCost
				gateAffordableAt = nil
				if nextGate == 2 then
					gate2At = t
					seaUnlocked = 2
					dockDueAt = math.max(t + timing.hintActionSeconds, inputs.dockNotBeforeSeconds)
					if opts.stopAfterGate2 then
						break
					end
				else
					gate3At = t
					break
				end
			end
		else
			gateAffordableAt = nil
			if seaUnlocked == 2 then
				if opts.purchases == "greedy" then
					local kind = greedyPick()
					if kind ~= nil then
						buy(kind)
					end
				else
					local list = opts.purchases :: { string }
					local kind = list[listIndex]
					if kind ~= nil and coins >= priceOf(kind) then
						if kind ~= "board_boat2" or boardForBoat2Allowed() then
							buy(kind)
							listIndex += 1
						end
					end
				end
			end
		end

		t += DT
	end

	return {
		gate2At = gate2At,
		gate3At = gate3At,
		plankBoughtAt = plankBoughtAt,
		dockBuiltAt = dockBuiltAt,
		chestAt = chestAt,
		mergedAt = mergedAt,
		boostEndedAt = boostEndedAt,
		purchases = purchaseLog,
		cargoLevel = cargoLevel,
		speedLevel = speedLevel,
		overflowClaims = overflowClaims,
		maxCargo = maxCargo,
	}
end

-- Smallest boost (step 0.01) whose gate-2 time is closest to 3:00.
function FtueEstimate.fitBoost(cfg, events: "none" | "expected" | "random" | "current"): (number, number)
	local bestBoost, bestTime, bestError = nil, nil, math.huge
	for step = 100, 800 do
		local boost = step / 100
		local result = FtueEstimate.simulate({
			boost = boost,
			plankPrice = FtueEstimate.plankPriceFor(boost, cfg),
			stopAfterGate2 = true,
			purchases = {},
			events = events,
			cfg = cfg,
		})
		if result.gate2At ~= nil then
			local err = math.abs(result.gate2At - GATE2_TARGET)
			if err < bestError - 1e-9 then
				bestBoost, bestTime, bestError = boost, result.gate2At, err
			end
		end
	end
	return bestBoost :: number, bestTime :: number
end

local function clock(seconds: number?): string
	if seconds == nil then
		return "never"
	end
	return string.format("%d:%04.1f", seconds // 60, seconds % 60)
end

local function listText(purchases): string
	local parts = {}
	for _, entry in purchases do
		table.insert(parts, if type(entry) == "table" then `{entry.kind} @{clock(entry.t)}` else entry)
	end
	return if #parts == 0 then "(empty)" else table.concat(parts, " -> ")
end

local SEEDS = 300

local function percentile(sorted: { number }, p: number): number
	return sorted[math.clamp(math.ceil(p * #sorted), 1, #sorted)]
end

-- Sorted gate-2 and gate-3 times (seconds; never reached = math.huge) over
-- `seeds` runs with real departure rolls.
function FtueEstimate.seededGates(
	cfg,
	boost: number,
	plankPrice: number,
	purchases: { string },
	stopAfterGate2: boolean,
	seeds: number
): ({ number }, { number })
	local gate2, gate3 = {}, {}
	for seed = 1, seeds do
		local result = FtueEstimate.simulate({
			boost = boost,
			plankPrice = plankPrice,
			stopAfterGate2 = stopAfterGate2,
			purchases = purchases,
			events = "random",
			seed = seed,
			cfg = cfg,
		})
		table.insert(gate2, result.gate2At or math.huge)
		table.insert(gate3, result.gate3At or math.huge)
	end
	table.sort(gate2)
	table.sort(gate3)
	return gate2, gate3
end

-- Boost whose MEDIAN gate-2 time over the seeds is closest to 3:00: a
-- coarse scan, then a fine one around the best coarse value.
function FtueEstimate.fitBoostSeeded(cfg, seeds: number): number
	local function medianGate2(boost: number): number
		local gate2 = FtueEstimate.seededGates(cfg, boost, FtueEstimate.plankPriceFor(boost, cfg), {}, true, seeds)
		return percentile(gate2, 0.5)
	end
	local best, bestError = 1, math.huge
	for step = 20, 70 do
		local boost = step / 10
		local err = math.abs(medianGate2(boost) - GATE2_TARGET)
		if err < bestError - 1e-9 then
			best, bestError = boost, err
		end
	end
	local coarse = best
	for step = -10, 10 do
		local boost = math.floor((coarse + step / 100) * 100 + 0.5) / 100
		local err = math.abs(medianGate2(boost) - GATE2_TARGET)
		if err < bestError - 1e-9 then
			best, bestError = boost, err
		end
	end
	return best
end

local function deterministic(cfg, events: "none" | "expected" | "current", purchases: "greedy" | { string })
	local boost, gate2Time = FtueEstimate.fitBoost(cfg, events)
	local plankPrice = FtueEstimate.plankPriceFor(boost, cfg)
	local result = FtueEstimate.simulate({
		boost = boost,
		plankPrice = plankPrice,
		stopAfterGate2 = false,
		purchases = purchases,
		events = events,
		cfg = cfg,
	})
	return { boost = boost, gate2Time = gate2Time, plankPrice = plankPrice, result = result }
end

function FtueEstimate.run()
	local cfg = config
	local frozen = FtuePolicy.sea2Purchases

	-- Checked: the game now (config.ftue.quietEvents: deterministic income
	-- in the first minutes, one scripted chest). The list is derived here by
	-- the SPEC_SYSTEMS §1 rule and must equal the frozen one.
	local derivation = deterministic(cfg, "current", "greedy")
	local current = deterministic(cfg, "current", frozen)
	local derivedKinds = {}
	for _, entry in derivation.result.purchases do
		table.insert(derivedKinds, entry.kind)
	end
	local drift = #frozen ~= #derivedKinds
	for index, kind in derivedKinds do
		drift = drift or frozen[index] ~= kind
	end

	-- Context: before the owner's decision, every departure rolled its event.
	local expectedRun = deterministic(cfg, "expected", frozen)
	local bound = deterministic(cfg, "none", frozen)
	local seededBoost = FtueEstimate.fitBoostSeeded(cfg, SEEDS)
	local gate2, gate3 =
		FtueEstimate.seededGates(cfg, seededBoost, FtueEstimate.plankPriceFor(seededBoost, cfg), frozen, false, SEEDS)

	local replay = current.result
	local boostOk = current.boost < inputs.ftueBoostCeiling
	local gate2Ok = math.abs(current.gate2Time - GATE2_TARGET) <= GATE2_TOLERANCE
	local gate3Ok = replay.gate3At ~= nil and math.abs(replay.gate3At - GATE3_TARGET) <= GATE3_TOLERANCE
	local passed = boostOk and gate2Ok and gate3Ok and not drift
	local mutationFactor, chestCoinsPerV = FtueEstimate.expectedEvents(cfg)

	local function verdict(ok: boolean): string
		return if ok then "PASS" else "FAIL"
	end
	local function spread(sorted: { number }): string
		return `{clock(percentile(sorted, 0.1))} .. {clock(percentile(sorted, 0.9))}`
	end

	local lines = {
		"## Early FTUE window estimate (stage 2)",
		"",
		"Scripted first-minutes player on the calibrated r and c0, buying by",
		"`tools/sim/FtuePolicy.luau`; a simplified model of the stage 2 rules",
		string.format(
			"(cargo fixed at departure, warehouse %d in sea 1 and %d from gate 2,",
			inputs.warehouseCapacityBySea[1],
			inputs.warehouseCapacityBySea[2]
		),
		"sale after the conveyor). The",
		"scenario simulation (reports/stage2_ftue.md) repeats it on the game's own",
		"modules. Checked column: the game now -- no departure events in the first",
		"ten minutes and one scripted chest (config.ftue.quietEvents). The other",
		"columns are the design before the owner's decision, when every departure",
		`rolled its event: {SEEDS} seeds with real rolls (boost fitted on the median),`,
		string.format(
			"events at expected value (revenue x%.3f, chest coins %.3f V per voyage), and",
			mutationFactor,
			chestCoinsPerV
		),
		"no events at all.",
		"",
		string.format(
			"Inputs: r = %s units/min per ship, c0 = %s, board +%d%% cargo, board price = round(%.1f x first voyage revenue).",
			tostring(cfg.economy.shipUnitsPerMinute),
			tostring(cfg.costCurve.c0),
			math.floor(inputs.plankCargoBonus * 100 + 0.5),
			inputs.plankPriceShareOfFirstVoyage
		),
		string.format(
			"Timing: first send %ss, claim %ss after return, first sale %ss after claim (the server's), later sales %ss after claim, hint -> action %ss, gate %ss, crab fight %ss; dock 2 not before %s, crab not before %s.",
			tostring(timing.firstSendSeconds),
			tostring(timing.claimDelaySeconds),
			tostring(timing.firstSaleDelaySeconds),
			tostring(timing.sellDelaySeconds),
			tostring(timing.hintActionSeconds),
			tostring(timing.gateActionSeconds),
			tostring(timing.crabFightSeconds),
			clock(inputs.dockNotBeforeSeconds),
			clock(inputs.bossAtSeconds)
		),
		"",
		"| | The game now (checked) | Before: seeds median | Before: seeds p10 .. p90 | Before: expected value | No events | Target | OK |",
		"| --- | --- | --- | --- | --- | --- | --- | --- |",
		string.format(
			"| ftueBoost | %.2f | %.2f | -- | %.2f | %.2f | < %d | %s |",
			current.boost,
			seededBoost,
			expectedRun.boost,
			bound.boost,
			inputs.ftueBoostCeiling,
			verdict(boostOk)
		),
		string.format(
			"| Board price | %d | %d | -- | %d | %d | ~0.9 x first voyage | info |",
			current.plankPrice,
			FtueEstimate.plankPriceFor(seededBoost, cfg),
			expectedRun.plankPrice,
			bound.plankPrice
		),
		string.format(
			"| Gate 2 | %s | %s | %s | %s | %s | 3:00 +/- %ds | %s |",
			clock(current.gate2Time),
			clock(percentile(gate2, 0.5)),
			spread(gate2),
			clock(expectedRun.gate2Time),
			clock(bound.gate2Time),
			GATE2_TOLERANCE,
			verdict(gate2Ok)
		),
		string.format(
			"| Gate 3 | %s | %s | %s | %s | %s | 9:00 +/- %ds | %s |",
			clock(replay.gate3At),
			clock(percentile(gate3, 0.5)),
			spread(gate3),
			clock(expectedRun.result.gate3At),
			clock(bound.result.gate3At),
			GATE3_TOLERANCE,
			verdict(gate3Ok)
		),
		string.format(
			"| Frozen list = re-derived (the game now) | %s | -- | -- | -- | -- | identical | %s |",
			if drift then "differs" else "identical",
			verdict(not drift)
		),
		"",
		string.format(
			"First voyage: %d fish, %.1f coins with the checked boost.",
			FtueEstimate.boatCargo(1, nil, 0, cfg),
			FtueEstimate.firstVoyageRevenue(current.boost, cfg)
		),
		string.format(
			"Timeline (the game now): board %s, gate 2 %s, dock 2 %s, crab chest %s, merge %s, boost ends %s, gate 3 %s; levels at gate 3: cargo %d, speed %d.",
			clock(replay.plankBoughtAt),
			clock(replay.gate2At),
			clock(replay.dockBuiltAt),
			clock(replay.chestAt),
			clock(replay.mergedAt),
			clock(replay.boostEndedAt),
			clock(replay.gate3At),
			replay.cargoLevel,
			replay.speedLevel
		),
		string.format(
			"Largest single voyage: %d units (warehouse %d in sea 1, %d from gate 2); claims that overflowed: %d.",
			replay.maxCargo,
			inputs.warehouseCapacityBySea[1],
			inputs.warehouseCapacityBySea[2],
			replay.overflowClaims
		),
		"",
		`Sea-2 purchase list, frozen: {listText(frozen)}`,
		"",
		`Re-derived (the game now): {listText(derivation.result.purchases)}`,
		"",
		`Early FTUE estimate: {verdict(passed)}`,
		"",
	}

	return { markdown = table.concat(lines, "\n"), passed = passed }
end

local result = FtueEstimate.run()
print(result.markdown)

return {
	run = function()
		return result
	end,
	module = FtueEstimate,
}
