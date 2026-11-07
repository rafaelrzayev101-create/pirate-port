-- Core of the SPEC_SYSTEMS §1 reference player, shared by ReferencePlayer
-- (the report), the r/c0 calibration and the early FTUE estimate. No
-- report rendering here.
--
-- The player never pauses, claims voyages immediately, sells cargo at the
-- live market price, and buys an upgrade only when it makes the next gate
-- arrive sooner ((G-coins+c)/(income+d) < (G-coins)/income, SPEC_SYSTEMS
-- §1), picking whichever affordable upgrade saves the most time.
--
-- Fleet (SPEC_SYSTEMS §1): one ship in sea 1, two from sea 2 on, the second
-- offset by half a voyage. The fleet is the SUM of its ships: each ship
-- carries its own full cargo, r units/min at level 0 (r =
-- config.economy.shipUnitsPerMinute). Modeled as one departure every
-- voyageDuration/shipCount seconds, each delivering one full ship's cargo.
--
-- Cargo level: the GAME_DESIGN §13 "x2 every 25 levels" shape, smoothed
-- (CostCurve.smoothMilestoneMultiplier) -- each level gives x2^(1/25).
-- Speed level: CostCurve.time. Levels belong to the ship class and apply
-- to every ship of it. No egg purchases: item values are stage 3 content.
-- Chest coins and the gold-chest "coins x2 for 30 min" boost feed into
-- income; luck boosts have no modeled effect (no eggs opened).

local CostCurve = require("../../src/shared/logic/CostCurve")
local Market = require("../../src/shared/logic/Market")
local Voyage = require("../../src/shared/logic/Voyage")
local VoyageEvents = require("../../src/shared/logic/VoyageEvents")
local Chests = require("../../src/shared/logic/Chests")
local Economy = require("../../src/shared/logic/Economy")
local ReferenceEconomy = require("./ReferenceEconomy")

local ReferenceModel = {}

export type CostFn = (level: number, seaIndex: number) -> number

export type Options = {
	costFn: CostFn,
	resetLevelsPerSea: boolean,
	canPurchase: boolean,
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
	-- Spread over the trials (the mean is measuredMinutes).
	medianMinutes: number,
	p10Minutes: number,
	p90Minutes: number,
	medianDelta: number,
}

function ReferenceModel.makeRng(seed: number)
	math.randomseed(seed)
	return {
		NextNumber = function(_self)
			return math.random()
		end,
	}
end

local function isChestOutcome(outcome: string): boolean
	return outcome == "wooden_chest"
		or outcome == "silver_chest"
		or outcome == "gold_chest"
		or outcome == "cursed_chest"
end

-- One ship's cargo for one voyage in this sea at this cargo level.
function ReferenceModel.shipCargo(seaIndex: number, cargoLevel: number, cfg): number
	local r = cfg.economy.shipUnitsPerMinute
	local costCurve = cfg.costCurve
	return r
		* cfg.seas[seaIndex].voyageSeconds
		/ 60
		* CostCurve.smoothMilestoneMultiplier(cargoLevel, costCurve.milestoneInterval, costCurve.milestoneFactor)
end

