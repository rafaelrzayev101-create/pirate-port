-- SPEC_SYSTEMS §11 sim 9: the first-minutes scenario on the game's own
-- logic modules (Ships, Warehouse, Shipyard, EggShop, Items, Gates, Boss,
-- Rewards), played by the scripted player of FtuePolicy (the same frozen
-- sea-2 purchase list the early estimate derived). Writes
-- reports/stage2_ftue.md.
--
-- Variants, to split the spread of gates 2 and 3 by source:
--   A  everything random (departure events and egg finds) -- the game now;
--   B  no departure events (egg finds random);
--   C  departure events random, every egg gives its worst item;
--   D  proposal: no random departure events in the first 10 minutes, one
--      scripted wooden chest on a fixed voyage with fixed content.
-- Plus "three newcomers on one server": variant A with three players
-- sharing the fish and banana markets.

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

-- Variant D: departure events off until quietUntilSeconds of play,
-- except one scripted chest on a fixed voyage with fixed coins (a
-- multiple of that voyage's V). Default: a wooden chest on voyage 4 at
-- its middle value, 1.0 V.
Ftue.DEFAULT_SCRIPT = { quietUntilSeconds = 600, chestVoyage = 4, chestId = "wooden_chest", vMultiple = 1.0 }

local timing = FtuePolicy.timing

local function makeRng(seed: number)
	-- A tiny LCG per player, so players sharing a server don't share draws.
	local state = (seed * 2654435761) % 4294967296
	return {
		NextNumber = function(_self)
			state = (1664525 * state + 1013904223) % 4294967296
			return state / 4294967296
		end,
	}
end

-- An rng whose egg picks always land on the first (sorted) item and whose
-- rarity rolls give the lowest rarity: every egg's worst find.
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

export type Options = {
	seed: number,
	players: number,
	variant: "A" | "B" | "C" | "D",
	boost: number,
	boardPrice: number,
	script: { quietUntilSeconds: number, chestVoyage: number, chestId: string, vMultiple: number }?,
}

local function cfgWith(boost: number, boardPrice: number)
	local cfg = table.clone(config)
	cfg.ftue = table.clone(config.ftue)
	cfg.ftue.boost = boost
	cfg.shipyard = { goods = { plank_pine = { itemId = "plank_pine", price = boardPrice } } }
	return cfg
end

-- One server: `players` scripted newcomers from 0:00, one shared market.
function Ftue.simulate(opts: Options)
	local cfg = cfgWith(opts.boost, opts.boardPrice)
	local script = opts.script or Ftue.DEFAULT_SCRIPT
	local market = {}

	local function supply(resourceId: string, t: number): number
		local entry = market[resourceId]
		if entry == nil then
			return 0
		end
		return Market.decaySupply(entry.S, (t - entry.at) / 60, cfg.market.decayPerMinute)
	end

	local players = {}
	for index = 1, opts.players do
		local rng = makeRng(opts.seed * 7 + index)
		table.insert(players, {
			data = ProfileSchema.template(),
			rng = rng,
			eggRng = if opts.variant == "C" then worstEggs(rng) else rng,
			sales = {},
			claimAt = {},
			sentCount = 0,
			listIndex = 1,
			marks = {},
			fleetPowerAtFight = nil,
		})
	end

	local function eventFor(player, t: number): string?
		if opts.variant == "B" then
			return "nothing"
		elseif opts.variant == "D" and t < script.quietUntilSeconds then
			return if player.sentCount + 1 == script.chestVoyage then script.chestId else "nothing"
		end
		return nil
	end

	local function send(player, shipId: string, t: number)
		local ok = Ships.send(player.data, shipId, T0 + t, player.rng, cfg, items, eventFor(player, t))
		if ok then
			player.sentCount += 1
		end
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
			return false
		end
		if result.firstUnload and cfg.voyage.chestContents[result.event] ~= nil then
			local V = (result.moved + result.remaining) * cfg.seas[result.seaId].baseValue
			local reward = if opts.variant == "D" and t < script.quietUntilSeconds
				then { kind = "coins", amount = script.vMultiple * V }
				else Rewards.fromChest(result.event, V, player.rng, cfg)
			grant(player, reward, t)
		end
		table.insert(player.sales, t + timing.sellDelaySeconds)
		return true
	end

	local function sellAll(player, t: number)
		for _, sea in cfg.seas do
			if Warehouse.stock(player.data, sea.resourceId) > 0 then
				local S = supply(sea.resourceId, t)
				local ok, result = Warehouse.sell(player.data, S, sea.resourceId, "all", T0 + t, cfg)
				if ok then
					market[sea.resourceId] = { S = result.newS, at = t }
					if player.marks.firstRevenue == nil then
						player.marks.firstRevenue = result.revenue
					end
				end
			end
		end
	end

	-- "When affordable, after the reaction delay": returns true once.
	local function ready(player, key: string, condition: boolean, t: number, delay: number): boolean
		local since = player.marks[key]
		if not condition then
			player.marks[key] = nil
			return false
		end
		if since == nil then
			player.marks[key] = t
			return delay <= 0
		end
		return t >= since + delay
	end

	local function act(player, t: number)
		local data = player.data
		local marks = player.marks
		local now = T0 + t
		data.stats.playSeconds = t

		-- Server timers.
		if data.rewards.free_egg == nil and t >= cfg.ftue.freeEggAtSeconds then
			data.rewards.free_egg = "ready"
		end
		if Gates.dock2Status(data, cfg) == "ready" then
			Gates.completeDock2(data, cfg)
			marks.dockAt = t
			send(player, "ship_2", t)
		end
		local crab = cfg.bosses.old_crab
		if Boss.status(data, "old_crab") == "locked" and Boss.shouldOpen(data, crab) then
			data.bosses.old_crab = "available"
			marks.crabOpenAt = t
		end

		-- Boats.
		if marks.firstSend == nil and t >= timing.firstSendSeconds then
			marks.firstSend = t
			send(player, "ship_1", t)
		end
		for shipId, ship in data.ships do
			local state = Ships.state(ship, now)
			if state == "Ready" and player.claimAt[shipId] == nil then
				player.claimAt[shipId] = t + timing.claimDelaySeconds
			end
			local at = player.claimAt[shipId]
			if at ~= nil and t >= at then
				player.claimAt[shipId] = nil
				claim(player, shipId, t)
			end
			if marks.firstSend ~= nil and Ships.state(ship, now) == "Idle" then
				send(player, shipId, t)
			end
		end
		local soldNow = false
		for index = #player.sales, 1, -1 do
			if player.sales[index] <= t then
				table.remove(player.sales, index)
				soldNow = true
			end
		end
		if soldNow then
			sellAll(player, t)
		end

		-- The script.
		local boardPrice = cfg.shipyard.goods.plank_pine.price
		if marks.boardAt == nil and data.seaUnlocked == 1 then
			if ready(player, "boardWait", data.coins >= boardPrice, t, timing.hintActionSeconds) then
				if Shipyard.buyGoods(data, "plank_pine", cfg, items) then
					marks.boardAt = t
				end
			end
		end
		if
			marks.freeEggAt == nil
			and ready(player, "eggWait", data.rewards.free_egg == "ready", t, timing.hintActionSeconds)
		then
			data.rewards.free_egg = "claimed"
			local free = cfg.ftue.freeEgg
			local result = EggShop.openForced(data, free.eggId, free.rarity, player.eggRng, eggs)
			marks.freeEggAt = t
			marks.freeItem = result.itemId
		end
		if marks.freeEggAt ~= nil and marks.equippedAt == nil and t >= marks.freeEggAt + timing.hintActionSeconds then
			local shipId, slotId = Items.bestSlot(data, marks.freeItem, "normal", cfg, items)
			if shipId ~= nil then
				Items.equip(data, shipId, slotId :: string, marks.freeItem, "normal", cfg, items)
			end
			marks.equippedAt = t
		end
		if data.bosses.old_crab == "available" and marks.crabOpenAt ~= nil then
			if t >= marks.crabOpenAt + timing.hintActionSeconds then
				local ok, result = Boss.fight(data, "old_crab", cfg, items)
				if ok then
					marks.fightAt = t
					marks.fleetPower = result.power
					marks.pendingChest = result.reward
				end
			end
		end
		if marks.pendingChest ~= nil and t >= marks.fightAt + timing.crabFightSeconds then
			grant(player, marks.pendingChest, t)
			marks.pendingChest = nil
			marks.chestAt = t
		end
		if marks.chestAt ~= nil and marks.mergedAt == nil and t >= marks.chestAt + timing.hintActionSeconds then
			Items.merge(data, "plank_pine", "normal", cfg, items)
			marks.mergedAt = t
		end

		-- Gates first; sea-2 purchases from the frozen list otherwise.
		local nextSea = data.seaUnlocked + 1
		local gate = cfg.seas[nextSea]
		local gateAffordable = gate ~= nil and gate.gateCostToEnter ~= nil and data.coins >= gate.gateCostToEnter
		if ready(player, "gateWait", gateAffordable, t, timing.gateActionSeconds) then
			if Gates.unlock(data, nextSea, cfg) then
				marks[`gate{nextSea}At`] = t
				player.marks.gateWait = nil
			end
		elseif not gateAffordable and data.seaUnlocked == 2 then
			local kind = FtuePolicy.sea2Purchases[player.listIndex]
			if kind == "board_boat2" then
				if data.ships.ship_2 ~= nil and data.coins >= boardPrice then
					if Shipyard.buyGoods(data, "plank_pine", cfg, items) then
						player.listIndex += 1
					end
				end
			elseif kind ~= nil then
				if Shipyard.upgrade(data, "ship_1", kind, cfg) then
					player.listIndex += 1
				end
			end
		end
	end

	local t = 0
	while t <= MAX_SECONDS do
		local allDone = true
		for _, player in players do
			if player.marks.gate3At == nil then
				act(player, t)
				allDone = false
			end
		end
		if allDone then
			break
		end
		t += DT
	end

	local results = {}
	for _, player in players do
		table.insert(results, {
			gate2At = player.marks.gate2At or math.huge,
			gate3At = player.marks.gate3At or math.huge,
			fleetPower = player.marks.fleetPower,
			fightAt = player.marks.fightAt,
			firstRevenue = player.marks.firstRevenue,
		})
	end
	return results
end

-- Gate times over `seeds` servers; every player on a server counts.
function Ftue.distribution(variant, players: number, boost: number, boardPrice: number, seeds: number, script)
	local gate2, gate3, powers, fights = {}, {}, {}, {}
	for seed = 1, seeds do
		for _, result in
			Ftue.simulate({
				seed = seed,
				players = players,
				variant = variant,
				boost = boost,
				boardPrice = boardPrice,
				script = script,
			})
		do
			table.insert(gate2, result.gate2At)
			table.insert(gate3, result.gate3At)
			if result.fleetPower ~= nil then
				table.insert(powers, result.fleetPower)
				table.insert(fights, result.fightAt)
			end
		end
	end
	for _, list in { gate2, gate3, powers, fights } do
		table.sort(list)
	end
	return { gate2 = gate2, gate3 = gate3, powers = powers, fights = fights }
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

local function spread(dist, key: string): number
	return percentile(dist[key], 0.9) - percentile(dist[key], 0.1)
end

function Ftue.run()
	local boost = config.ftue.boost
	local boardPrice = config.shipyard.goods.plank_pine.price

	local A = Ftue.distribution("A", 1, boost, boardPrice, SEEDS)
	local B = Ftue.distribution("B", 1, boost, boardPrice, SEEDS)
	local C = Ftue.distribution("C", 1, boost, boardPrice, SEEDS)
	local D = Ftue.distribution("D", 1, boost, boardPrice, SEEDS)
	local crowd = Ftue.distribution("A", 3, boost, boardPrice, SEEDS)
	local crowdD = Ftue.distribution("D", 3, boost, boardPrice, SEEDS)

	local gate2Median = percentile(A.gate2, 0.5)
	local gate3Median = percentile(A.gate3, 0.5)
	local gate2Ok = math.abs(gate2Median - GATE2_TARGET) <= GATE2_TOLERANCE
	local gate3Ok = math.abs(gate3Median - GATE3_TARGET) <= GATE3_TOLERANCE
	local boostOk = boost < FtuePolicy.inputs.ftueBoostCeiling

	-- Crab: the least fleet power the scripted path can have at the fight
	-- (every egg its worst find) against the requirement.
	local crab = config.bosses.old_crab
	local minPower = percentile(C.powers, 0) or 0
	local share = function(list: { number }, limit: number): number
		local inside = 0
		for _, value in list do
			if math.abs(value - limit) <= (if limit == GATE3_TARGET then GATE3_TOLERANCE else GATE2_TOLERANCE) then
				inside += 1
			end
		end
		return inside / #list
	end

	local verdict = function(ok: boolean): string
		return if ok then "PASS" else "FAIL"
	end
	local lines = {
		"# Stage 2 first-minutes scenario",
		"",
		`Generated {os.date("%Y-%m-%d %H:%M:%S")} by \`lune run tools/sim/Ftue.luau\` (SPEC_SYSTEMS §11 sim 9).`,
		"",
		"The scripted player of `tools/sim/FtuePolicy.luau` plays the first minutes",
		"on the game's own logic modules (Ships, Warehouse, Shipyard, EggShop,",
		`Items, Gates, Boss, Rewards). {SEEDS} seeds per variant; medians and`,
		"p10-p90. Current config: ftueBoost "
			.. tostring(boost)
			.. ", board price "
			.. tostring(boardPrice)
			.. " (both provisional).",
		"",
		"## Purchase policy (shared with the early estimate)",
		"",
		"Sea 1: first sale automatic; board for boat 1 when affordable (after the",
		"hint delay); free egg at 1:30, equip its find; no levels (hidden), no coin",
		"eggs; gate 2 when affordable. Sea 2: the free dock finishes at 4:00; from",
		"gate 2 the frozen list below, each item when affordable, gate 3 first;",
		"crab when it opens (5:00 after the dock), merge 2 crab boards + boat 1's",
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
		"## Gates with the current config (variant A, the game now)",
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
			"| Gate 2, median | %s | 3:00 +/- %ds | %s |",
			clock(gate2Median),
			GATE2_TOLERANCE,
			verdict(gate2Ok)
		),
		string.format(
			"| Gate 3, median | %s | 9:00 +/- %ds | %s |",
			clock(gate3Median),
			GATE3_TOLERANCE,
			verdict(gate3Ok)
		),
		string.format(
			"| Players inside the windows | gate 2: %.0f%%, gate 3: %.0f%% | -- | info |",
			share(A.gate2, GATE2_TARGET) * 100,
			share(A.gate3, GATE3_TARGET) * 100
		),
		"",
		"## Where the spread comes from",
		"",
		"| Variant | Gate 2 median | Gate 2 p10 .. p90 | Gate 3 median | Gate 3 p10 .. p90 |",
		"| --- | --- | --- | --- | --- |",
		row("A: everything random (the game now)", A),
		row("B: no departure events, egg finds random", B),
		row("C: departure events random, every egg its worst find", C),
		row(
			string.format(
				"D (proposal): no random events before %d:00, scripted %s on voyage %d (%.1f V coins)",
				Ftue.DEFAULT_SCRIPT.quietUntilSeconds // 60,
				Ftue.DEFAULT_SCRIPT.chestId,
				Ftue.DEFAULT_SCRIPT.chestVoyage,
				Ftue.DEFAULT_SCRIPT.vMultiple
			),
			D
		),
		"",
		string.format(
			"p10-p90 width -- gate 2: A %.0f s, B %.0f s, C %.0f s, D %.0f s; gate 3: A %.0f s, B %.0f s, C %.0f s, D %.0f s.",
			spread(A, "gate2"),
			spread(B, "gate2"),
			spread(C, "gate2"),
			spread(D, "gate2"),
			spread(A, "gate3"),
			spread(B, "gate3"),
			spread(C, "gate3"),
			spread(D, "gate3")
		),
		"",
		"## The crab and egg luck",
		"",
		string.format(
			"Requirement %d; least fleet power at the fight with every egg's worst find: %d (the free egg is a forced rare, every rare gives %d). Fight time p10..p90 (A): %s .. %s.",
			crab.requiredPower,
			minPower,
			items.cannon_bronze_carved.power,
			clock(percentile(A.fights, 0.1)),
			clock(percentile(A.fights, 0.9))
		),
		if minPower >= crab.requiredPower
			then "The requirement is below the worst case, so egg luck never delays the fight or, through its chest, gate 3; egg finds change no income in stage 2 (fleet power only)."
			else "The requirement is ABOVE the worst case: egg luck can delay the fight and, through its chest, gate 3.",
		"",
		"## Three newcomers on one server (shared fish and banana markets)",
		"",
		"| Variant | Gate 2 median | Gate 2 p10 .. p90 | Gate 3 median | Gate 3 p10 .. p90 |",
		"| --- | --- | --- | --- | --- |",
		row("A, one player", A),
		row("A, three players, every player counted", crowd),
		row("D, one player", D),
		row("D, three players", crowdD),
		"",
		string.format(
			"Median shift from crowding (A): gate 2 %+.1f s, gate 3 %+.1f s.",
			percentile(crowd.gate2, 0.5) - gate2Median,
			percentile(crowd.gate3, 0.5) - gate3Median
		),
		"",
	}

	-- D removes the spread but moves gate 3; the levers outside SPEC §1 that
	-- bring its median back (deterministic, so a few seeds are enough).
	table.insert(lines, "## Bringing D's gate 3 back to 9:00 (for the owner's decision)")
	table.insert(lines, "")
	table.insert(lines, "| Lever | Gate 2 | Gate 3 |")
	table.insert(lines, "| --- | --- | --- |")
	local function median(list: { number }): number
		return percentile(list, 0.5)
	end
	for _, option in { { 11, 4 }, { 12, 3 }, { 13, 3 }, { 13, 4 } } do
		local script =
			{ quietUntilSeconds = 600, chestVoyage = option[1], chestId = "silver_chest", vMultiple = option[2] }
		local dist = Ftue.distribution("D", 1, boost, boardPrice, 10, script)
		table.insert(
			lines,
			string.format(
				"| Scripted silver chest on voyage %d with %.1f V coins (instead of the wooden one) | %s | %s |",
				option[1],
				option[2],
				clock(median(dist.gate2)),
				clock(median(dist.gate3))
			)
		)
	end
	local chest = config.bosses.old_crab.chest
	local original = chest.coinsSeaMinutes
	for _, minutes in { 0.8, 1.2, 1.6 } do
		chest.coinsSeaMinutes = minutes
		local dist = Ftue.distribution("D", 1, boost, boardPrice, 10)
		table.insert(
			lines,
			string.format(
				"| Crab chest %.1f M of sea 2 (%d coins) instead of 0.5 M | %s | %s |",
				minutes,
				math.floor(minutes * 1666.5 + 0.5),
				clock(median(dist.gate2)),
				clock(median(dist.gate3))
			)
		)
	end
	chest.coinsSeaMinutes = original
	table.insert(lines, "")

	local passed = boostOk and gate2Ok and gate3Ok
	table.insert(lines, `Overall (current config): **{verdict(passed)}**`)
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
