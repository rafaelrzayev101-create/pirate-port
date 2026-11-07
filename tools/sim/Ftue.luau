-- SPEC_SYSTEMS §11 sim 9: the first-minutes scenario on the game's own
-- logic modules (Ships, Warehouse, Shipyard, EggShop, Items, Gates, Boss,
-- Rewards, FtueEvents), played by the scripted player of FtuePolicy (the
-- same frozen sea-2 purchase list the early estimate derived). Writes
-- reports/stage2_ftue.md.
--
-- Designs:
--   current  the game: no departure events before 10:00, the scripted
--            chest after 7:30 (config.ftue.quietEvents);
--   random   before the owner's decision: every departure rolls its event;
--   none     no departure events at all and no scripted chest.
-- Options: worstEggs (every egg gives its worst find), players (several
-- newcomers sharing one market), extraDelay (seconds the player adds to
-- every claim, send and sale).
--
-- Tuning (owner's order: the spread first, then the median): ftueBoost
-- is the smallest value putting gate 2 closest to 3:00, the board price is
-- round(0.9 x the first voyage's revenue) at that boost, and the scripted
-- chest's vMultiple is the smallest putting gate 3 closest to 9:00. The
-- report shows them and checks that config holds them.

local fs = require("@lune/fs")
local process = require("@lune/process")

local ProfileSchema = require("../../src/shared/logic/ProfileSchema")
local Ships = require("../../src/shared/logic/Ships")
local Warehouse = require("../../src/shared/logic/Warehouse")
local Shipyard = require("../../src/shared/logic/Shipyard")
local EggShop = require("../../src/shared/logic/EggShop")
local Items = require("../../src/shared/logic/Items")
local Gates = require("../../src/shared/logic/Gates")
local Boss = require("../../src/shared/logic/Boss")
local Rewards = require("../../src/shared/logic/Rewards")
local FtueEvents = require("../../src/shared/logic/FtueEvents")
local Market = require("../../src/shared/logic/Market")
local config = require("../../src/shared/data/config")
local items = require("../../src/shared/data/items")
local eggs = require("../../src/shared/data/eggs")
local FtuePolicy = require("./FtuePolicy")

local Ftue = {}

local DT = 0.25
local MAX_SECONDS = 20 * 60
local SEEDS = 300
local T0 = 1_800_000_000
local GATE2_TARGET, GATE2_TOLERANCE = 180, 20
local GATE3_TARGET, GATE3_TOLERANCE = 540, 30

local timing = FtuePolicy.timing

export type Options = {
	seed: number,
	design: "current" | "random" | "none",
	players: number?,
	worstEggs: boolean?,
	extraDelay: number?,
	boost: number?,
	boardPrice: number?,
	vMultiple: number?,
}

local function makeRng(seed: number)
	-- A small LCG per player, so players on one server don't share draws.
	local state = (seed * 2654435761) % 4294967296
	return {
		NextNumber = function(_self)
			state = (1664525 * state + 1013904223) % 4294967296
			return state / 4294967296
		end,
	}
end

-- Rarity rolls at their lowest and picks on the first item: every egg's
-- worst find.
local function worstEggs(inner)
	return {
		NextNumber = function(_self)
			local _ = inner:NextNumber()
			return 0
		end,
	}
end

local function percentile(sorted: { number }, p: number): number
	return sorted[math.clamp(math.ceil(p * #sorted), 1, #sorted)]
end

local function clock(seconds: number?): string
	if seconds == nil or seconds == math.huge then
		return "never"
	end
	return string.format("%d:%04.1f", seconds // 60, seconds % 60)
end

local function cfgFor(opts: Options)
	local cfg = table.clone(config)
	cfg.ftue = table.clone(config.ftue)
	cfg.ftue.boost = opts.boost or config.ftue.boost
	cfg.ftue.quietEvents = table.clone(config.ftue.quietEvents)
	cfg.ftue.quietEvents.scriptedChest = table.clone(config.ftue.quietEvents.scriptedChest)
	cfg.ftue.quietEvents.scriptedChest.vMultiple = opts.vMultiple or config.ftue.quietEvents.scriptedChest.vMultiple
	cfg.shipyard = {
		goods = {
			plank_pine = { itemId = "plank_pine", price = opts.boardPrice or config.shipyard.goods.plank_pine.price },
		},
	}
	return cfg
end

-- One server: `players` scripted newcomers from 0:00, one shared market.
function Ftue.simulate(opts: Options)
	local cfg = cfgFor(opts)
	local delay = opts.extraDelay or 0
	local market = {}

	local function supply(resourceId: string, t: number): number
		local entry = market[resourceId]
		if entry == nil then
			return 0
		end
		return Market.decaySupply(entry.S, (t - entry.at) / 60, cfg.market.decayPerMinute)
	end

	local players = {}
	for index = 1, opts.players or 1 do
		local rng = makeRng(opts.seed * 7 + index)
		table.insert(players, {
			data = ProfileSchema.template(),
			rng = rng,
			eggRng = if opts.worstEggs then worstEggs(rng) else rng,
			sales = {},
			claimAt = {},
			sendAt = {},
			listIndex = 1,
			marks = {},
		})
	end

	local function departureEvent(player): string?
		if opts.design == "none" then
			return "nothing"
		elseif opts.design == "random" then
			return nil
		end
		return FtueEvents.forcedDeparture(player.data, cfg)
	end

	local function grant(player, reward, t: number)
		return Rewards.grant(player.data, reward, {
			rng = player.eggRng,
			cfg = cfg,
			eggs = eggs,
			items = items,
			now = T0 + t,
			seaId = player.data.seaUnlocked,
		})
	end

	local function claim(player, shipId: string, t: number)
		local data = player.data
		local ok, result = Ships.claim(data, shipId, T0 + t, cfg)
		if not ok then
			return
		end
		if result.firstUnload then
			local V = (result.moved + result.remaining) * cfg.seas[result.seaId].baseValue
			if opts.design == "current" then
				local chestId, scripted = FtueEvents.scriptedChest(data, V, cfg)
				if chestId ~= nil then
					grant(player, scripted, t)
					player.marks.scriptedChestAt = t
				end
			end
			if cfg.voyage.chestContents[result.event] ~= nil then
				grant(player, Rewards.fromChest(result.event, V, player.rng, cfg), t)
			end
		end
		table.insert(player.sales, t + timing.sellDelaySeconds + delay)
	end

	local function sellAll(player, t: number)
		for _, sea in cfg.seas do
			if Warehouse.stock(player.data, sea.resourceId) > 0 then
				local S = supply(sea.resourceId, t)
				local ok, result = Warehouse.sell(player.data, S, sea.resourceId, "all", T0 + t, cfg)
				if ok then
					market[sea.resourceId] = { S = result.newS, at = t }
				end
			end
		end
	end

	-- True once `condition` has held for `wait` seconds.
	local function held(player, key: string, condition: boolean, t: number, wait: number): boolean
		if not condition then
			player.marks[key] = nil
			return false
		end
		local since = player.marks[key]
		if since == nil then
			player.marks[key] = t
			return wait <= 0
		end
		return t >= since + wait
	end

	local function act(player, t: number)
		local data = player.data
		local marks = player.marks
		-- The server's clock is os.time(): whole seconds.
		local now = T0 + math.floor(t)
		data.stats.playSeconds = t

		-- Server timers.
		if data.rewards.free_egg == nil and t >= cfg.ftue.freeEggAtSeconds then
			data.rewards.free_egg = "ready"
		end
		if Gates.dock2Status(data, cfg) == "ready" then
			Gates.completeDock2(data, cfg)
			marks.dockAt = t
			player.sendAt.ship_2 = t + delay
		end
		if Boss.status(data, "old_crab") == "locked" and Boss.shouldOpen(data, cfg.bosses.old_crab) then
			data.bosses.old_crab = "available"
			marks.crabOpenAt = t
		end

		-- Boats: claim on return, send again, sell after the conveyor.
		if marks.started == nil and t >= timing.firstSendSeconds + delay then
			marks.started = t
			player.sendAt.ship_1 = t
		end
		for shipId, ship in data.ships do
			local state = Ships.state(ship, now)
			if state == "Ready" and player.claimAt[shipId] == nil then
				player.claimAt[shipId] = t + timing.claimDelaySeconds + delay
			end
			local claimAt = player.claimAt[shipId]
			if claimAt ~= nil and t >= claimAt then
				player.claimAt[shipId] = nil
				claim(player, shipId, t)
				if Ships.state(ship, now) == "Idle" then
					player.sendAt[shipId] = t + delay
				end
			end
			local sendAt = player.sendAt[shipId]
			if sendAt ~= nil and t >= sendAt and Ships.state(ship, now) == "Idle" then
				player.sendAt[shipId] = nil
				Ships.send(data, shipId, now, player.rng, cfg, items, departureEvent(player))
			end
		end
		local due = false
		for index = #player.sales, 1, -1 do
			if player.sales[index] <= t then
				table.remove(player.sales, index)
				due = true
			end
		end
		if due then
			sellAll(player, t)
			-- Cargo that didn't fit waits on board until this sale.
			for shipId, ship in data.ships do
				if Ships.state(ship, now) == "Ready" and player.claimAt[shipId] == nil then
					player.claimAt[shipId] = t + timing.claimDelaySeconds + delay
				end
			end
		end

		-- The script.
		local boardPrice = cfg.shipyard.goods.plank_pine.price
		if marks.boardAt == nil and data.seaUnlocked == 1 then
			if held(player, "boardWait", data.coins >= boardPrice, t, timing.hintActionSeconds) then
				if Shipyard.buyGoods(data, "plank_pine", cfg, items) then
					marks.boardAt = t
				end
			end
		end
		if
			marks.freeEggAt == nil
			and held(player, "eggWait", data.rewards.free_egg == "ready", t, timing.hintActionSeconds)
		then
			data.rewards.free_egg = "claimed"
			local free = cfg.ftue.freeEgg
			marks.freeItem = EggShop.openForced(data, free.eggId, free.rarity, player.eggRng, eggs).itemId
			marks.freeEggAt = t
		end
		if marks.freeEggAt ~= nil and marks.equippedAt == nil and t >= marks.freeEggAt + timing.hintActionSeconds then
			local shipId, slotId = Items.bestSlot(data, marks.freeItem, "normal", cfg, items)
			if shipId ~= nil then
				Items.equip(data, shipId, slotId :: string, marks.freeItem, "normal", cfg, items)
			end
			marks.equippedAt = t
		end
		if data.bosses.old_crab == "available" and t >= marks.crabOpenAt + timing.hintActionSeconds then
			local ok, result = Boss.fight(data, "old_crab", cfg, items)
			if ok then
				marks.fightAt = t
				marks.fleetPower = result.power
				marks.pendingChest = result.reward
			end
		end
		if marks.pendingChest ~= nil and t >= marks.fightAt + timing.crabFightSeconds then
			grant(player, marks.pendingChest, t)
			marks.pendingChest = nil
			marks.crabChestAt = t
		end
		if marks.crabChestAt ~= nil and marks.mergedAt == nil and t >= marks.crabChestAt + timing.hintActionSeconds then
			Items.merge(data, "plank_pine", "normal", cfg, items)
			marks.mergedAt = t
		end

		-- Gates first; the frozen sea-2 list otherwise.
		local nextSea = data.seaUnlocked + 1
		local gate = cfg.seas[nextSea]
		local affordable = gate ~= nil and gate.gateCostToEnter ~= nil and data.coins >= gate.gateCostToEnter
		if held(player, "gateWait", affordable, t, timing.gateActionSeconds) then
			if Gates.unlock(data, nextSea, cfg) then
				marks[`gate{nextSea}At`] = t
				marks.gateWait = nil
			end
		elseif not affordable and data.seaUnlocked == 2 then
			local kind = FtuePolicy.sea2Purchases[player.listIndex]
			if kind == "board_boat2" then
				if data.ships.ship_2 ~= nil and Shipyard.buyGoods(data, "plank_pine", cfg, items) then
					player.listIndex += 1
				end
			elseif kind ~= nil and Shipyard.upgrade(data, "ship_1", kind, cfg) then
				player.listIndex += 1
			end
		end
	end

	local t = 0
	while t <= MAX_SECONDS do
		local running = false
		for _, player in players do
			if player.marks.gate3At == nil then
				act(player, t)
				running = true
			end
		end
		if not running then
			break
		end
		t += DT
	end

	local results = {}
	for _, player in players do
		table.insert(results, {
			marks = player.marks,
			gate2At = player.marks.gate2At or math.huge,
			gate3At = player.marks.gate3At or math.huge,
		})
	end
	return results
end

-- Sorted gate times and crab facts over `seeds` servers (every player on
-- a server counts).
function Ftue.distribution(opts: Options, seeds: number)
	local out = { gate2 = {}, gate3 = {}, powers = {}, fights = {}, chests = {} }
	for seed = 1, seeds do
		local run = table.clone(opts)
		run.seed = seed
		for _, result in Ftue.simulate(run) do
			table.insert(out.gate2, result.gate2At)
			table.insert(out.gate3, result.gate3At)
			if result.marks.fleetPower ~= nil then
				table.insert(out.powers, result.marks.fleetPower)
				table.insert(out.fights, result.marks.fightAt)
			end
			if result.marks.scriptedChestAt ~= nil then
				table.insert(out.chests, result.marks.scriptedChestAt)
			end
		end
	end
	for _, list in out do
		table.sort(list)
	end
	return out
end

function Ftue.firstVoyageRevenue(boost: number): number
	local units = Ships.cargoUnits(ProfileSchema.template(), { class = "boat", equipped = {} }, 1, config, items)
	return (Market.revenueForSale(0, units, config.seas[1].baseValue, config.market.K) :: number) * boost
end

function Ftue.boardPriceFor(boost: number): number
	return math.floor(FtuePolicy.inputs.plankPriceShareOfFirstVoyage * Ftue.firstVoyageRevenue(boost) + 0.5)
end

-- Smallest boost (step 0.01) with gate 2 closest to 3:00 on the current
-- design (deterministic: one seed is enough).
function Ftue.tuneBoost(): (number, number)
	local best, bestTime, bestError = nil, nil, math.huge
	for step = 300, 499 do
		local boost = step / 100
		local result = Ftue.simulate({
			seed = 1,
			design = "current",
			boost = boost,
			boardPrice = Ftue.boardPriceFor(boost),
		})[1]
		local err = math.abs(result.gate2At - GATE2_TARGET)
		if err < bestError - 1e-9 then
			best, bestTime, bestError = boost, result.gate2At, err
		end
	end
	return best :: number, bestTime :: number
end

-- Smallest vMultiple (step 0.25) with gate 3 closest to 9:00.
function Ftue.tuneChest(boost: number, boardPrice: number): (number, number, { { number } })
	local best, bestTime, bestError = nil, nil, math.huge
	local tried = {}
	for step = 0, 40 do
		local multiple = step / 4
		local result = Ftue.simulate({
			seed = 1,
			design = "current",
			boost = boost,
			boardPrice = boardPrice,
			vMultiple = multiple,
		})[1]
		table.insert(tried, { multiple, result.gate3At })
		local err = math.abs(result.gate3At - GATE3_TARGET)
		if err < bestError - 1e-9 then
			best, bestTime, bestError = multiple, result.gate3At, err
		end
	end
	return best :: number, bestTime :: number, tried
end

local function row(label: string, dist): string
	return string.format(
		"| %s | %s | %s .. %s | %s | %s .. %s |",
		label,
		clock(percentile(dist.gate2, 0.5)),
		clock(percentile(dist.gate2, 0.1)),
		clock(percentile(dist.gate2, 0.9)),
		clock(percentile(dist.gate3, 0.5)),
		clock(percentile(dist.gate3, 0.1)),
		clock(percentile(dist.gate3, 0.9))
	)
end

local function insideShare(list: { number }, target: number, tolerance: number): number
	local inside = 0
	for _, value in list do
		if math.abs(value - target) <= tolerance then
			inside += 1
		end
	end
	return inside / #list
end

function Ftue.run()
	local boost = config.ftue.boost
	local boardPrice = config.shipyard.goods.plank_pine.price
	local chest = config.ftue.quietEvents.scriptedChest

	local tunedBoost, tunedGate2 = Ftue.tuneBoost()
	local tunedPrice = Ftue.boardPriceFor(tunedBoost)
	local tunedMultiple, tunedGate3, tried = Ftue.tuneChest(tunedBoost, tunedPrice)

	local current = Ftue.distribution({ design = "current" } :: any, SEEDS)
	local random = Ftue.distribution({ design = "random" } :: any, SEEDS)
	local none = Ftue.distribution({ design = "none" } :: any, SEEDS)
	local worst = Ftue.distribution({ design = "current", worstEggs = true } :: any, SEEDS)
	local crowd = Ftue.distribution({ design = "current", players = 3 } :: any, SEEDS)
	local crowdRandom = Ftue.distribution({ design = "random", players = 3 } :: any, SEEDS)

	local gate2Median = percentile(current.gate2, 0.5)
	local gate3Median = percentile(current.gate3, 0.5)
	local gate2Ok = math.abs(gate2Median - GATE2_TARGET) <= GATE2_TOLERANCE
	local gate3Ok = math.abs(gate3Median - GATE3_TARGET) <= GATE3_TOLERANCE
	local boostOk = boost < FtuePolicy.inputs.ftueBoostCeiling
	local tuned = boost == tunedBoost and boardPrice == tunedPrice and chest.vMultiple == tunedMultiple
	local crab = config.bosses.old_crab
	local minPower = percentile(worst.powers, 0)

	local function verdict(ok: boolean): string
		return if ok then "PASS" else "FAIL"
	end

	local lines = {
		"# Stage 2 first-minutes scenario",
		"",
		`Generated {os.date("%Y-%m-%d %H:%M:%S")} by \`lune run tools/sim/Ftue.luau\` (SPEC_SYSTEMS §11 sim 9).`,
		"",
		"The scripted player of `tools/sim/FtuePolicy.luau` plays the first minutes",
		"on the game's own logic modules (Ships, Warehouse, Shipyard, EggShop,",
		`Items, Gates, Boss, Rewards, FtueEvents); {SEEDS} seeds per row, medians and`,
		"p10-p90 (every player counted on crowded servers).",
		"",
		"## Purchase policy (shared with the early estimate)",
		"",
		"Sea 1: first sale automatic; board for boat 1 when affordable (after the",
		"hint delay); free egg at 1:30, equip its find; no levels (hidden), no coin",
		"eggs; gate 2 when affordable. Sea 2: the free dock finishes at 4:00; from",
		"gate 2 the frozen list below, each item when affordable, gate 3 first;",
		"crab when it opens (5:00 after the dock); merge 2 crab boards + boat 1's",
		"board into gold on boat 1.",
		"",
		`Frozen sea-2 list: {table.concat(FtuePolicy.sea2Purchases, " -> ")}`,
		"",
		string.format(
			"Timing: first send %ss, claim %ss after return, sale %ss after claim, hint -> action %ss, gate %ss, fight %ss.",
			tostring(timing.firstSendSeconds),
			tostring(timing.claimDelaySeconds),
			tostring(timing.sellDelaySeconds),
			tostring(timing.hintActionSeconds),
			tostring(timing.gateActionSeconds),
			tostring(timing.crabFightSeconds)
		),
		"",
		"## The game now: deterministic first ten minutes",
		"",
		string.format(
			"No departure events before %d:00 of play; the scripted %s (%.2f V coins) comes with the first voyage returning after %s (the middle of the longest pause of the SPEC_ENGAGEMENT §2 timeline, 6:00 merge -> 9:00 gate 3). Scripted chest arrives: %s.",
			config.ftue.quietEvents.untilSeconds // 60,
			chest.chestId,
			chest.vMultiple,
			clock(chest.afterSeconds),
			clock(percentile(current.chests, 0.5))
		),
		"",
		"| Check | Value | Target | OK |",
		"| --- | --- | --- | --- |",
		string.format(
			"| ftueBoost | %s | < %d | %s |",
			tostring(boost),
			FtuePolicy.inputs.ftueBoostCeiling,
			verdict(boostOk)
		),
		string.format(
			"| Gate 2, median (p10 .. p90) | %s (%s .. %s) | 3:00 +/- %ds | %s |",
			clock(gate2Median),
			clock(percentile(current.gate2, 0.1)),
			clock(percentile(current.gate2, 0.9)),
			GATE2_TOLERANCE,
			verdict(gate2Ok)
		),
		string.format(
			"| Gate 3, median (p10 .. p90) | %s (%s .. %s) | 9:00 +/- %ds | %s |",
			clock(gate3Median),
			clock(percentile(current.gate3, 0.1)),
			clock(percentile(current.gate3, 0.9)),
			GATE3_TOLERANCE,
			verdict(gate3Ok)
		),
		string.format(
			"| Players inside the windows | gate 2 %.0f%%, gate 3 %.0f%% | -- | info |",
			insideShare(current.gate2, GATE2_TARGET, GATE2_TOLERANCE) * 100,
			insideShare(current.gate3, GATE3_TARGET, GATE3_TOLERANCE) * 100
		),
		string.format(
			"| Config holds the tuned values | boost %s, board %d, chest %.2f V | boost %s, board %d, chest %.2f V | %s |",
			tostring(boost),
			boardPrice,
			chest.vMultiple,
			tostring(tunedBoost),
			tunedPrice,
			tunedMultiple,
			verdict(tuned)
		),
		"",
		"## Before and after the owner's decision",
		"",
		"| Design | Gate 2 median | Gate 2 p10 .. p90 | Gate 3 median | Gate 3 p10 .. p90 |",
		"| --- | --- | --- | --- | --- |",
		row("Before: every departure rolls its event", random),
		row("After: the game now", current),
		string.format(
			"| Players inside the gate 3 window | -- | -- | before %.0f%% | after %.0f%% |",
			insideShare(random.gate3, GATE3_TARGET, GATE3_TOLERANCE) * 100,
			insideShare(current.gate3, GATE3_TARGET, GATE3_TOLERANCE) * 100
		),
		"",
		"## Where a spread could still come from",
		"",
		"| Variant | Gate 2 median | Gate 2 p10 .. p90 | Gate 3 median | Gate 3 p10 .. p90 |",
		"| --- | --- | --- | --- | --- |",
		row("The game now (egg finds random)", current),
		row("Every egg gives its worst find", worst),
		row("No departure events and no scripted chest", none),
		"",
		string.format(
			"The crab: requirement %d; least fleet power at the fight with every egg's worst find %d (the free egg is a forced rare). Fight at %s .. %s (p10 .. p90).",
			crab.requiredPower,
			minPower,
			clock(percentile(current.fights, 0.1)),
			clock(percentile(current.fights, 0.9))
		),
		if minPower >= crab.requiredPower
			then "Egg luck never delays the fight or, through its chest, gate 3; in stage 2 egg finds give fleet power only, no income."
			else "The requirement is ABOVE the worst case: egg luck can delay the fight and gate 3.",
		"",
		"## Three newcomers on one server (shared fish and banana markets)",
		"",
		"| Variant | Gate 2 median | Gate 2 p10 .. p90 | Gate 3 median | Gate 3 p10 .. p90 |",
		"| --- | --- | --- | --- | --- |",
		row("The game now, one player", current),
		row("The game now, three players", crowd),
		row("Before the decision, three players", crowdRandom),
		"",
		string.format(
			"Median shift from crowding (the game now): gate 2 %+.1f s, gate 3 %+.1f s -- too small to need per-player market supply.",
			percentile(crowd.gate2, 0.5) - gate2Median,
			percentile(crowd.gate3, 0.5) - gate3Median
		),
		"",
		"## A slower player (nothing is tuned for this)",
		"",
		"Seconds the player adds to every claim, send and sale, on top of the policy's timing.",
		"",
		"| Extra delay | Gate 2 | Gate 3 |",
		"| --- | --- | --- |",
	}
	for _, extra in { 0, 1, 3 } do
		local dist = Ftue.distribution({ design = "current", extraDelay = extra } :: any, 20)
		table.insert(
			lines,
			string.format(
				"| %d s | %s | %s |",
				extra,
				clock(percentile(dist.gate2, 0.5)),
				clock(percentile(dist.gate3, 0.5))
			)
		)
	end
	table.insert(lines, "")
	table.insert(lines, "## Tuning")
	table.insert(lines, "")
	table.insert(
		lines,
		string.format(
			"ftueBoost: the smallest value with gate 2 closest to 3:00 is %s (gate 2 at %s); the board price at it is round(%.1f x %.1f) = %d.",
			tostring(tunedBoost),
			clock(tunedGate2),
			FtuePolicy.inputs.plankPriceShareOfFirstVoyage,
			Ftue.firstVoyageRevenue(tunedBoost),
			tunedPrice
		)
	)
	table.insert(lines, "")
	table.insert(lines, "Scripted chest coins (x V of its voyage) -> gate 3:")
	table.insert(lines, "")
	table.insert(lines, "| vMultiple | Gate 3 |")
	table.insert(lines, "| --- | --- |")
	for _, entry in tried do
		if entry[1] % 1 == 0 or entry[1] == tunedMultiple then
			table.insert(
				lines,
				string.format(
					"| %.2f%s | %s |",
					entry[1],
					if entry[1] == tunedMultiple then " (chosen)" else "",
					clock(entry[2])
				)
			)
		end
	end
	table.insert(lines, "")
	table.insert(lines, string.format("Chosen: %.2f V, gate 3 at %s.", tunedMultiple, clock(tunedGate3)))
	table.insert(lines, "")

	local passed = boostOk and gate2Ok and gate3Ok and tuned
	table.insert(lines, `Overall: **{verdict(passed)}**`)
	table.insert(lines, "")
	return { markdown = table.concat(lines, "\n"), passed = passed }
end

if process.env.FTUE_NO_REPORT == "1" then
	return Ftue
end

local result = Ftue.run()
fs.writeFile("reports/stage2_ftue.md", result.markdown)
print(result.markdown)
print(
	if result.passed then "Ftue: PASS -- wrote reports/stage2_ftue.md" else "Ftue: FAIL -- wrote reports/stage2_ftue.md"
)
if not result.passed then
	process.exit(1)
end

return Ftue