-- Simulates one sea. Returns the updated levels/chest pity to carry on.
local function simulateSea(
	seaIndex: number,
	cargoLevelIn: number,
	speedLevelIn: number,
	chestPityIn: number,
	opts: Options,
	rng
)
	local cfg = opts.cfg
	local sea = cfg.seas[seaIndex]
	local baseValue = sea.baseValue
	local baseVoyageSeconds = sea.voyageSeconds
	local gateCost = Voyage.gateCost(seaIndex + 1, cfg)
	local K = cfg.market.K
	local shipCount = ReferenceEconomy.shipsForSea(seaIndex)

	local cargoLevel, speedLevel = cargoLevelIn, speedLevelIn
	local chestPity = chestPityIn
	local coins, S = 0, 0
	local elapsedSeconds = 0
	local cargoUnitsTotal = 0
	local chestValueTotal, incomeValueTotal = 0, 0
	local coinsBoostUntil, coinsBoostMultiplier = 0, 1

	local function departureCargo(level: number): number
		return ReferenceModel.shipCargo(seaIndex, level, cfg)
	end
	-- One departure every voyageDuration/shipCount seconds.
	local function tickSeconds(level: number): number
		return CostCurve.time(baseVoyageSeconds, level, cfg.costCurve.timeDecay) / shipCount
	end
	local function incomePerMinute(cargoLvl: number, speedLvl: number): number
		local price = Market.price(S, baseValue, K)
		return departureCargo(cargoLvl) * price / (tickSeconds(speedLvl) / 60)
	end

	while coins < gateCost do
		if opts.canPurchase then
			local income = incomePerMinute(cargoLevel, speedLevel)
			local remaining = gateCost - coins
			local oldTime = remaining / income

			local best = nil :: { kind: string, cost: number, gain: number }?
			local cargoCost = opts.costFn(cargoLevel, seaIndex)
			if coins >= cargoCost then
				local dIncome = incomePerMinute(cargoLevel + 1, speedLevel) - income
				if dIncome > 0 then
					local gain = oldTime - (remaining + cargoCost) / (income + dIncome)
					if gain > 0 and (best == nil or gain > best.gain) then
						best = { kind = "cargo", cost = cargoCost, gain = gain }
					end
				end
			end
			local speedCost = opts.costFn(speedLevel, seaIndex)
			if coins >= speedCost then
				local dIncome = incomePerMinute(cargoLevel, speedLevel + 1) - income
				if dIncome > 0 then
					local gain = oldTime - (remaining + speedCost) / (income + dIncome)
					if gain > 0 and (best == nil or gain > best.gain) then
						best = { kind = "speed", cost = speedCost, gain = gain }
					end
				end
			end

			if best ~= nil then
				coins -= best.cost
				if best.kind == "cargo" then
					cargoLevel += 1
				else
					speedLevel += 1
				end
				continue
			end
		end

		-- No beneficial purchase (or purchases are disabled): next departure.
		local duration = tickSeconds(speedLevel)
		elapsedSeconds += duration

		local cargo = math.floor(departureCargo(cargoLevel))
		cargoUnitsTotal += cargo

		-- Sell in per-minute chunks (decay is specified per minute,
		-- SPEC_SYSTEMS §7) rather than one lump: a single large sale can be
		-- a big fraction of K and crash the price in a way continuous
		-- selling never would.
		local minutes = math.max(1, math.floor(duration / 60 + 0.5))
		local baseChunk = math.floor(cargo / minutes)
		local chunkRemainder = cargo - baseChunk * minutes
		local revenue = 0
		for chunkIndex = 1, minutes do
			S = Market.decaySupply(S, 1, cfg.market.decayPerMinute)
			local qty = baseChunk + (if chunkIndex <= chunkRemainder then 1 else 0)
			if qty > 0 then
				local chunkRevenue, newS = Market.sell(S, qty, baseValue, K)
				revenue += chunkRevenue
				S = newS
			end
		end

		local eventResult = VoyageEvents.roll(rng, chestPity, cfg)
		chestPity = eventResult.chestPityNext

		local mutation = cfg.voyage.mutationMultiplier[eventResult.outcome]
		if mutation ~= nil then
			revenue *= mutation
		end
		if elapsedSeconds < coinsBoostUntil then
			revenue *= coinsBoostMultiplier
		end

		local chestValue = 0
		if isChestOutcome(eventResult.outcome) then
			local V = cargo * baseValue
			local content = Chests.open(eventResult.outcome, V, rng, cfg)
			if content.kind == "coins" then
				chestValue = content.coins
			elseif content.kind == "egg" then
				chestValue = (content.count or 1) * Economy.eggPrice(seaIndex, content.tier, cfg)
			elseif content.kind == "item" then
				chestValue = Economy.sellValue(content.minRarity, "normal", seaIndex, cfg)
			elseif content.kind == "coins_boost" then
				coinsBoostUntil = elapsedSeconds + content.durationMinutes * 60
				coinsBoostMultiplier = content.multiplier
			end
		end

		coins += revenue + chestValue
		incomeValueTotal += revenue + chestValue
		chestValueTotal += chestValue
	end

	return {
		elapsedSeconds = elapsedSeconds,
		chestShare = if incomeValueTotal > 0 then chestValueTotal / incomeValueTotal else 0,
		cargoLevel = cargoLevel,
		speedLevel = speedLevel,
		chestPity = chestPity,
		unitsPerMinute = if elapsedSeconds > 0 then cargoUnitsTotal / (elapsedSeconds / 60) else 0,
	}
end

