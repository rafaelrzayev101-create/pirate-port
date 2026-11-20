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
--     Ships.cargoUnits / Ships.duration with the items worn; levels bought
--     now act from the next departure;
--   * a returned ship's cargo sells in parts, one a minute until the
--     fleet's next return, the first at once -- claim, sell, rebuild, send;
--   * purchases from one list: a cargo or speed level of each class in the
--     fleet (levels belong to the class), the rebuild of a ship into the
--     furthest sea's class, only when it is back at its dock, and the
--     furthest sea's basic egg by its expected gain (commit D);
--   * coins carry over a gate; a ship at sea at a gate comes back from the
--     sea it left for.
-- Chests, mutations and the chest pity as before. Items (stage 3 plan,
-- commit D): every find -- a bought egg's, a chest's egg or item, the
-- monkey's, a gift's -- is merged and worn as «Надеть» would, never sold;
-- luck from boosts and cooks acts on the rolls.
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
-- furthest sea's reference income at the moment; eggs open and their
-- finds are worn, luck acts on the rolls (commit D), the gold chest rolls
-- with V = offVoyageChestMinutes x M on its own generator, so it doesn't
-- spend the main stream (the streams still diverge: gifts change the
-- timing). The chest's coins boost counts as the sales' coins over what
-- they'd get without it.

local Market = require("../../src/shared/logic/Market")
local Ships = require("../../src/shared/logic/Ships")
local Voyage = require("../../src/shared/logic/Voyage")
local VoyageEvents = require("../../src/shared/logic/VoyageEvents")
local Chests = require("../../src/shared/logic/Chests")
local Barrels = require("../../src/shared/logic/Barrels")
local Economy = require("../../src/shared/logic/Economy")
local ProfileSchema = require("../../src/shared/logic/ProfileSchema")
local SeaEvents = require("../../src/shared/logic/SeaEvents")
local Items = require("../../src/shared/logic/Items")
local EggShop = require("../../src/shared/logic/EggShop")
local Eggs = require("../../src/shared/logic/Eggs")
local Rewards = require("../../src/shared/logic/Rewards")
local Boss = require("../../src/shared/logic/Boss")
local Shipyard = require("../../src/shared/logic/Shipyard")
local Pets = require("../../src/shared/logic/Pets")
local Captains = require("../../src/shared/logic/Captains")
local Tavern = require("../../src/shared/logic/Tavern")
local Forge = require("../../src/shared/logic/Forge")
local Catalog = require("../../src/shared/logic/Catalog")
local CatalogRewards = require("../../src/shared/logic/CatalogRewards")
local Slots = require("../../src/shared/logic/Slots")
local itemsData = require("../../src/shared/data/items")
local eggsData = require("../../src/shared/data/eggs")

local ReferenceModel = {}

-- The book's section thresholds the report follows (commit G; their
-- rewards come with commit H), as shares, from config (commit I).
function ReferenceModel.catalogThresholds(cfg): { number }
	local list = {}
	for _, pct in cfg.catalog.rewards.thresholds do
		table.insert(list, pct / 100)
	end
	return list
end

-- The scenario's gate 2 (3:01, reports/stage2_ftue.md): the reference's
-- sea 1 runs longer without ftueBoost, so clocks the game sets from the
-- first minutes (the sea-2 boss's 11:00) move by its lag behind this.
ReferenceModel.SCENARIO_GATE2_SECONDS = 181

export type CostFn = (level: number, seaIndex: number) -> number

-- The storm's part of a departure's event (owner's answer 24; stage 4
-- plan, reading 16): in a storm its chances are x eventMult, so
-- (eventMult - 1) / eventMult of what the event brings is the storm's; 0
-- for "nothing" or outside a storm. An approximation for a chest the pity
-- forced in a storm: the storm's chests make the pity rarer as well.
function ReferenceModel.stormPart(event: string, eventMult: number): number
	return if event ~= "nothing" and eventMult > 1 then (eventMult - 1) / eventMult else 0
end

-- The storm's coins of a sale of `revenue` from a voyage whose mutation
-- multiplies its sale by `mult`: the storm's part of the mutation's extra.
function ReferenceModel.stormSaleCoins(revenue: number, mult: number, stormPart: number): number
	return if stormPart > 0 and mult > 1 then revenue * (mult - 1) / mult * stormPart else 0
end

-- The reference's storms (owner's answer 24): config.storms' numbers.
function ReferenceModel.stormOptions(cfg): StormOptions
	return {
		everyMin = cfg.storms.everyMinMinutes,
		everyMax = cfg.storms.everyMaxMinutes,
		duration = cfg.storms.durationMinutes,
		eventMult = cfg.storms.eventMult,
		goalMinutes = cfg.storms.goalMinutes,
	}
end

-- The market event's numbers as the model takes them (config.market.event;
-- stage 4 plan, M2): in the reference by default since the owner's answer
-- 29 (it comes by itself), `server.marketEvent = false` turns it off.
function ReferenceModel.marketOptions(cfg): { every: number, duration: number, mult: number }
	local event = cfg.market.event
	return { every = event.everyMinutes, duration = event.durationMinutes, mult = event.multiplier }
end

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
	buyEggs: boolean?, -- the basic egg of the furthest sea in the purchase list; default true
	bosses: boolean?, -- the bosses of seas 2-7 (commit E); default true
	bossDamage: boolean?, -- the boarders' boss damage in the check (commit 5.2); default true
	forge: boolean?, -- the forge from gate 5 (commit 5.5); default true
	items: { [string]: any }?, -- item definitions (tests); default src/shared/data/items
	eggs: { [string]: any }?, -- egg definitions (tests); default src/shared/data/eggs
	maxMinutes: number?, -- a trajectory stops after this much play
	-- The server's events (stage 4 plan, the early estimate): storms,
	-- barrels, the market event and the friends' bonus, each from 10:00 of
	-- play on the scenario's clock (the plan's reading 2; see quietUntil),
	-- and `crowd` players in step on every shared market (each sale of
	-- crowd x the cargo, a share of 1 / crowd of its revenue). The storms
	-- are the reference's (owner's answer 24): on by default with
	-- config.storms' numbers (ReferenceModel.stormOptions), `storms = false`
	-- turns them off, and so does `events = false` (nothing for a storm to
	-- multiply); the rest are off by default. Their draws come from a
	-- generator of their own; only a barrel's and the storm goal's eggs
	-- open from the main one.
	server: ServerOptions?,
	-- When given (one trial), "sell <sea> <t>", "rebuild <class> <t>" and
	-- "depart <sea> <t>" in order, for the test of the claim -> sell ->
	-- rebuild -> send order.
	log: { string }?,
	seedBase: number,
	trials: number,
	lastSea: number,
	cfg: any,
}

export type StormOptions = {
	everyMin: number,
	everyMax: number,
	duration: number,
	eventMult: number,
	goalMinutes: number,
	waitShare: number?,
	holdSales: boolean?,
}

export type ServerOptions = {
	-- waitShare: a ship that would leave outside a storm waits for the
	-- next one if it starts within waitShare x its voyage (stage 4 plan,
	-- S1: "the departure waits for the storm" -- knowing the next storm's
	-- start, an upper bound of what waiting wins). holdSales: from 10:00
	-- every sale outside a storm waits for the next storm's start (S2:
	-- "holds the goods for the storm", for the shared goal; the warehouse's
	-- capacity is not modelled -- an upper bound of the goal's share).
	storms: (StormOptions | false)?,
	-- Barrels (S3): config.barrels' table (Barrels.nextDelay, Barrels.roll).
	barrels: { [string]: any }?,
	-- The market event (M2): by default the reference's; false -- off.
	marketEvent: ({ every: number, duration: number, mult: number } | false)?,
	friendsMult: number?,
	crowd: number?,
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
	-- Share of the sea's income the storms add (owner's answer 24): of the
	-- chests' coins and the mutations' extra revenue of a departure in a
	-- storm, the storm's (eventMult - 1) / eventMult.
	stormShare: number,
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

-- What a gift's eggs, items and boosts do in the trajectory (commit D:
-- eggs open and their finds go on, luck acts on the rolls).
export type GiftApply = {
	eggs: ((tier: string, count: number) -> ())?,
	item: ((minRarity: string) -> ())?,
	luck: ((mult: number, minutes: number) -> ())?,
	coinsBoost: ((mult: number, minutes: number) -> ())?,
}