local function runTrajectory(opts: Options, rng)
	local chestPity = 0
	local cargoLevel, speedLevel = 0, 0
	local cumulativeSeconds = 0
	local cumulativeToSea7 = nil
	local rows = {}

	for seaIndex = 1, opts.lastSea do
		local inCargo = if opts.resetLevelsPerSea then 0 else cargoLevel
		local inSpeed = if opts.resetLevelsPerSea then 0 else speedLevel
		local result = simulateSea(seaIndex, inCargo, inSpeed, chestPity, opts, rng)

		chestPity = result.chestPity
		cargoLevel, speedLevel = result.cargoLevel, result.speedLevel
		cumulativeSeconds += result.elapsedSeconds

		table.insert(rows, {
			seaIndex = seaIndex,
			measuredMinutes = result.elapsedSeconds / 60,
			cargoLevel = result.cargoLevel,
			speedLevel = result.speedLevel,
			unitsPerMinute = result.unitsPerMinute,
			chestShare = result.chestShare,
		})

		if seaIndex == 6 then
			cumulativeToSea7 = cumulativeSeconds / 60
		end
	end

	return { rows = rows, cumulativeToSea7 = cumulativeToSea7 }
end

local function percentile(sorted: { number }, p: number): number
	if #sorted == 0 then
		return 0
	end
	local index = math.clamp(math.floor(p * (#sorted - 1) + 0.5) + 1, 1, #sorted)
	return sorted[index]
end

export type Spread = { median: number, p10: number, p90: number }

local function spreadOf(values: { number }): Spread
	local sorted = table.clone(values)
	table.sort(sorted)
	return { median = percentile(sorted, 0.5), p10 = percentile(sorted, 0.1), p90 = percentile(sorted, 0.9) }
end

-- Over opts.trials independent trajectories: the mean (a single seed is
-- dominated by chest-luck noise, especially in cheap early seas) and the
-- median and p10-p90 of the time to each gate and to sea 7.
function ReferenceModel.run(opts: Options): { rows: { Row }, cumulativeToSea7: number?, cumulativeSpread: Spread? }
	local sums = {}
	local perSea: { [number]: { number } } = {}
	local cumulative: { number } = {}
	local cumulativeToSea7Sum = 0

	for trial = 1, opts.trials do
		local rng = ReferenceModel.makeRng(opts.seedBase + trial)
		local trajectory = runTrajectory(opts, rng)
		for _, row in trajectory.rows do
			local sum = sums[row.seaIndex]
			if sum == nil then
				sum = { measuredMinutes = 0, cargoLevel = 0, speedLevel = 0, unitsPerMinute = 0, chestShare = 0 }
				sums[row.seaIndex] = sum
			end
			sum.measuredMinutes += row.measuredMinutes
			perSea[row.seaIndex] = perSea[row.seaIndex] or {}
			table.insert(perSea[row.seaIndex], row.measuredMinutes)
			sum.cargoLevel += row.cargoLevel
			sum.speedLevel += row.speedLevel
			sum.unitsPerMinute += row.unitsPerMinute
			sum.chestShare += row.chestShare
		end
		cumulativeToSea7Sum += trajectory.cumulativeToSea7 or 0
		if opts.lastSea >= 6 then
			assert(trajectory.cumulativeToSea7 ~= nil, "every trajectory reaching sea 7 has a time to it")
			table.insert(cumulative, trajectory.cumulativeToSea7)
		end
	end

	local rows = {}
	for seaIndex = 1, opts.lastSea do
		local sum = sums[seaIndex]
		local targetMinutes = opts.cfg.seas[seaIndex + 1].gateTimeMinutesRef
		local measuredMinutes = sum.measuredMinutes / opts.trials
		local spread = spreadOf(perSea[seaIndex])
		table.insert(rows, {
			medianMinutes = spread.median,
			p10Minutes = spread.p10,
			p90Minutes = spread.p90,
			medianDelta = (spread.median - targetMinutes) / targetMinutes,
			seaIndex = seaIndex,
			targetMinutes = targetMinutes,
			measuredMinutes = measuredMinutes,
			delta = (measuredMinutes - targetMinutes) / targetMinutes,
			cargoLevel = sum.cargoLevel / opts.trials,
			speedLevel = sum.speedLevel / opts.trials,
			unitsPerMinute = sum.unitsPerMinute / opts.trials,
			chestShare = sum.chestShare / opts.trials,
		})
	end

	return {
		rows = rows,
		cumulativeToSea7 = if opts.lastSea >= 6 then cumulativeToSea7Sum / opts.trials else nil,
		cumulativeSpread = if opts.lastSea >= 6 then spreadOf(cumulative) else nil,
	}
end

return ReferenceModel