-- What one gift brings the reference in sea `m`, in coins: a gift of
-- coins, or a chest's coins (V = offVoyageChestMinutes x M). Eggs, items
-- and boosts bring no coins; they go through `apply`. `rng` rolls a
-- chest's content.
function ReferenceModel.giftValue(gift, m: number, rng, cfg, apply: GiftApply?): number
	local M = Economy.incomePerMinute(m, cfg)
	local on: GiftApply = apply or {}
	if gift.kind == "coins" then
		return gift.minutesOfIncome * M
	elseif gift.kind == "egg" then
		if on.eggs ~= nil then
			on.eggs(gift.tier, gift.count)
		end
		return 0
	elseif gift.kind == "luck_boost" then
		if on.luck ~= nil then
			on.luck(gift.multiplier, gift.durationMinutes)
		end
		return 0
	elseif gift.kind == "chest" then
		local content = Chests.open(gift.chestId, cfg.voyage.offVoyageChestMinutes * M, rng, cfg)
		if content.kind == "coins" then
			return content.coins
		elseif content.kind == "egg" and on.eggs ~= nil then
			on.eggs(content.tier, content.count or 1)
		elseif content.kind == "item" and on.item ~= nil then
			on.item(content.minRarity)
		elseif content.kind == "coins_boost" and on.coinsBoost ~= nil then
			on.coinsBoost(content.multiplier, content.durationMinutes)
		elseif content.kind == "luck_boost" and on.luck ~= nil then
			on.luck(content.multiplier, content.durationMinutes)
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

local function isChestOutcome(outcome: string): boolean
	return outcome == "wooden_chest"
		or outcome == "silver_chest"
		or outcome == "gold_chest"
		or outcome == "cursed_chest"
end

-- Items (commit D): what the reference does with a find -- merges every
-- copy that can merge (3 normal -> gold, 5 gold -> rainbow), then puts the
-- best copies on as the player's «Надеть» would (Items.bestSlotAtDock: a
-- replacement only on a ship at its dock, an empty slot on any). The
-- finds are never sold. An item a replacement sends back to the hold is
-- tried again (it may beat a weaker one elsewhere, or merge), and each item
-- is merged and put on again until nothing changes. Returns whether
-- something changed and every id it handled (the find and what came back).
function ReferenceModel.mergeAndEquip(
	data,
	itemId: string,
	cfg,
	itemDefs,
	now: number
): (boolean, { [string]: boolean }, number)
	local changed = false
	local rainbows = 0 -- gold -> rainbow merges (stage 3 part 5, reading 2)
	local queue, queued = { itemId }, { [itemId] = true }
	local touched = {}
	while #queue > 0 do
		local id = table.remove(queue, 1)
		queued[id] = nil
		touched[id] = true
		local again = false
		for _, variant in Items.VARIANTS do
			while Items.mergePlan(data, id, variant, cfg) ~= nil do
				if not Items.merge(data, id, variant, cfg, itemDefs) then
					break
				end
				changed = true
				if variant == "gold" then
					rainbows += 1
				end
			end
		end
		for index = #Items.VARIANTS, 1, -1 do
			local variant = Items.VARIANTS[index]
			-- A pet goes on the player by «Надеть» (Pets.bestSlot, commit 5.3).
			local isPet = itemDefs[id] ~= nil and itemDefs[id].kind == Pets.KIND
			while isPet and Items.count(data, id, variant) > 0 do
				local petSlot = Pets.bestSlot(data, id, variant, cfg, itemDefs)
				if petSlot == nil then
					break
				end
				local ok, done = Pets.equip(data, petSlot, id, variant, cfg, itemDefs)
				if not ok then
					break
				end
				changed = true
				local back = done.replaced
				if back ~= nil and back.id == id then
					again = true
				elseif back ~= nil and not queued[back.id] then
					table.insert(queue, back.id)
					queued[back.id] = true
				end
			end
			while not isPet and Items.count(data, id, variant) > 0 do
				local shipId, slotId = Items.bestSlotAtDock(data, id, variant, cfg, itemDefs, now)
				if shipId == nil or slotId == nil then
					break
				end
				local ok, done = Items.equip(data, shipId, slotId, id, variant, cfg, itemDefs, now)
				if not ok then
					break
				end
				changed = true
				local back = done.replaced
				if back ~= nil and back.id == id then
					-- A weaker copy of the same item back in the hold: merge
					-- and try it again.
					again = true
				elseif back ~= nil and not queued[back.id] then
					table.insert(queue, back.id)
					queued[back.id] = true
				end
			end
		end
		if again and not queued[id] then
			table.insert(queue, id)
			queued[id] = true
		end
	end
	return changed, touched, rainbows
end

-- An egg's expected rise of the fleet's power (the bosses, commit E): each
-- pool item by the rarity shares at the player's luck, the golden drop as
-- a gold copy, put where «Надеть» would rank it (Items.slotFor), its power
-- over the item it would replace.
function ReferenceModel.eggPowerGain(data, egg, cfg, itemDefs, now: number, noDamage: boolean?): number
	local gain = 0
	local luck = EggShop.luck(data, now, cfg, itemDefs)
	-- In effective power (commit 5.2): a find's power under the boarders'
	-- share, and a boarder's damage over the fleet's power.
	local fleet = Items.fleetPower(data, itemDefs, cfg)
	local share = if noDamage then 0 else Boss.damageShare(data, cfg, itemDefs)
	local mult = if noDamage then 1 else Boss.damageMultiplier(data, itemDefs)
	local shares = Eggs.rarityProbabilities(cfg.eggs.chances[egg.tier], luck, cfg.eggs.rarityOrder)
	local golden = cfg.eggs.goldenItemChance
	for rarity, rarityShare in shares do
		local list = egg.pool[rarity]
		if list ~= nil and #list > 0 then
			for _, itemId in list do
				for _, case in { { "normal", 1 - golden }, { "gold", golden } } do
					local variant, weight = case[1], case[2]
					local shipId, slotId = Items.slotFor(data, itemId, variant, cfg, itemDefs)
					if shipId ~= nil and slotId ~= nil then
						local current = data.ships[shipId].equipped[slotId]
						local before = if current ~= nil and itemDefs[current.id] ~= nil
							then Items.power(itemDefs[current.id], current.variant, cfg)
							else 0
						local after = Items.power(itemDefs[itemId], variant, cfg)
						local damage = 0
						if not noDamage and itemDefs[itemId].effect == "bossDamage" then
							local was = if current ~= nil
									and itemDefs[current.id] ~= nil
									and itemDefs[current.id].effect == "bossDamage"
								then Ships.variantValue(itemDefs[current.id], current.variant, cfg)
								else 0
							damage = Ships.variantValue(itemDefs[itemId], variant, cfg) - was
						end
						local rise = ((after - before) * (1 + share) + (fleet + after - before) * damage) * mult
						gain += rarityShare / #list * weight * math.max(0, rise)
					end
				end
			end
		end
	end
	return gain
end

-- Whether the boarders' damage decides a fight (commit 5.2): the effective
-- power meets the requirement, the bare fleet power alone falls short.
function ReferenceModel.decidedByDamage(data, need: number, cfg, itemDefs): boolean
	return Boss.effectivePower(data, cfg, itemDefs) >= need and Items.fleetPower(data, itemDefs, cfg) < need
end

-- Whether the captains' skills decide a fight (commit 5.4): the effective
-- power meets the requirement, without Anne Bonny's and Zheng Shi's
-- multipliers it falls short.
function ReferenceModel.decidedBySkill(data, need: number, cfg, itemDefs): boolean
	local withoutSkills = Items.fleetPower(data, itemDefs, cfg) * (1 + Boss.damageShare(data, cfg, itemDefs))
	return Boss.effectivePower(data, cfg, itemDefs) >= need and withoutSkills < need
end

-- Whether a find in the hold that waits for a ship at sea (`waiting`, the
-- ids «Надеть» ranks for a slot) would raise the fleet's power once worn.
function ReferenceModel.waitingRaisesPower(data, waiting: { [string]: boolean }, cfg, itemDefs): boolean
	for itemId in waiting do
		for _, variant in Items.VARIANTS do
			if Items.count(data, itemId, variant) > 0 then
				local shipId, slotId = Items.slotFor(data, itemId, variant, cfg, itemDefs)
				if shipId ~= nil and slotId ~= nil then
					local current = data.ships[shipId].equipped[slotId]
					local before = if current ~= nil and itemDefs[current.id] ~= nil
						then Items.power(itemDefs[current.id], current.variant, cfg)
						else 0
					if Items.power(itemDefs[itemId], variant, cfg) > before then
						return true
					end
				end
			end
		end
	end
	return false
end

-- Whether a find in the hold that waits for a ship at sea would raise the
-- fleet's income once worn (an income effect over what its slot holds):
-- the egg's expectation counts what is worn, so while such a find waits
-- each next egg would look as good as the last (stage 3 plan, part 5,
-- commit 5.1; the same guard as the eggs for a boss).
local INCOME_EFFECTS = { cargo = true, sailSpeed = true, sailBoost = true, speed = true }
function ReferenceModel.waitingRaisesIncome(data, waiting: { [string]: boolean }, cfg, itemDefs): boolean
	for itemId in waiting do
		local def = itemDefs[itemId]
		if def ~= nil and INCOME_EFFECTS[def.effect or ""] then
			for _, variant in Items.VARIANTS do
				if Items.count(data, itemId, variant) > 0 then
					local shipId, slotId = Items.slotFor(data, itemId, variant, cfg, itemDefs)
					if shipId ~= nil and slotId ~= nil then
						local current = data.ships[shipId].equipped[slotId]
						local before = if current ~= nil and itemDefs[current.id] ~= nil
							then Ships.variantValue(itemDefs[current.id], current.variant, cfg)
							else 0
						if Ships.variantValue(def, variant, cfg) > before then
							return true
						end
					end
				end
			end
		end
	end
	return false
end

-- An egg's expected rise of the fleet's income, relative to `income()`
-- (SPEC_SYSTEMS §1: "for an egg, the expected gain"): each pool item by
-- the rarity shares at the player's luck (uniform inside a rarity, the
-- golden drop's 2% as a gold copy), put where «Надеть» would rank it
-- (Items.slotFor: a replacement for a ship at sea goes on when it docks).
-- The secret roll (1 in 50 000) and the pity are left out. `shipIncome`
-- is one ship's coins a minute now (the fleet's is their sum): only the
-- ship a find goes to is counted again.
function ReferenceModel.eggGainRel(data, egg, cfg, itemDefs, shipIncome: (ship: any) -> number, now: number): number
	local base = 0
	local own = {}
	for shipId, ship in data.ships do
		own[shipId] = shipIncome(ship)
		base += own[shipId]
	end
	if base <= 0 then
		return 0
	end
	local rel = 0
	local luck = EggShop.luck(data, now, cfg, itemDefs)
	local shares = Eggs.rarityProbabilities(cfg.eggs.chances[egg.tier], luck, cfg.eggs.rarityOrder)
	local golden = cfg.eggs.goldenItemChance
	for rarity, share in shares do
		local list = egg.pool[rarity]
		if list ~= nil and #list > 0 then
			for _, itemId in list do
				for _, case in { { "normal", 1 - golden }, { "gold", golden } } do
					local variant, weight = case[1], case[2]
					-- A coin pet raises every ship's cargo (commit 5.3).
					local def = itemDefs[itemId]
					if def ~= nil and def.kind == Pets.KIND then
						local petSlot = Pets.bestSlot(data, itemId, variant, cfg, itemDefs)
						if petSlot ~= nil and def.role == "coins" then
							local worn = data.pets.equipped
							local before = worn[petSlot]
							worn[petSlot] = { id = itemId, variant = variant }
							local after = 0
							for _, ship in data.ships do
								after += shipIncome(ship)
							end
							worn[petSlot] = before
							rel += share / #list * weight * (after - base) / base
						end
						continue
					end
					local shipId, slotId = Items.slotFor(data, itemId, variant, cfg, itemDefs)
					if shipId ~= nil and slotId ~= nil then
						local ship = data.ships[shipId]
						local before = ship.equipped[slotId]
						ship.equipped[slotId] = { id = itemId, variant = variant }
						rel += share / #list * weight * (shipIncome(ship) - own[shipId]) / base
						ship.equipped[slotId] = before
					end
				end
			end
		end
	end
	return rel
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
	-- A game profile, so the game's own item, egg and reward functions run
	-- on it: the reference's levels, one boat to start; no ftueBoost.
	local itemDefs = opts.items or itemsData
	local eggDefs = opts.eggs or eggsData
	local buyEggs = opts.buyEggs ~= false
	local fightBosses = opts.bosses ~= false
	local data = ProfileSchema.template()
	data.upgrades = upgrades
	data.seaUnlocked = 1
	data.ships = {}
	data.docks = 1
	data.flags.ftueBoostEnded = true
	-- The book (commit G): the start marks, as every profile load gives.
	Catalog.startMarks(data, cfg)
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
	local ships = {} -- in dock order; data.ships holds the same tables by id
	local sales = {} -- { at, sea, qty, mult }
	local seaStart = 0
	local gate2At: number? = nil -- when gate 2 opened (the "fromQuiet" gift clock)

	local result = {
		seaMinutes = {},
		levelsAtGate = {},
		rebuildMinutes = {},
		units = {}, -- units of sea n's own resource sold while n was the furthest
		chestValue = {},
		-- What the storms add by sea (Row.stormShare), and the storm
		-- goal's silver eggs (owner's answer 24: the reference gets them).
		stormValue = {},
		stormGoalEggs = 0,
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
		-- Eggs (commit D): opened (bought, chests, gifts), bought by the
		-- sea they were bought in; coins spent by sea on levels, classes
		-- and eggs; at each gate, the share of the fleet's income its
		-- worn items give (1 - income without items / income with them).
		eggsOpened = 0,
		eggsOpenedBySea = {},
		-- Eggs opened by the egg's sea, and the book's thresholds reached
		-- by section: { [threshold] = { minute, eggs } } (commit G).
		eggsOpenedByEggSea = {},
		catalogThresholds = {},
		-- The book's reward coins by the sea they arrive in (commit H).
		catalogValue = {},
		-- Hold copies «Надеть» or a merge would still take at a gate (the
		-- model's own check: 0 when every find is handled).
		missedAtGate = 0,
		-- The bosses of seas 2-7 (commit E): their coins by the sea they
		-- came in, the minute of each first win after its sea's gate,
		-- whether each boss opened before the next gate, eggs bought for
		-- the bosses by sea.
		bossValue = {},
		bossWinMinute = {},
		-- Seas whose boss's first win the boarders' damage decided (the
		-- bare fleet power fell short then; commit 5.2).
		bossWonByDamage = {},
		-- Fights the captains' skills decided (commit 5.4), by sea.
		bossWonBySkill = {},
		-- The captains' share of the fleet's income at each gate, and the
		-- tavern's coins (commit 5.4).
		captainShareAtGate = {},
		bossOpenBeforeGate = {},
		bossEggs = {},
		-- The warehouse (commit F): the largest fleet return of one
		-- resource while the sea is the furthest -- the cargo of every ship
		-- sailing for it, one voyage each, at each departure.
		fleetReturn = {},
		-- The same, over the departures in a storm only (events x the
		-- storm's eventMult; stage 4 plan, W1).
		stormFleetReturn = {},
		-- The most shop eggs bought at one instant, with its sea and minute.
		eggBurst = { count = 0, sea = 0, minute = 0 },
		-- The first gold -> rainbow merge (stage 3 part 5, reading 2): the
		-- furthest open sea then and the minute of play; nil if none.
		firstRainbowSea = nil :: number?,
		firstRainbowMinute = nil :: number?,
		-- The fleet's second engine (commit 5.6b): minutes after gate 7 at
		-- the departure that first has two worn; nil if never.
		twoEnginesMinute = nil :: number?,
		enginesBoughtAtShipyard = 0,
		tavernBought = 0,
		-- The forge (commit 5.5): kind changes (and those of copies of a sea
		-- past the furthest), rarity ups; the coins go to spend[m].forge.
		forgeKinds = 0,
		forgeKindsPastSea = 0,
		forgeRarity = 0,
		-- The worn pets' coins and luck bonuses at each gate (commit 5.3).
		petsAtGate = {},
		eggsBought = {},
		spend = {},
		itemShareAtGate = {},
		-- The server's events (opts.server): coins of barrels and of the
		-- market event by sea, barrels' eggs, departures in a storm, and
		-- each storm window after 10:00: { start, opened, sea, sales, goal,
		-- reached } (start: the storm's; opened: when this player joined it;
		-- the goal for this player alone: goalMinutes x M of the furthest
		-- sea);
		-- the play time of the first barrel taken (nil if none).
		barrelValue = {},
		barrelEggs = 0,
		firstBarrelAt = nil :: number?,
		marketEventValue = {},
		stormDepartures = 0,
		stormDepartureTimes = {},
		stormWaits = 0,
		stormWaitSeconds = 0,
		stormWindows = {},
		-- Every storm's start the play went past (the server's schedule,
		-- whether or not the player met it; S3's test of the barrels'
		-- and the market event's own generators).
		stormStarts = {},
		-- Each market event that came: when, on what, the player's
		-- furthest sea then (M2's tests).
		marketEventStarts = {},
		serverQuietUntil = math.huge,
	}

	local server = opts.server or {}
	-- The server's events reach the player from 10:00 of play on the
	-- scenario's clock: the reference's sea 1 runs longer than the
	-- scenario's (no ftueBoost), so its 10:00 moves by that lag once gate
	-- 2 is open, as the sea-2 boss's floor does (bossOpenAt); before gate
	-- 2, never.
	local function quietUntil(): number
		if gate2At == nil then
			return math.huge
		end
		return cfg.ftue.quietEvents.untilSeconds + math.max(0, gate2At - ReferenceModel.SCENARIO_GATE2_SECONDS)
	end
	local serverRng = ReferenceModel.makeLcg(trialSeed * 104729 + 7)
	local function uniform(a: number, b: number): number
		return a + (b - a) * serverRng:NextNumber()
	end
	-- Storms by the server's clock, start to start (GAME_DESIGN §7), the
	-- server's phase random against the player's join.
	-- Without voyage events there is nothing for a storm to multiply: no
	-- storms (nor their goal's eggs) then.
	local storms: StormOptions? = if server.storms == false or not events
		then nil
		elseif server.storms ~= nil then server.storms
		else ReferenceModel.stormOptions(cfg)
	local stormStart, nextStorm = -math.huge, if storms then uniform(0, storms.everyMax) * 60 else math.huge
	-- The storm's goal for this player alone (SPEC_SYSTEMS §8): opened at
	-- the storm's first moment the player is past 10:00 -- a player
	-- reaching 10:00 mid-storm joins it then, as StormGoal.setPresent --
	-- with goalMinutes x M of the furthest sea then.
	local stormWindow: any = nil
	local windowStart = -math.huge
	local function inStorm(): boolean
		if storms == nil then
			return false
		end
		while nextStorm <= t do
			stormStart = nextStorm
			nextStorm = stormStart + uniform(storms.everyMin, storms.everyMax) * 60
			stormWindow = nil
			table.insert(result.stormStarts, stormStart)
		end
		local on = t < stormStart + storms.duration * 60 and t >= quietUntil()
		if on and windowStart ~= stormStart then
			windowStart = stormStart
			local m = data.seaUnlocked
			stormWindow = {
				start = stormStart,
				opened = t,
				sea = m,
				sales = 0,
				goal = storms.goalMinutes * Economy.incomePerMinute(m, cfg),
				reached = false,
			}
			table.insert(result.stormWindows, stormWindow)
		end
		return on
	end
	-- The market event: every `every` minutes a shared resource of an open
	-- sea x `mult` for `duration` minutes (SPEC_SYSTEMS §7). In the
	-- reference by default (M2, owner's answer 29); its own generator, so
	-- turning it off leaves the storms' schedule as it is.
	local market = if server.marketEvent == false
		then nil
		elseif server.marketEvent ~= nil then server.marketEvent
		else ReferenceModel.marketOptions(cfg)
	-- The run's config with this variant's market event numbers.
	local marketCfg = cfg
	if market then
		marketCfg = table.clone(cfg)
		marketCfg.market = table.clone(cfg.market)
		marketCfg.market.event =
			{ everyMinutes = market.every, durationMinutes = market.duration, multiplier = market.mult }
	end
	local marketRng = ReferenceModel.makeLcg(trialSeed * 104729 + 17)
	-- The server's own rule (Market: the clock, the candidates, the pick);
	-- the server's phase against the player's join is the first draw. Hour
	-- by hour: the 10:00 check by the hour's own moment (none before 10:00
	-- on the scenario's clock), the seas open to this player as at the next
	-- sale (a gate bought between the hour and that sale widens the list).
	local eventState = if market then Market.newEventState(marketRng, 0, marketCfg) else nil
	local function marketEventMult(seaId: number): number
		if market == nil or eventState == nil then
			return 1
		end
		while eventState.nextAt <= t do
			local at = eventState.nextAt
			local candidates = if at >= quietUntil()
				then Market.eventCandidates({ { playSeconds = math.huge, seaUnlocked = data.seaUnlocked } }, marketCfg)
				else {}
			if Market.advanceEvent(eventState, marketRng, at, candidates, marketCfg) then
				table.insert(result.marketEventStarts, {
					at = at,
					resourceId = eventState.resourceId,
					seaUnlocked = data.seaUnlocked,
				})
			end
		end
		if t < quietUntil() then
			return 1
		end
		return Market.eventMult(eventState, cfg.seas[seaId].resourceId, t, marketCfg)
	end
	local crowd = server.crowd or 1
	local barrels = server.barrels
	-- The run's config with this variant's barrels (they may differ from config's).
	local barrelCfg = nil
	if barrels then
		barrelCfg = table.clone(cfg)
		barrelCfg.barrels = barrels
	end
	-- Barrels draw from a generator of their own (S3): from serverRng they
	-- would shift the storms' schedule, and the variant's paired differences
	-- against run (b) would mix the storms' luck with the barrels.
	local barrelRng = ReferenceModel.makeLcg(trialSeed * 104729 + 13)
	local nextBarrel = if barrelCfg then Barrels.nextDelay(barrelRng, barrelCfg) else math.huge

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
		return Ships.fleetIncomePerMinute(data, cfg, itemDefs, priceOf)
	end

	-- Items (commit D, ReferenceModel.mergeAndEquip). equipVersion counts
	-- changes of what is worn and of classes, for the egg's cached
	-- expectation.
	local equipVersion = 0
	-- Finds handled (commit 5.5): the forge's kind change looks again when
	-- this or equipVersion moved.
	local holdVersion = 0
	-- The book's sections (commit G): counted rows found, by section, and
	-- the thresholds' minutes with the eggs of the sea opened by then.
	local bookTotal, bookFound, bookCounted = {}, {}, {}
	for seaId = 1, cfg.launchLastSea do
		local found, total = Catalog.progress(data, seaId, itemDefs, cfg)
		bookTotal[seaId], bookFound[seaId] = total, found
		result.catalogThresholds[seaId] = {}
	end
	for itemId, entry in data.catalog do
		for _, variant in Items.VARIANTS do
			if entry[variant] then
				bookCounted[`{itemId}.{variant}`] = true
			end
		end
	end
	local function noteBook(itemId: string)
		local def = itemDefs[itemId]
		local seaId = def and def.seaId
		local entry = data.catalog[itemId]
		if entry == nil or bookTotal[seaId] == nil then
			return
		end
		for _, variant in Items.VARIANTS do
			local rowKey = `{itemId}.{variant}`
			if entry[variant] and not bookCounted[rowKey] then
				bookCounted[rowKey] = true
				if Catalog.counted(def, variant, cfg) then
					bookFound[seaId] += 1
					for _, threshold in ReferenceModel.catalogThresholds(cfg) do
						local marks = result.catalogThresholds[seaId]
						local pct = math.floor(threshold * 100 + 0.5)
						if
							CatalogRewards.reached(bookFound[seaId], bookTotal[seaId], pct)
							and marks[threshold] == nil
						then
							marks[threshold] = { minute = t / 60, eggs = result.eggsOpenedByEggSea[seaId] or 0 }
						end
					end
					-- The section rewards (commit H): the coins into the
					-- reference's own purse, by the sea they arrive in.
					local granted = CatalogRewards.grantDue(data, cfg, itemDefs, {
						rng = rng,
						cfg = cfg,
						eggs = eggDefs,
						items = itemDefs,
						now = t,
						seaId = data.seaUnlocked,
					})
					for _, given in granted do
						data.coins -= given.coins
						coins += given.coins
						local m = data.seaUnlocked
						result.catalogValue[m] = (result.catalogValue[m] or 0) + given.coins
						result.income[m] = (result.income[m] or 0) + given.coins
					end
				end
			end
		end
	end
	-- Finds left in the hold that rank for a slot (Items.slotFor): their
	-- replacement waits for a ship at sea to dock.
	local waiting: { [string]: boolean } = {}
	local function mergeAndEquip(itemId: string)
		holdVersion += 1
		noteBook(itemId)
		local changed, touched, rainbows = ReferenceModel.mergeAndEquip(data, itemId, cfg, itemDefs, t)
		noteBook(itemId)
		-- What a replacement sent back may merge where it lands too.
		for id in touched do
			noteBook(id)
		end
		if changed then
			equipVersion += 1
		end
		if rainbows > 0 and result.firstRainbowSea == nil then
			result.firstRainbowSea = data.seaUnlocked
			result.firstRainbowMinute = t / 60
		end
		-- Each item handled -- the find and what a replacement sent back --
		-- waits for a dock if it still ranks for a slot.
		for id in touched do
			local wait = false
			for _, variant in Items.VARIANTS do
				if Items.count(data, id, variant) > 0 and Items.slotFor(data, id, variant, cfg, itemDefs) ~= nil then
					wait = true
				end
			end
			waiting[id] = if wait then true else nil
		end
	end
	-- New empty slots (a rebuild, the second boat): every find in the hold
	-- is offered again, as «Надеть» would offer it.
	local function equipAll()
		local ids = {}
		for itemId, entry in data.inventory do
			if entry.normal + entry.gold + entry.rainbow > 0 then
				table.insert(ids, itemId)
			end
		end
		table.sort(ids)
		for _, itemId in ids do
			mergeAndEquip(itemId)
		end
	end
	-- As a returning ship docks: the finds that wait for it go on.
	local function equipHold()
		local ids = {}
		for itemId in waiting do
			table.insert(ids, itemId)
		end
		table.sort(ids)
		for _, itemId in ids do
			mergeAndEquip(itemId)
		end
	end
	local function ctxAt(seaId: number)
		return { rng = rng, cfg = cfg, eggs = eggDefs, items = itemDefs, now = t, seaId = seaId }
	end
	-- Opens `count` eggs of `eggId` with the game's roll (luck from boosts
	-- and cooks, pity, the golden drop) and puts the finds on.
	local function openEggs(eggId: string, count: number)
		local egg = eggDefs[eggId]
		for _ = 1, count do
			local rolled = EggShop.roll(data, egg, rng, cfg, t, itemDefs)
			result.eggsOpened += 1
			local m = data.seaUnlocked
			result.eggsOpenedBySea[m] = (result.eggsOpenedBySea[m] or 0) + 1
			result.eggsOpenedByEggSea[egg.seaId] = (result.eggsOpenedByEggSea[egg.seaId] or 0) + 1
			mergeAndEquip(rolled.itemId)
		end
	end
	-- A random item at least `minRarity` of sea `seaId`'s basic pool (a
	-- chest's item, the monkey's find), put on.
	local function grantItem(minRarity: string, seaId: number)
		local _, granted = Rewards.grant(data, { kind = "randomItem", minRarity = minRarity }, ctxAt(seaId))
		for _, part in granted do
			mergeAndEquip(part.itemId)
		end
	end
	local function grantLuck(mult: number, minutes: number)
		Rewards.grant(data, { kind = "boost", boost = "luck", mult = mult, durationMinutes = minutes }, ctxAt(1))
	end

	local function note(text: string)
		if opts.log ~= nil then
			table.insert(opts.log, string.format("%s %.3f", text, t))
		end
	end

	local function depart(ship)
		local sea = Ships.routeSea(data, ship, cfg)
		note(`depart {sea}`)
		if result.twoEnginesMinute == nil and data.seaUnlocked >= 7 then
			local engines = 0
			for _, each in ships do
				engines += if Ships.hasEngine(each, itemDefs) then 1 else 0
			end
			if engines >= 2 then
				local gate7 = data.stats.seaEnteredAt[Boss.enteredKey(7)] or t
				result.twoEnginesMinute = (t - gate7) / 60
			end
		end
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
			local V = Ships.cargoUnits(data, ship, sea, cfg, itemDefs) * cfg.seas[sea].baseValue
			result.auroraExpected += (mutationMult - 1) * perValue * V
		end
		local duration = Ships.duration(data, ship, sea, cfg, itemDefs)
		local eventMult = 1
		local departAt = t
		if events and storms ~= nil then
			local storming = inStorm()
			local waitShare = storms.waitShare
			if not storming and waitShare ~= nil and t >= quietUntil() and nextStorm - t < waitShare * duration then
				-- Waits at the dock for the next storm and leaves in it.
				departAt = nextStorm
				result.stormWaits += 1
				result.stormWaitSeconds += nextStorm - t
				storming = true
			end
			if storming then
				eventMult = storms.eventMult
				result.stormDepartures += 1
				table.insert(result.stormDepartureTimes, departAt)
			end
		end
		if events then
			local rolled = VoyageEvents.roll(rng, chestPity, cfg, mutationMult, eventMult)
			chestPity = rolled.chestPityNext
			event = rolled.outcome
		end
		local stormPart = ReferenceModel.stormPart(event, eventMult)
		-- departedAt and duration as the game's voyage has them, so
		-- Ships.state / Ships.atDock read the reference's ships too.
		ship.voyage = {
			sea = sea,
			departedAt = departAt,
			cargo = Ships.cargoUnits(data, ship, sea, cfg, itemDefs),
			duration = duration,
			returnAt = departAt + duration,
			event = event,
			stormPart = stormPart,
		}
		-- The fleet's return of this sea's resource: every ship sailing
		-- there, its cargo as it would leave now.
		local round = 0
		for _, other in ships do
			if Ships.routeSea(data, other, cfg) == sea then
				round += Ships.cargoUnits(data, other, sea, cfg, itemDefs)
			end
		end
		local m = data.seaUnlocked
		result.fleetReturn[m] = math.max(result.fleetReturn[m] or 0, round)
		if eventMult > 1 then
			result.stormFleetReturn[m] = math.max(result.stormFleetReturn[m] or 0, round)
		end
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
			grantItem(reward.minRarity, due)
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
		local crowded = crowd > 1 and cfg.seas[s].marketScope == "server"
		local revenue, newS =
			Market.sell(S[s], if crowded then sale.qty * crowd else sale.qty, cfg.seas[s].baseValue, K)
		if crowded then
			revenue /= crowd
		end
		S[s] = newS
		local plain = revenue * sale.mult
		local boost = saleBoost()
		revenue = plain * boost
		local m = data.seaUnlocked
		local eventMult = marketEventMult(s)
		if eventMult > 1 then
			result.marketEventValue[m] = (result.marketEventValue[m] or 0) + revenue * (eventMult - 1)
			revenue *= eventMult
		end
		if server.friendsMult ~= nil and t >= quietUntil() then
			revenue *= server.friendsMult
		end
		local stormCoins = ReferenceModel.stormSaleCoins(revenue, sale.mult, sale.stormPart or 0)
		if stormCoins > 0 then
			result.stormValue[m] = (result.stormValue[m] or 0) + stormCoins
		end
		coins += revenue
		result.income[m] = (result.income[m] or 0) + revenue
		if inStorm() and stormWindow ~= nil then
			stormWindow.sales += revenue
			if not stormWindow.reached and stormWindow.sales >= stormWindow.goal then
				-- The goal reached: the silver egg of the furthest sea, as
				-- StormService gives it (RewardService, data.seaUnlocked).
				stormWindow.reached = true
				result.stormGoalEggs += 1
				openEggs(Rewards.eggIdFor(m, "silver", eggDefs), 1)
			end
		end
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
	local holdSales = storms ~= nil and storms.holdSales == true
	local function sellDue()
		local i = 1
		while i <= #sales do
			if sales[i].at <= t then
				if holdSales and t >= quietUntil() and not inStorm() then
					-- Held at the warehouse until the next storm starts.
					sales[i].at = nextStorm
					i += 1
				else
					sell(table.remove(sales, i))
				end
			else
				i += 1
			end
		end
	end

	-- When a sea's boss opens, as the game's Boss.openAt, with the sea-2
	-- boss's floor (11:00 of the scenario's clock) moved by the reference's
	-- sea-1 lag behind the scenario's gate 2.
	local function bossOpenAt(def): number?
		return Boss.openAt(data, def, cfg, math.max(0, (gate2At or 0) - ReferenceModel.SCENARIO_GATE2_SECONDS))
	end
	-- Without the boarders' boss damage (the report's comparison, commit
	-- 5.2): the check counts the bare fleet power.
	local noDamage = opts.bossDamage == false
	local function effective(): number
		return if noDamage then Items.fleetPower(data, itemDefs, cfg) else Boss.effectivePower(data, cfg, itemDefs)
	end
	local bossesBeaten: { [string]: boolean } = {}
	local eggBurst = { at = -1, count = 0 }
	-- The lowest open boss not beaten yet, or nil.
	local function openBoss(): (string?, any)
		local found, foundDef = nil, nil
		for bossId, def in cfg.bosses do
			if def.seaId ~= nil and not bossesBeaten[bossId] and (foundDef == nil or def.seaId < foundDef.seaId) then
				local at = bossOpenAt(def)
				if at ~= nil and t >= at then
					found, foundDef = bossId, def
				end
			end
		end
		return found, foundDef
	end
	-- Every open boss the fleet is strong enough for: its first win (coins
	-- V = 10 M of its sea and a rare find of it, worn). One day: no repeats.
	local function fightBossesNow()
		if not fightBosses then
			return
		end
		while true do
			local bossId, def = openBoss()
			if bossId == nil then
				return
			end
			local need = Boss.requiredPower(def, cfg, itemDefs)
			if effective() < need then
				return
			end
			if ReferenceModel.decidedByDamage(data, need, cfg, itemDefs) then
				result.bossWonByDamage[def.seaId] = true
			end
			if ReferenceModel.decidedBySkill(data, need, cfg, itemDefs) then
				result.bossWonBySkill[def.seaId] = true
			end
			bossesBeaten[bossId] = true
			note(`boss {bossId}`)
			local m = data.seaUnlocked
			-- The game's chest (Boss.reward): its coins to the reference's
			-- own count, its find granted and worn.
			local value = 0
			for _, part in Boss.reward(bossId, def, cfg).rewards do
				if part.kind == "coins" then
					value += part.amount
				else
					local _, granted = Rewards.grant(data, part, ctxAt(def.seaId))
					for _, given in granted do
						mergeAndEquip(given.itemId)
					end
				end
			end
			coins += value
			result.bossValue[m] = (result.bossValue[m] or 0) + value
			result.income[m] = (result.income[m] or 0) + value
			local entered = data.stats.seaEnteredAt[Boss.enteredKey(def.seaId)]
			result.bossWinMinute[def.seaId] = (t - entered) / 60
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
			if before > 0 then
				result.itemShareAtGate[m] = 1 - Ships.fleetIncomePerMinute(data, cfg, {}, priceOf) / before
			end
			-- The captains' share of the fleet's income at the gate (commit
			-- 5.4): the fleet's income with them over without them.
			if before > 0 then
				local noCaptains = {}
				for id, def in itemDefs do
					if def.kind ~= Captains.KIND then
						noCaptains[id] = def
					end
				end
				result.captainShareAtGate[m] = 1 - Ships.fleetIncomePerMinute(data, cfg, noCaptains, priceOf) / before
			end
			-- The worn pets' bonuses at the gate (commit 5.3).
			result.petsAtGate[m] = {
				coins = Pets.coinMult(data, itemDefs, cfg) - 1,
				luck = Pets.luckMult(data, itemDefs, cfg) - 1,
			}
			for itemId, entry in data.inventory do
				for _, variant in Items.VARIANTS do
					if
						entry[variant] > 0
						and (
							Items.mergePlan(data, itemId, variant, cfg) ~= nil
							or Items.bestSlotAtDock(data, itemId, variant, cfg, itemDefs, t) ~= nil
							or Pets.bestSlot(data, itemId, variant, cfg, itemDefs) ~= nil
						)
					then
						result.missedAtGate += 1
					end
				end
			end
			-- Whether sea m's boss had opened by its next gate.
			local seaBoss = cfg.seas[m].bossId and cfg.bosses[cfg.seas[m].bossId]
			if seaBoss ~= nil then
				local opens = bossOpenAt(seaBoss)
				result.bossOpenBeforeGate[m] = opens ~= nil and opens <= t
			end
			local boostBefore = saleBoost()
			data.seaUnlocked = m + 1
			data.stats.seaEnteredAt[Boss.enteredKey(m + 1)] = t
			SeaEvents.markReady(data, m + 1, cfg)
			grantSeaEvent()
			local after = income()
			if before > 0 then
				result.minIncomeRatio = math.min(result.minIncomeRatio, after / before)
				result.minIncomeRatioBoosted =
					math.min(result.minIncomeRatioBoosted, after * saleBoost() / (before * boostBefore))
			end
			seaStart = t
			-- A new pet slot (gates 3, 6, 9; commit 5.3): «Надеть» offers the
			-- hold's pets again, and what «Надеть» answered before is stale
			-- (the forge's caches, commit 5.5).
			if Pets.slotCount(m + 1, cfg) > Pets.slotCount(m, cfg) then
				equipVersion += 1
				equipAll()
			end
			if data.seaUnlocked == 2 then
				gate2At = t
				local second = { class = ProfileSchema.FIRST_SHIP_CLASS, equipped = {}, crew = {} }
				table.insert(ships, second)
				data.ships.ship_2 = second
				data.docks = 2
				equipVersion += 1
				equipAll()
				depart(second)
			end
		end
	end

	-- The basic egg's expected rise (ReferenceModel.eggGainRel), cached
	-- until what is worn, a class or the luck changes: levels multiply an
	-- item's share alike, and market prices move a ship's share of the
	-- fleet's income little.
	local eggCache = { version = -1, eggId = "", luck = 0, rel = 0 }
	local function eggGainRel(egg): number
		local luck = EggShop.luck(data, t, cfg, itemDefs)
		if eggCache.version ~= equipVersion or eggCache.eggId ~= egg.id or eggCache.luck ~= luck then
			local rel = ReferenceModel.eggGainRel(data, egg, cfg, itemDefs, function(ship)
				return Ships.incomePerMinute(data, ship, cfg, itemDefs, priceOf)
			end, t)
			eggCache = { version = equipVersion, eggId = egg.id, luck = luck, rel = rel }
		end
		return eggCache.rel
	end
	local powerCache = { version = -1, eggId = "", luck = 0, gain = 0 }
	local function eggPower(egg): number
		local luck = EggShop.luck(data, t, cfg, itemDefs)
		if powerCache.version ~= equipVersion or powerCache.eggId ~= egg.id or powerCache.luck ~= luck then
			powerCache = {
				version = equipVersion,
				eggId = egg.id,
				luck = luck,
				gain = ReferenceModel.eggPowerGain(data, egg, cfg, itemDefs, t, noDamage),
			}
		end
		return powerCache.gain
	end
	local function spent(m: number, kind: string, cost: number)
		local entry = result.spend[m]
		if entry == nil then
			entry = { levels = 0, classes = 0, eggs = 0, shipyard = 0, tavern = 0, forge = 0 }
			result.spend[m] = entry
		end
		entry[kind] += cost
	end

	-- The tavern (commit 5.4): a window of three offers every
	-- tavern.refreshSeconds of play, rolled on its own generator so it
	-- doesn't spend the trajectory's main stream.
	-- Its clock: the play's minutes from a random point of a window, a
	-- window ahead of the profile's 0, so the first window comes at gate 4
	-- as in the game (the tick rolls one as soon as the tavern opens).
	local tavernRng = ReferenceModel.makeLcg(trialSeed * 6113 + 29)
	local tavernPhase = (1 + tavernRng:NextNumber()) * cfg.tavern.refreshSeconds
	local function tavernOffers()
		if Tavern.isOpen(data, cfg) then
			Tavern.refresh(data, t + tavernPhase, tavernRng, cfg)
		end
	end

	-- The forge (commit 5.5; stage 3 plan, 5.5): its targets by item, kept
	-- (static data).
	local useForge = opts.forge ~= false
	local kindTargetsOf: { [string]: { string } } = {}
	local function kindTargets(itemId: string): { string }
		local list = kindTargetsOf[itemId]
		if list == nil then
			list = Forge.kindTargets(itemId, cfg, itemDefs)
			kindTargetsOf[itemId] = list
		end
		return list
	end
	local rarityTargetOf: { [string]: string | false } = {}
	local function rarityTarget(itemId: string): string?
		local target = rarityTargetOf[itemId]
		if target == nil then
			target = Forge.rarityTarget(itemId, cfg, itemDefs) or false
			rarityTargetOf[itemId] = target
		end
		return if target then target else nil
	end
	-- Where «Надеть» would put a result and what it adds: fleet income a
	-- minute, then fleet power. Ship items only: the model leaves pets as
	-- results out (a slower reference, an upper bound of time).
	local function resultGain(
		itemId: string,
		variant: string,
		baseIncome: number,
		basePower: number
	): (number, number, string?, string?)
		if itemDefs[itemId].kind == Pets.KIND then
			return 0, 0, nil, nil
		end
		local shipId, slotId = Items.slotFor(data, itemId, variant, cfg, itemDefs)
		if shipId == nil or slotId == nil then
			return 0, 0, nil, nil
		end
		local ship = data.ships[shipId]
		local was = ship.equipped[slotId]
		ship.equipped[slotId] = { id = itemId, variant = variant }
		local gainIncome = income() - baseIncome
		local gainPower = Items.fleetPower(data, itemDefs, cfg) - basePower
		ship.equipped[slotId] = was
		return gainIncome, gainPower, shipId, slotId
	end
	-- A copy «Надеть» finds no place for (pets: no pet slot it beats).
	-- «Надеть» reads only what is worn and the classes, so the answer
	-- holds until equipVersion moves.
	local idleSeen: { [string]: boolean } = {}
	local idleVersion = -1
	local function idle(itemId: string, variant: string): boolean
		if idleVersion ~= equipVersion then
			idleSeen, idleVersion = {}, equipVersion
		end
		local key = `{itemId}.{variant}`
		local known = idleSeen[key]
		if known ~= nil then
			return known
		end
		local answer = if itemDefs[itemId].kind == Pets.KIND
			then Pets.bestSlot(data, itemId, variant, cfg, itemDefs) == nil
			else Items.slotFor(data, itemId, variant, cfg, itemDefs) == nil
		idleSeen[key] = answer
		return answer
	end
	-- Groups whose every target found no slot, at the equipVersion of the
	-- look: none can till something worn changes.
	local noTarget: { [string]: number } = {}
	-- «Надеть»'s slot for a result, kept until equipVersion moves.
	local slotSeen: { [string]: { string } | false } = {}
	local slotVersion = -1
	local function slotOf(itemId: string, variant: string): (string?, string?)
		if slotVersion ~= equipVersion then
			slotSeen, slotVersion = {}, equipVersion
		end
		local key = `{itemId}.{variant}`
		local known = slotSeen[key]
		if known == nil then
			local shipId, slotId = Items.slotFor(data, itemId, variant, cfg, itemDefs)
			known = if shipId ~= nil and slotId ~= nil then { shipId, slotId } else false
			slotSeen[key] = known
		end
		if known then
			return known[1], known[2]
		end
		return nil, nil
	end
	-- The hold's item ids in order, kept until a find is handled.
	local holdIdsSeen: { string } = {}
	local holdIdsVersion = -1
	local function holdIds(): { string }
		if holdIdsVersion ~= holdVersion then
			holdIdsSeen = {}
			for itemId in data.inventory do
				table.insert(holdIdsSeen, itemId)
			end
			table.sort(holdIdsSeen)
			holdIdsVersion = holdVersion
		end
		return holdIdsSeen
	end
	-- The kind change, free: copies in the hold «Надеть» found no slot
	-- for, three of one sea, rarity and variant (no captains), into the
	-- item «Надеть» would put with the most income, then fleet power; the
	-- most numerous copies given first. Again until none helps. Runs when
	-- the hold or what is worn changed since its last look.
	local forgeLooked = -1
	local function forgeKinds()
		if not useForge or not Forge.isOpen(data, cfg) or forgeLooked == holdVersion + equipVersion then
			return
		end
		for _ = 1, 100 do
			local groups, keys = {}, {}
			local ids = {}
			for itemId in data.inventory do
				table.insert(ids, itemId)
			end
			table.sort(ids)
			-- Copies by group first (counts only): «Надеть» is asked only in a
			-- group with enough copies.
			local totals = {}
			for _, itemId in ids do
				if #kindTargets(itemId) > 0 then
					local def = itemDefs[itemId]
					for _, variant in Items.VARIANTS do
						local key = `{def.seaId}|{def.rarity}|{variant}`
						totals[key] = (totals[key] or 0) + Items.count(data, itemId, variant)
					end
				end
			end
			for _, itemId in ids do
				for _, variant in Items.VARIANTS do
					local count = Items.count(data, itemId, variant)
					local def = itemDefs[itemId]
					if
						count > 0
						and #kindTargets(itemId) > 0
						and (totals[`{def.seaId}|{def.rarity}|{variant}`] or 0) >= cfg.forge.kindInputs
						and idle(itemId, variant)
					then
						local key = `{def.seaId}|{def.rarity}|{variant}`
						local group = groups[key]
						if group == nil then
							group = { variant = variant, copies = {}, total = 0, first = itemId, seaId = def.seaId }
							groups[key] = group
							table.insert(keys, key)
						end
						table.insert(group.copies, { itemId = itemId, count = count })
						group.total += count
					end
				end
			end
			local changed = false
			for _, key in keys do
				local group = groups[key]
				if group.total >= cfg.forge.kindInputs and noTarget[key] ~= equipVersion then
					local best, bestIncome, bestPower = nil, 0, 0
					local baseIncome, basePower = income(), Items.fleetPower(data, itemDefs, cfg)
					for _, targetId in kindTargets(group.first) do
						local gainIncome, gainPower, shipId = resultGain(targetId, group.variant, baseIncome, basePower)
						if
							shipId ~= nil
							and (gainIncome > bestIncome or (gainIncome == bestIncome and gainPower > bestPower))
						then
							best, bestIncome, bestPower = targetId, gainIncome, gainPower
						end
					end
					if best == nil then
						noTarget[key] = equipVersion
					else
						table.sort(group.copies, function(a, b)
							if a.count ~= b.count then
								return a.count > b.count
							end
							return a.itemId < b.itemId
						end)
						local inputs = {}
						for _, copy in group.copies do
							for _ = 1, copy.count do
								if #inputs < cfg.forge.kindInputs then
									table.insert(inputs, copy.itemId)
								end
							end
						end
						local ok = Forge.reforge(data, inputs, group.variant, best, cfg, itemDefs)
						assert(ok, `the reference's kind change into {best} refused`)
						result.forgeKinds += 1
						if group.seaId < data.seaUnlocked then
							result.forgeKindsPastSea += 1
						end
						note(`forge kind {best}`)
						mergeAndEquip(best)
						changed = true
						break
					end
				end
			end
			if not changed then
				break
			end
		end
		forgeLooked = holdVersion + equipVersion
	end

	local function tryPurchases(returning)
		tavernOffers()
		forgeKinds()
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
				-- The tavern's captains (commit 5.4): each offer by the gain
				-- where «Надеть» would put it.
				if Tavern.isOpen(data, cfg) then
					for _, offer in data.tavern.offers do
						if not offer.bought then
							local shipId, slotId = Items.slotFor(data, offer.itemId, "normal", cfg, itemDefs)
							if shipId ~= nil and slotId ~= nil then
								local ship = data.ships[shipId]
								local was = ship.equipped[slotId]
								consider("tavern", Tavern.price(offer.itemId, data, cfg, itemDefs), function()
									ship.equipped[slotId] = { id = offer.itemId, variant = "normal" }
								end, function()
									ship.equipped[slotId] = was
								end, offer)
							end
						end
					end
				end
				-- The forge's rarity up (commit 5.5): each hold copy with a
				-- step, by the gain where «Надеть» would put the result
				-- (ship items, as resultGain).
				if useForge and Forge.isOpen(data, cfg) then
					for _, itemId in holdIds() do
						local target = rarityTarget(itemId)
						if target ~= nil and itemDefs[target].kind ~= Pets.KIND then
							for _, variant in Items.VARIANTS do
								-- The price first: the step is dear, most copies are out
								-- of reach and need no «Надеть».
								local price = if Items.count(data, itemId, variant) > 0
									then Forge.rarityPrice(itemId, variant, data, cfg, itemDefs) :: number
									else math.huge
								local shipId, slotId = nil, nil
								if coins >= price then
									shipId, slotId = slotOf(target, variant)
								end
								if shipId ~= nil and slotId ~= nil then
									local ship = data.ships[shipId]
									local was = ship.equipped[slotId]
									consider("forgeRarity", price, function()
										ship.equipped[slotId] = { id = target, variant = variant }
									end, function()
										ship.equipped[slotId] = was
									end, { from = itemId, itemId = target, variant = variant })
								end
							end
						end
					end
				end
				-- The shipyard's engine (commit 5.6b): into the first empty
				-- engine slot, one a slot of the fleet.
				local engineGoods = cfg.shipyard.goods.engine_s7_common
				if
					engineGoods ~= nil
					and Slots.fleetCount(data, "engine", cfg) > 0
					and Shipyard.goodsBlocker(data, engineGoods, cfg, itemDefs) == nil
				then
					local shipId, slotId = Shipyard.emptySlot(data, "engine", cfg)
					local target = data.ships[shipId :: string]
					consider("shopEngine", Shipyard.goodsPrice(engineGoods, data, cfg), function()
						target.equipped[slotId :: string] = { id = engineGoods.itemId, variant = "normal" }
					end, function()
						target.equipped[slotId :: string] = nil
					end, { ship = target, slotId = slotId })
				end
				-- The furthest sea's basic egg, at the shop's price.
				local egg = eggDefs[`egg_s{m}_basic`]
				if buyEggs and egg ~= nil and egg.inShop then
					local price = EggShop.price(egg, data, cfg)
					-- The expectation only when the egg is affordable, and not
					-- while a find that raises the income waits for a ship.
					local d = if coins >= price
							and not ReferenceModel.waitingRaisesIncome(data, waiting, cfg, itemDefs)
						then inc * eggGainRel(egg)
						else 0
					if d > 0 then
						local gain = oldTime - (remaining + price) / (inc + d)
						if gain > 0 and (best == nil or gain > best.gain) then
							best = { kind = "egg", cost = price, gain = gain, arg = egg }
						end
					end
					-- An egg for an open boss (commit E): one purchase of the N
					-- eggs that reach its requirement, paid back by its coins;
					-- bought one egg at a time while that purchase passes.
					-- Not while a find in the hold that raises the power waits
					-- for a ship at sea: the power is counted from what is worn,
					-- and each egg would look as short as the last.
					local bossId, def = openBoss()
					if
						fightBosses
						and bossId ~= nil
						and coins >= price
						and not ReferenceModel.waitingRaisesPower(data, waiting, cfg, itemDefs)
					then
						local need = Boss.requiredPower(def, cfg, itemDefs)
						local power = effective()
						local per = eggPower(egg)
						if power < need and per > 0 then
							local n = math.ceil((need - power) / per)
							local paid = 0
							for _, part in Boss.reward(bossId, def, cfg).rewards do
								if part.kind == "coins" then
									paid += part.amount
								end
							end
							local gain = oldTime - (remaining + n * price - paid) / (inc + n * d)
							if gain > 0 and (best == nil or gain > best.gain) then
								best = { kind = "bossEgg", cost = price, gain = gain, arg = egg }
							end
						end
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
				spent(m, "levels", best.cost)
			elseif best.kind == "speed" then
				best.arg.speed += 1
				spent(m, "levels", best.cost)
			elseif best.kind == "tavern" then
				best.arg.bought = true
				Items.add(data, best.arg.itemId, "normal")
				mergeAndEquip(best.arg.itemId)
				note(`tavern {best.arg.itemId}`)
				spent(m, "tavern", best.cost)
				result.tavernBought += 1
			elseif best.kind == "forgeRarity" then
				local arg = best.arg
				-- The game's own action; the reference keeps its coins in
				-- `coins` (paid above), so the profile holds just the price.
				local held = data.coins
				data.coins = best.cost
				local ok = Forge.upRarity(data, arg.from, arg.variant, cfg, itemDefs)
				assert(ok and data.coins == 0, `the reference's rarity up of {arg.from} refused`)
				data.coins = held
				mergeAndEquip(arg.itemId)
				note(`forge rarity {arg.itemId}`)
				spent(m, "forge", best.cost)
				result.forgeRarity += 1
			elseif best.kind == "shopEngine" then
				best.arg.ship.equipped[best.arg.slotId] = { id = "engine_s7_common", variant = "normal" }
				data.shipyard.enginesBought = Shipyard.bought(data, "engine") + 1
				Catalog.mark(data, "engine_s7_common", "normal")
				noteBook("engine_s7_common")
				result.enginesBoughtAtShipyard += 1
				equipVersion += 1
				note("shipyard engine")
				spent(m, "shipyard", best.cost)
			elseif best.kind == "egg" or best.kind == "bossEgg" then
				note(`{if best.kind == "bossEgg" then "bossegg" else "egg"} {best.arg.id}`)
				spent(m, "eggs", best.cost)
				result.eggsBought[m] = (result.eggsBought[m] or 0) + 1
				if best.kind == "bossEgg" then
					result.bossEggs[m] = (result.bossEggs[m] or 0) + 1
				else
					-- Shop eggs bought at one instant (commit 5.1's review): the
					-- guard holds them while a find waits, and a docking ship
					-- releases the coins saved meanwhile at once.
					eggBurst.count = if eggBurst.at == t then eggBurst.count + 1 else 1
					eggBurst.at = t
					if eggBurst.count > result.eggBurst.count then
						result.eggBurst = { count = eggBurst.count, sea = m, minute = t / 60 }
					end
				end
				openEggs(best.arg.id, 1)
				fightBossesNow()
			else
				best.arg.class = target
				equipVersion += 1
				-- The new class's empty slots (Shipyard.rebuild keeps what is worn).
				equipAll()
				note(`rebuild {target}`)
				spent(m, "classes", best.cost)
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
		local value = ReferenceModel.giftValue(gift, m, giftRng, cfg, {
			eggs = function(tier: string, count: number)
				openEggs(Rewards.eggIdFor(m, tier, eggDefs), count)
			end,
			item = function(minRarity: string)
				grantItem(minRarity, m)
			end,
			luck = grantLuck,
			coinsBoost = function(mult: number, minutes: number)
				giftBoostUntil = t + minutes * 60
				giftBoostMult = mult
			end,
		})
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
	data.ships.ship_1 = first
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
		if nextBarrel < math.min(giftAt, saleAt, nextAt) then
			-- A barrel (SPEC_SYSTEMS §8): this player alone takes every one.
			t = nextBarrel
			data.stats.playSeconds = t
			nextBarrel = t + Barrels.nextDelay(barrelRng, barrelCfg)
			if t >= quietUntil() then
				local m = data.seaUnlocked
				result.firstBarrelAt = result.firstBarrelAt or t
				-- The same roll as BarrelService's (M of the furthest sea).
				local reward = Barrels.roll(barrelRng, m, barrelCfg)
				if reward.kind == "egg" then
					result.barrelEggs += 1
					openEggs(Rewards.eggIdFor(m, "basic", eggDefs), 1)
				else
					local value = reward.amount
					coins += value
					result.barrelValue[m] = (result.barrelValue[m] or 0) + value
					result.income[m] = (result.income[m] or 0) + value
				end
				sellDue()
				fightBossesNow()
				checkGate()
				tryPurchases(nil)
			end
		elseif giftAt <= saleAt and giftAt <= nextAt then
			t = math.max(t, giftAt)
			data.stats.playSeconds = t
			grantGift()
			sellDue()
			fightBossesNow()
			checkGate()
			tryPurchases(nil)
		elseif saleAt <= nextAt then
			t = math.max(t, saleAt)
			data.stats.playSeconds = t
			sellDue()
			fightBossesNow()
			checkGate()
			tryPurchases(nil)
		else
			t = nextAt
			data.stats.playSeconds = t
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
					table.insert(sales, {
						at = t + (j - 1) * 60,
						sea = voyage.sea,
						qty = qty,
						mult = mult,
						stormPart = voyage.stormPart,
					})
				end
			end
			if isChestOutcome(voyage.event) then
				local V = voyage.cargo * cfg.seas[voyage.sea].baseValue
				local content = Chests.open(voyage.event, V, rng, cfg)
				local value = 0
				-- The ship is back at its dock: a replacement can go on it.
				ship.voyage = nil
				if content.kind == "coins" then
					value = content.coins
				elseif content.kind == "egg" then
					-- The voyage's sea's egg, opened as the game does
					-- (Rewards.eggIdFor; commit D), its finds put on.
					openEggs(Rewards.eggIdFor(voyage.sea, content.tier, eggDefs), content.count or 1)
				elseif content.kind == "item" then
					grantItem(content.minRarity, voyage.sea)
				elseif content.kind == "coins_boost" then
					boostUntil = t + content.durationMinutes * 60
					boostMult = content.multiplier
				elseif content.kind == "luck_boost" then
					grantLuck(content.multiplier, content.durationMinutes)
				end
				coins += value
				local m = data.seaUnlocked
				result.chestValue[m] = (result.chestValue[m] or 0) + value
				result.stormValue[m] = (result.stormValue[m] or 0) + value * (voyage.stormPart or 0)
				result.income[m] = (result.income[m] or 0) + value
			end
			-- Docked: the hold's finds that wait for this ship go on.
			ship.voyage = nil
			equipHold()
			grantSeaEvent()
			sellDue()
			fightBossesNow()
			checkGate()
			tryPurchases(ship)
			depart(ship)
		end
	end
	result.serverQuietUntil = quietUntil()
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

-- The median of a sea's minutes over `trials` trajectories, one that never
-- opened the sea's gate counting as never (math.huge): §11 sim 8's measure,
-- shared by run and by tools/sim/RunSlow.luau, which gathers its
-- trajectories from pieces run apart (trajectory i is seed seedBase + i in
-- any piece).
function ReferenceModel.paddedMedian(trajectories: { any }, seaIndex: number, trials: number): number
	local padded = {}
	for _, trajectory in trajectories do
		local minutes = trajectory.seaMinutes[seaIndex]
		if minutes ~= nil then
			table.insert(padded, minutes)
		end
	end
	for _ = #padded + 1, trials do
		table.insert(padded, math.huge)
	end
	return ReferenceModel.spreadOf(padded).median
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
	-- income by sea; eggs opened, eggs bought and coins spent (levels,
	-- classes, eggs) by sea, the worn items' share of income at each gate.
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
			eggsOpened = result.eggsOpened,
			eggsOpenedBySea = result.eggsOpenedBySea,
			catalogThresholds = result.catalogThresholds,
			catalogValue = result.catalogValue,
			bossValue = result.bossValue,
			bossWinMinute = result.bossWinMinute,
			bossWonByDamage = result.bossWonByDamage,
			bossWonBySkill = result.bossWonBySkill,
			captainShareAtGate = result.captainShareAtGate,
			bossOpenBeforeGate = result.bossOpenBeforeGate,
			bossEggs = result.bossEggs,
			fleetReturn = result.fleetReturn,
			stormFleetReturn = result.stormFleetReturn,
			eggBurst = result.eggBurst,
			firstRainbowSea = result.firstRainbowSea,
			firstRainbowMinute = result.firstRainbowMinute,
			twoEnginesMinute = result.twoEnginesMinute,
			enginesBoughtAtShipyard = result.enginesBoughtAtShipyard,
			tavernBought = result.tavernBought,
			forgeKinds = result.forgeKinds,
			forgeKindsPastSea = result.forgeKindsPastSea,
			forgeRarity = result.forgeRarity,
			petsAtGate = result.petsAtGate,
			missedAtGate = result.missedAtGate,
			eggsBought = result.eggsBought,
			spend = result.spend,
			itemShareAtGate = result.itemShareAtGate,
			barrelValue = result.barrelValue,
			barrelEggs = result.barrelEggs,
			marketEventValue = result.marketEventValue,
			stormDepartures = result.stormDepartures,
			stormWindows = result.stormWindows,
			stormStarts = result.stormStarts,
			marketEventStarts = result.marketEventStarts,
			stormValue = result.stormValue,
			stormGoalEggs = result.stormGoalEggs,
			-- When the server's events began reaching this trajectory (its
			-- 10:00 on the scenario's clock; math.huge without gate 2).
			serverQuietUntil = result.serverQuietUntil,
			firstBarrelAt = result.firstBarrelAt,
			stormDepartureTimes = result.stormDepartureTimes,
			stormWaits = result.stormWaits,
			stormWaitSeconds = result.stormWaitSeconds,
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
					stormShare = 0,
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
				sum.stormShare += if income > 0 then (result.stormValue[seaIndex] or 0) / income else 0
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
			stormShare = sum.stormShare / n,
			seaEventShare = sum.seaEventShare / n,
			allRebuiltShare = sum.allRebuilt / opts.trials,
			firstRebuildMinute = if #sum.firstRebuild > 0
				then ReferenceModel.spreadOf(sum.firstRebuild).median
				else nil,
			reached = sum.reached,
			paddedMedianMinutes = ReferenceModel.paddedMedian(trajectories, seaIndex, opts.trials),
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
