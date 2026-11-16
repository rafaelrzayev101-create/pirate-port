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
local Items = require("../../src/shared/logic/Items")
local Gates = require("../../src/shared/logic/Gates")
local Boss = require("../../src/shared/logic/Boss")
local Catalog = require("../../src/shared/logic/Catalog")
local CatalogRewards = require("../../src/shared/logic/CatalogRewards")
local Rewards = require("../../src/shared/logic/Rewards")
local FtueEvents = require("../../src/shared/logic/FtueEvents")
local SeaEvents = require("../../src/shared/logic/SeaEvents")
local Market = require("../../src/shared/logic/Market")
local EggShop = require("../../src/shared/logic/EggShop")
local Budget = require("../../src/shared/logic/Budget")
local config = require("../../src/shared/data/config")
local items = require("../../src/shared/data/items")
local eggs = require("../../src/shared/data/eggs")
local FtuePolicy = require("./FtuePolicy")

local Ftue = {}

-- Commit I: the catalog rewards any Ftue.simulate of the scenario's design
-- ("current": tuning candidates, crowds, the worst eggs, the book's
-- players) gave by 15:00 (the scenario's end). Zero means the run without
-- the rewards is this run itself: a check that grants nothing changes
-- neither the profile nor the stream. The comparison designs ("random",
-- "none") count apart, for information.
Ftue.catalogRewardsBy15 = 0
Ftue.catalogRewardsBy15Other = 0

local DT = 0.25
local MAX_SECONDS = 20 * 60
-- The scenario runs to 10:00 of play, past gate 3 (stage 3 plan, part 2,
-- decision 4): no egg of sea 2 before gate 3, none of sea 3 before 10:00.
local FTUE_END_SECONDS = 600
-- The scenario goes on to 15:00 (stage 3 plan, commit G): the book's
-- sea-1 section at funnel step 12, the sea-2 boss at 11:00.
local SCENARIO_END_SECONDS = config.ftue.reachedMin15Seconds
local SEEDS = 300
-- Newcomers per server shown before and after edit 10; CHECKED_CROWD is in
-- the verdict (owner: three newcomers are the norm of launch day).
local CROWD_SIZES = { 1, 3, 4, 6, 8 }
local CHECKED_CROWD = 3
-- The gate 2 plateau scan (deterministic income: a few seeds are enough).
local PLATEAU_SCAN = { from = 4.00, to = 5.00, seeds = 5 }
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
	-- "greedy": buy in sea 2 and from gate 3 to 10:00 by the SPEC_SYSTEMS
	-- §1 rule on the game's own modules instead of the frozen lists
	-- (re-deriving them), with the sea's basic egg as a candidate.
	purchases: ("frozen" | "greedy")?,
	-- Sea 1's market scope; "server" replays the design before edit 10
	-- (one fish market per server). Default: config ("player").
	seaOneMarket: ("player" | "server")?,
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

-- Every roll at 0: the forced free egg picks the first item of its rarity,
-- the weakest with the eggs of `weakestFirstEggs` (fleet power differs by
-- kind, a cannon has twice a mast's). A bought or chest egg would roll
-- the secret and golden bonuses at 0, but the scenario opens none before
-- 10:00 (its egg candidates check), so the variant is the free egg's
-- worst find.
local function worstEggs(inner)
	return {
		NextNumber = function(_self)
			local _ = inner:NextNumber()
			return 0
		end,
	}
end

-- Every rarity list of every egg's pool sorted by fleet power, weakest
-- first (ties by id), for the worst-eggs variant.
local weakestFirstEggs = {}
for eggId, egg in eggs do
	local copy = table.clone(egg)
	copy.pool = {}
	for rarity, list in egg.pool do
		local sorted = table.clone(list)
		table.sort(sorted, function(a, b)
			local pa, pb = items[a].power, items[b].power
			return pa < pb or (pa == pb and a < b)
		end)
		copy.pool[rarity] = sorted
	end
	weakestFirstEggs[eggId] = copy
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
	if opts.seaOneMarket ~= nil then
		cfg.seas = table.clone(config.seas)
		cfg.seas[1] = table.clone(config.seas[1])
		cfg.seas[1].marketScope = opts.seaOneMarket
	end
	return cfg
end

-- One server: `players` scripted newcomers from 0:00. Resources with
-- marketScope "server" share one market; "player" ones (fish) sell on each
-- player's own market in their profile (Warehouse.sellOnMarket).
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
		local profile = ProfileSchema.template()
		-- The book's start marks, as every profile load gives (commit G).
		Catalog.startMarks(profile, cfg)
		table.insert(players, {
			data = profile,
			rng = rng,
			eggRng = if opts.worstEggs then worstEggs(rng) else rng,
			eggs = if opts.worstEggs then weakestFirstEggs else eggs,
			sales = {},
			claimAt = {},
			sendAt = {},
			listIndex = 1,
			listIndex3 = 1,
			boughtSea3 = {},
			listIndex15 = 1,
			boughtTo15 = {},
			marks = {},
			bought = {},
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

	-- `seaId`: the voyage's sea for its chests, as the game passes it
	-- (VoyageService); the furthest open sea otherwise (the crab).
	local function grant(player, reward, t: number, seaId: number?)
		return Rewards.grant(player.data, reward, {
			rng = player.eggRng,
			cfg = cfg,
			eggs = player.eggs,
			items = items,
			now = T0 + t,
			seaId = seaId or player.data.seaUnlocked,
		})
	end

	-- A waiting first-entry event of a sea, as the game grants it (a
	-- voyage's first unload, a gate purchase): never before 10:00.
	local function grantSeaEvent(player, t: number)
		local due = SeaEvents.due(player.data, cfg)
		if due ~= nil then
			grant(player, SeaEvents.reward(due, cfg), t, due)
			player.marks.seaEvents = player.marks.seaEvents or {}
			table.insert(player.marks.seaEvents, t)
		end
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
					grant(player, scripted, t, result.seaId)
					player.marks.scriptedChestAt = t
				end
			end
			if cfg.voyage.chestContents[result.event] ~= nil then
				grant(player, Rewards.fromChest(result.event, V, player.rng, cfg), t, result.seaId)
			end
			grantSeaEvent(player, t)
		end
		-- The first sale is the server's (config), later ones the player's.
		local firstSale = player.data.stats.sales == 0 and #player.sales == 0
		table.insert(
			player.sales,
			t + if firstSale then timing.firstSaleDelaySeconds else timing.sellDelaySeconds + delay
		)
	end

	-- Coins per unit now in sea `seaId`: market price times the sale
	-- multiplier (ftueBoost on fish until its end).
	local function priceOf(player, t: number)
		local data = player.data
		return function(seaId: number): number
			local sea = cfg.seas[seaId]
			local S = if Warehouse.marketScope(sea.resourceId, cfg) == "player"
				then Warehouse.ownSupply(data, sea.resourceId, T0 + t, cfg)
				else supply(sea.resourceId, t)
			return Market.price(S, sea.baseValue, cfg.market.K)
				* Warehouse.saleMultiplier(data, seaId, T0 + math.floor(t), cfg)
		end
	end

	-- The fleet's coins per minute on its routes (owner's invariant, stage
	-- 3 plan, part 1, decision 2).
	local function fleetIncome(player, t: number): number
		return Ships.fleetIncomePerMinute(player.data, cfg, items, priceOf(player, t))
	end

	local function sellAll(player, t: number)
		local boostOn = not player.data.flags.ftueBoostEnded
		for _, sea in cfg.seas do
			if Warehouse.stock(player.data, sea.resourceId) > 0 then
				local serverS = supply(sea.resourceId, t)
				local ok, result = Warehouse.sellOnMarket(player.data, serverS, sea.resourceId, "all", T0 + t, cfg)
				if ok and result.newServerS ~= nil then
					market[sea.resourceId] = { S = result.newServerS, at = t }
				end
			end
		end
		-- The boost just ended: income with and without it on the same
		-- market, and the fish left to sell without it.
		if boostOn and player.data.flags.ftueBoostEnded then
			local data = player.data
			local after = fleetIncome(player, t)
			data.flags.ftueBoostEnded = false
			local before = fleetIncome(player, t)
			data.flags.ftueBoostEnded = true
			player.marks.incomeBoostEnd = { before = before, after = after }
			player.marks.fishAtBoostEnd = Warehouse.stock(data, cfg.seas[1].resourceId)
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

	-- The expected income gain of an egg (stage 3 plan, part 2, decision 4):
	-- every pool item put where "Надень" puts it, weighted by the tier's
	-- rarity shares at luck 1, with the golden drop's bonus, at the market
	-- prices of the moment (no cache: prices move every tick, and "Надень"
	-- depends on the hold through the merge rule).
	local function eggIncomeGain(data, egg, income): number
		local base = income(data)
		local total = 0
		for rarity, chance in cfg.eggs.chances[egg.tier] do
			local list = egg.pool[rarity] or {}
			if #list > 0 then
				local sum = 0
				for _, itemId in list do
					local trial = ProfileSchema.deepCopy(data)
					Items.add(trial, itemId, "normal")
					local shipId, slotId = Items.bestSlot(trial, itemId, "normal", cfg, items)
					if shipId ~= nil then
						-- A replacement waits for the ship's return (stage 3
						-- plan, part 4, decision 3); the gain is the same then,
						-- so the trial copy has the ship at its dock. (The game's
						-- «Надеть» may pick another docked ship meanwhile -- of
						-- another class an approximation; in the first ten
						-- minutes both boats are of one class.)
						trial.ships[shipId].voyage = nil
						assert(Items.equip(trial, shipId, slotId :: string, itemId, "normal", cfg, items, T0))
					end
					sum += income(trial) - base
				end
				total += chance * sum / #list
			end
		end
		return total * (1 + cfg.eggs.goldenItemChance * (cfg.merge.powerMultiplier[2] - 1))
	end

	-- The SPEC_SYSTEMS §1 rule on the game's own modules: of the affordable
	-- purchases, the one that brings the next gate soonest, if any brings it
	-- sooner at all. Income is the fleet's coins a minute on its routes;
	-- each purchase is tried on a copy of the profile with the game's own
	-- calls, so a board lands where the game puts it. Sea 2: a cargo or
	-- speed level, a board for boat 2, the sea's basic egg. From gate 3 to
	-- 10:00: a level, the rebuild of a boat into a sloop (at its next
	-- return), the sea's basic egg.
	local function greedyPick(player, t: number): string?
		local data = player.data
		local gate = cfg.seas[data.seaUnlocked + 1].gateCostToEnter
		local prices = priceOf(player, t)
		local function income(profile): number
			return Ships.fleetIncomePerMinute(profile, cfg, items, prices)
		end
		local base = income(data)
		local remaining = gate - data.coins
		local oldTime = remaining / base
		local best, bestGain = nil, 0
		local function consider(kind: string, cost: number, after: number)
			if data.coins < cost or after <= base then
				return
			end
			local gain = oldTime - (remaining + cost) / after
			if gain > bestGain then
				best, bestGain = kind, gain
			end
		end
		local ship2 = data.ships.ship_2
		local candidates = { "cargo", "speed" }
		if data.seaUnlocked == 2 and ship2 ~= nil and ship2.equipped.plank_1 == nil then
			table.insert(candidates, "board_boat2")
		end
		for _, kind in candidates do
			local trial = ProfileSchema.deepCopy(data)
			local bought = if kind == "board_boat2"
				then Shipyard.buyGoods(trial, "plank_pine", cfg, items)
				else Shipyard.upgrade(trial, "ship_1", kind, cfg)
			if bought then
				consider(kind, data.coins - trial.coins, income(trial))
			end
		end
		-- The rebuild: the first ship below the sea's class, as a sloop.
		local offer = Shipyard.rebuildOffer(data, cfg, T0 + math.floor(t))
		if offer ~= nil and player.pendingRebuild == nil then
			local trial = ProfileSchema.deepCopy(data)
			trial.ships[offer.shipId].class = offer.classId
			consider("rebuild", offer.price, income(trial))
		end
		-- The sea's basic egg, at its price now.
		local egg = eggs[`egg_s{data.seaUnlocked}_basic`]
		if egg ~= nil and egg.inShop then
			local price = EggShop.price(egg, data, cfg)
			if data.coins >= price then
				consider(egg.id, price, base + eggIncomeGain(data, egg, income))
			end
		end
		return best
	end

	-- An egg bought by the scenario: paid, rolled, its find put on.
	local function buyEgg(player, eggId: string, now: number): boolean
		local data = player.data
		local ok, result = EggShop.buy(data, eggId, 1, player.eggRng, cfg, player.eggs, now, items)
		if not ok then
			return false
		end
		local shipId, slotId = Items.bestSlot(data, result.itemId, result.variant, cfg, items)
		if shipId ~= nil then
			-- The game refuses a replacement at sea (stage 3 plan, part 4,
			-- decision 3): a refusal here would shift the report silently.
			assert(Items.equip(data, shipId, slotId :: string, result.itemId, result.variant, cfg, items, now))
		end
		return true
	end

	-- A boss's reward: its coins, and its find put on where «Надеть» puts
	-- it (at the dock; a replacement at sea waits, as buyEgg's).
	local function grantBoss(player, reward, t: number)
		local _, granted = grant(player, reward, t)
		local data = player.data
		for _, part in granted or {} do
			if part.itemId ~= nil then
				local shipId, slotId = Items.bestSlot(data, part.itemId, part.variant or "normal", cfg, items)
				if shipId ~= nil and Ships.atDock(data.ships[shipId], T0 + math.floor(t)) then
					Items.equip(
						data,
						shipId,
						slotId :: string,
						part.itemId,
						part.variant or "normal",
						cfg,
						items,
						T0 + t
					)
				end
			end
		end
	end

	local function act(player, t: number)
		local data = player.data
		local marks = player.marks
		-- The server's clock is os.time(): whole seconds.
		local now = T0 + math.floor(t)
		data.stats.playSeconds = t
		-- The section rewards (commit H), as the server checks them on its
		-- syncs (every 5 s of play here): the first minutes' windows hold
		-- (commit I, the owner's rule), counted in Ftue.catalogRewardsBy15.
		if t % 5 == 0 then
			for _, given in
				CatalogRewards.grantDue(data, cfg, items, {
					rng = player.eggRng,
					cfg = cfg,
					eggs = player.eggs,
					items = items,
					now = now,
				})
			do
				marks.catalogRewards = marks.catalogRewards or {}
				table.insert(marks.catalogRewards, { t = t, seaId = given.seaId, pct = given.pct })
				if t <= SCENARIO_END_SECONDS and opts.design == "current" then
					Ftue.catalogRewardsBy15 += 1
				elseif t <= SCENARIO_END_SECONDS then
					Ftue.catalogRewardsBy15Other += 1
				end
			end
		end
		if t >= FTUE_END_SECONDS and marks.book10 == nil then
			marks.book10 = (Catalog.progress(data, 1, items, cfg))
		end
		-- The book at 15:00 (commit G), once.
		if t >= SCENARIO_END_SECONDS and marks.book15 == nil then
			local found1, total1 = Catalog.progress(data, 1, items, cfg)
			marks.book15 = {
				found1 = found1,
				total1 = total1,
				book = Catalog.bookPercent(data, items, cfg),
				power = Boss.effectivePower(data, cfg, items),
			}
		end

		-- Server timers.
		if data.rewards.free_egg == nil and t >= cfg.ftue.freeEggAtSeconds then
			data.rewards.free_egg = "ready"
		end
		if Gates.dock2Status(data, cfg) == "ready" then
			Gates.completeDock2(data, cfg)
			marks.dockAt = t
			player.sendAt.ship_2 = t + delay
		end
		if Boss.status(data, "old_crab") == "locked" and Boss.shouldOpen(data, cfg.bosses.old_crab, cfg) then
			data.bosses.old_crab = "available"
			marks.crabOpenAt = t
		end
		-- The bosses of seas 2-7 (commit E): none may open before 10:00;
		-- after it they open as the server opens them (commit G: the sea-2
		-- boss at 11:00), and the scenario fights once its power is enough.
		for bossId, def in cfg.bosses do
			if def.seaId ~= nil and Boss.status(data, bossId) == "locked" and Boss.shouldOpen(data, def, cfg) then
				if t < cfg.ftue.quietEvents.untilSeconds then
					marks.seaBossEarly = marks.seaBossEarly or bossId
				else
					data.bosses[bossId] = "available"
					marks.seaBossOpen = marks.seaBossOpen or {}
					marks.seaBossOpen[bossId] = t
				end
			end
			local openAt = marks.seaBossOpen and marks.seaBossOpen[bossId]
			if
				openAt ~= nil
				and Boss.status(data, bossId) == "available"
				and t >= openAt + timing.hintActionSeconds
			then
				local ok, result = Boss.fight(data, bossId, cfg, items, now)
				if ok then
					marks.seaBossWin = marks.seaBossWin or {}
					marks.seaBossWin[bossId] = t
					marks.pendingSeaBoss = { reward = result.reward, at = t + def.battleSeconds }
				end
			end
		end
		if marks.pendingSeaBoss ~= nil and t >= marks.pendingSeaBoss.at then
			grantBoss(player, marks.pendingSeaBoss.reward, t)
			marks.pendingSeaBoss = nil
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
				-- A rebuild bought from gate 3 on happens at a ship's return,
				-- before it sails (claim, sell, rebuild, send).
				if player.pendingRebuild ~= nil and Shipyard.rebuild(data, player.pendingRebuild, cfg, now) then
					player.pendingRebuild = nil
					player.marks.rebuildAt = player.marks.rebuildAt or t
				end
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
			local _, result = FtueEvents.claimFreeEgg(data, player.eggRng, cfg, player.eggs, items, now)
			marks.freeItem = result.itemId
			marks.freeEggAt = t
		end
		if marks.freeEggAt ~= nil and marks.equippedAt == nil and t >= marks.freeEggAt + timing.hintActionSeconds then
			local shipId, slotId = Items.bestSlot(data, marks.freeItem, "normal", cfg, items)
			if shipId ~= nil then
				assert(Items.equip(data, shipId, slotId :: string, marks.freeItem, "normal", cfg, items, now))
			end
			marks.equippedAt = t
		end
		if data.bosses.old_crab == "available" and t >= marks.crabOpenAt + timing.hintActionSeconds then
			-- Fleet power at the first try, whether or not it wins.
			if marks.powerAtCrab == nil then
				marks.powerAtCrab = Items.fleetPower(data, items, cfg)
			end
			local ok, result = Boss.fight(data, "old_crab", cfg, items, T0 + t)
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
			local before = fleetIncome(player, t)
			if Gates.unlock(data, nextSea, cfg) then
				marks[`gate{nextSea}At`] = t
				marks[`incomeGate{nextSea}`] = { before = before, after = fleetIncome(player, t) }
				marks.gateWait = nil
				grantSeaEvent(player, t)
			end
		elseif not affordable and data.seaUnlocked == 2 then
			local kind = if opts.purchases == "greedy"
				then greedyPick(player, t)
				else FtuePolicy.sea2Purchases[player.listIndex]
			if kind == "board_boat2" then
				if data.ships.ship_2 ~= nil and Shipyard.buyGoods(data, "plank_pine", cfg, items) then
					player.listIndex += 1
					table.insert(player.bought, kind)
				end
			elseif kind == "cargo" or kind == "speed" then
				if Shipyard.upgrade(data, "ship_1", kind, cfg) then
					player.listIndex += 1
					table.insert(player.bought, kind)
				end
			elseif kind ~= nil and buyEgg(player, kind, now) then
				player.listIndex += 1
				table.insert(player.bought, kind)
			end
		elseif not affordable and data.seaUnlocked == 3 and t < SCENARIO_END_SECONDS then
			-- From gate 3 to 10:00: the frozen list FtuePolicy.sea3Purchases;
			-- from 10:00 to 15:00 FtuePolicy.to15Purchases (commit G).
			local late = t >= FTUE_END_SECONDS
			local kind = if opts.purchases == "greedy"
				then greedyPick(player, t)
				elseif late then FtuePolicy.to15Purchases[player.listIndex15]
				else FtuePolicy.sea3Purchases[player.listIndex3]
			local done = false
			if kind == "cargo" or kind == "speed" then
				done = Shipyard.upgrade(data, "ship_1", kind, cfg) == true
			elseif kind == "rebuild" then
				player.pendingRebuild = Ships.classForSea(data.seaUnlocked, cfg)
				done = true
			elseif kind ~= nil then
				done = buyEgg(player, kind, now)
			end
			if done and late then
				player.listIndex15 += 1
				table.insert(player.boughtTo15, kind)
			elseif done then
				player.listIndex3 += 1
				table.insert(player.boughtSea3, kind)
			end
		end
	end

	local t = 0
	while t <= MAX_SECONDS do
		local running = false
		for _, player in players do
			if player.marks.gate3At == nil or t < SCENARIO_END_SECONDS + DT then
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
		-- First-entry events marked by the gates (waiting or given).
		local marked = 0
		for seaId = 2, 3 do
			if player.data.rewards[SeaEvents.keyFor(seaId)] ~= nil then
				marked += 1
			end
		end
		player.marks.seaEventsMarked = marked
		table.insert(results, {
			marks = player.marks,
			gate2At = player.marks.gate2At or math.huge,
			gate3At = player.marks.gate3At or math.huge,
			bought = player.bought,
			boughtSea3 = player.boughtSea3,
			boughtTo15 = player.boughtTo15,
		})
	end
	return results
end

-- Sorted gate times and crab facts over `seeds` servers (every player on
-- a server counts). `powers`: fleet power at the first try at the crab,
-- one per player who got that far; `fights`: when the crab was beaten.
function Ftue.distribution(opts: Options, seeds: number)
	local rewardsBefore, otherBefore = Ftue.catalogRewardsBy15, Ftue.catalogRewardsBy15Other
	local out = {
		gate2 = {},
		gate3 = {},
		powers = {},
		fights = {},
		chests = {},
		rebuilds = {},
		-- First-entry events given before 10:00 (must stay 0), and players
		-- whose gates 2 and 3 both marked theirs.
		seaEventsEarly = 0,
		seaEventsMarked = 0,
		-- Players for whom a sea's boss could open before 10:00 (must stay 0).
		seaBossesEarly = 0,
		players = 0,
	}
	-- Owner's invariant: the least "after / before" income ratio of each
	-- event over every player, and the most fish left when the boost ends.
	local income = { incomeGate2 = math.huge, incomeBoostEnd = math.huge, incomeGate3 = math.huge, fish = 0 }
	for seed = 1, seeds do
		local run = table.clone(opts)
		run.seed = seed
		for _, result in Ftue.simulate(run) do
			table.insert(out.gate2, result.gate2At)
			table.insert(out.gate3, result.gate3At)
			if result.marks.powerAtCrab ~= nil then
				table.insert(out.powers, result.marks.powerAtCrab)
			end
			if result.marks.fightAt ~= nil then
				table.insert(out.fights, result.marks.fightAt)
			end
			if result.marks.scriptedChestAt ~= nil then
				table.insert(out.chests, result.marks.scriptedChestAt)
			end
			table.insert(out.rebuilds, result.marks.rebuildAt or math.huge)
			out.players += 1
			for _, at in result.marks.seaEvents or {} do
				if at < config.ftue.quietEvents.untilSeconds then
					out.seaEventsEarly += 1
				end
			end
			if result.marks.seaEventsMarked == 2 then
				out.seaEventsMarked += 1
			end
			if result.marks.seaBossEarly ~= nil then
				out.seaBossesEarly += 1
			end
			for key in income do
				local event = result.marks[key]
				if event ~= nil then
					income[key] = math.min(income[key], event.after / event.before)
				elseif key ~= "fish" then
					income[key] = -1 -- the event never happened: fail
				end
			end
			income.fish = math.max(income.fish, result.marks.fishAtBoostEnd or 0)
		end
	end
	for _, list in out do
		if type(list) == "table" then
			table.sort(list)
		end
	end
	out.income = income
	-- The catalog rewards by 15:00 of this distribution (for the parent
	-- when it ran in a child of the pool).
	out.catalogRewardsBy15 = Ftue.catalogRewardsBy15 - rewardsBefore
	out.catalogRewardsBy15Other = Ftue.catalogRewardsBy15Other - otherBefore
	return out
end

function Ftue.firstVoyageRevenue(boost: number): number
	local units = Ships.cargoUnits(
		ProfileSchema.template(),
		{ class = ProfileSchema.FIRST_SHIP_CLASS, equipped = {} },
		1,
		config,
		items
	)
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

-- The scripted chest's sum (stage 2 plan, R2): on the grid 0-10 V by 0.25,
-- the one putting gate 3 closest to 9:00, the smaller on a tie -- but only
-- if gate 3 moved: when `keep` (the config's sum) is among the closest, it
-- stays (commit F: the warehouse of 540 left gate 3 at 8:59 for 2-3 V).
function Ftue.tuneChest(boost: number, boardPrice: number, keep: number?): (number, number, { { number } })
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
	for _, entry in tried do
		if
			keep ~= nil
			and math.abs(entry[1] - keep) < 1e-9
			and math.abs(entry[2] - GATE3_TARGET) <= bestError + 1e-9
		then
			return keep, entry[2], tried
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

-- Commit K: the run's distributions are jobs of tools/sim/Parallel, each
-- on its own seeds (1 .. SEEDS), with their cost here in seconds.
local function distributionOf(key: string): any
	if key == "current" or key == "random" or key == "none" then
		return { design = key }
	elseif key == "worst" then
		return { design = "current", worstEggs = true }
	end
	local side, count = string.match(key, "^(%a+):(%d+)$")
	assert(side == "before" or side == "after", `Ftue: no job {key}`)
	local players = tonumber(count) :: number
	return if side == "before"
		then { design = "current", players = players, seaOneMarket = "server" }
		else { design = "current", players = players }
end

function Ftue.jobs(): { { module: string, key: string, cost: number } }
	local list = {}
	for _, key in { "current", "random", "none", "worst" } do
		table.insert(list, { module = "Ftue", key = key, cost = 12 })
	end
	for _, count in CROWD_SIZES do
		table.insert(list, { module = "Ftue", key = `before:{count}`, cost = 2.4 * count * count + 10 })
		if count > 1 then
			table.insert(list, { module = "Ftue", key = `after:{count}`, cost = 2.4 * count * count + 10 })
		end
	end
	return list
end

function Ftue.job(key: string): any
	return Ftue.distribution(distributionOf(key) :: any, SEEDS)
end

-- The report; `results` (by job key) from Parallel.run, the rest here.
function Ftue.run(results: { [string]: any }?)
	-- Rewards by 15:00 in the pool's children (this process counts its own).
	local pooledRewards, pooledOther = 0, 0
	local function got(key: string): any
		local value = if results ~= nil then results[key] else nil
		if value == nil then
			value = Ftue.job(key)
		else
			pooledRewards += value.catalogRewardsBy15 or 0
			pooledOther += value.catalogRewardsBy15Other or 0
		end
		return value
	end
	local boost = config.ftue.boost
	local boardPrice = config.shipyard.goods.plank_pine.price
	local chest = config.ftue.quietEvents.scriptedChest

	local tunedBoost, tunedGate2 = Ftue.tuneBoost()
	local tunedPrice = Ftue.boardPriceFor(tunedBoost)
	local tunedMultiple, tunedGate3, tried = Ftue.tuneChest(tunedBoost, tunedPrice, chest.vMultiple)

	local current = got("current")
	local random = got("random")
	local none = got("none")
	local worst = got("worst")
	-- Newcomers on one server, before edit 10 (one fish market per server)
	-- and now (each player's own fish market); banana is shared in both.
	local crowds = {}
	for _, count in CROWD_SIZES do
		crowds[count] = {
			before = got(`before:{count}`),
			after = if count == 1 then current else got(`after:{count}`),
		}
	end
	local crowd = crowds[CHECKED_CROWD].after

	local gate2Median = percentile(current.gate2, 0.5)
	local gate3Median = percentile(current.gate3, 0.5)
	local gate2Ok = math.abs(gate2Median - GATE2_TARGET) <= GATE2_TOLERANCE
	local gate3Ok = math.abs(gate3Median - GATE3_TARGET) <= GATE3_TOLERANCE
	local boostOk = boost < FtuePolicy.inputs.ftueBoostCeiling
	local tuned = boost == tunedBoost and boardPrice == tunedPrice and chest.vMultiple == tunedMultiple
	local crab = config.bosses.old_crab
	-- Every player reaches the crab, and the least power then meets the
	-- requirement (an empty list fails).
	local minPower = worst.powers[1]
	local crabOk = minPower ~= nil and #worst.powers == #worst.gate3 and minPower >= crab.requiredPower
	-- The frozen sea-2 list re-derived by the §1 rule on the game modules.
	local greedyRun = Ftue.simulate({ seed = 1, design = "current", purchases = "greedy" } :: any)[1]
	local rederived = greedyRun.bought
	local frozenText = table.concat(FtuePolicy.sea2Purchases, " -> ")
	local rederivedText = table.concat(rederived, " -> ")
	-- From gate 3 to 10:00 too (stage 3 plan, part 2, decision 4).
	local frozen3Text = table.concat(FtuePolicy.sea3Purchases, " -> ")
	local rederived3Text = table.concat(greedyRun.boughtSea3, " -> ")
	-- And from 10:00 to 15:00 (commit G).
	local frozen15Text = table.concat(FtuePolicy.to15Purchases, " -> ")
	local rederived15Text = table.concat(greedyRun.boughtTo15, " -> ")
	local listOk = frozenText == rederivedText and frozen3Text == rederived3Text and frozen15Text == rederived15Text
	-- The book at 15:00 and the sea-2 boss (commit G), 300 seeds, one player.
	local sea1Rows, bookShares, bossPowers, bossMinutes = {}, {}, {}, {}
	local bossOpened, bossBeaten, bookPlayers, sea1Total = 0, 0, 0, 0
	-- Commit H: catalog rewards before 10:00 and by 15:00 of these players;
	-- sea 1's rows at 10:00 (commit I: the check is the count of the whole
	-- run, below).
	local rewardsEarly, rewardsBy15, sea1At10 = 0, 0, {}
	for seed = 1, 300 do
		local played = Ftue.simulate({ seed = seed, design = "current" } :: any)[1]
		local book = played.marks.book15
		if book ~= nil then
			bookPlayers += 1
			sea1Total = book.total1
			table.insert(sea1Rows, book.found1)
			table.insert(bookShares, book.book * 100)
			table.insert(bossPowers, book.power)
		end
		bossOpened += if played.marks.seaBossOpen and played.marks.seaBossOpen.monkey_king then 1 else 0
		for _, given in played.marks.catalogRewards or {} do
			if given.t < FTUE_END_SECONDS then
				rewardsEarly += 1
			end
			if given.t <= SCENARIO_END_SECONDS then
				rewardsBy15 += 1
			end
		end
		if played.marks.book10 ~= nil then
			table.insert(sea1At10, played.marks.book10)
		end
		local won = played.marks.seaBossWin and played.marks.seaBossWin.monkey_king
		if won ~= nil then
			bossBeaten += 1
			table.insert(bossMinutes, won)
		end
	end
	table.sort(sea1Rows)
	table.sort(bookShares)
	table.sort(bossPowers)
	table.sort(bossMinutes)
	table.sort(sea1At10)
	-- Every simulate of the run, the pool's children included (commit I).
	local rewardsAll = Ftue.catalogRewardsBy15 + pooledRewards
	local rewardsOther = Ftue.catalogRewardsBy15Other + pooledOther
	local rewardsOk = rewardsAll == 0
	local bossNeed = Boss.requiredPower(config.bosses.monkey_king, config, items)
	-- No egg candidate is chosen before gate 3 (sea 2) or before 10:00.
	local eggsChosen = {}
	for _, list in { rederived, greedyRun.boughtSea3 } do
		for _, kind in list do
			if string.sub(kind, 1, 4) == "egg_" then
				table.insert(eggsChosen, kind)
			end
		end
	end
	local eggOk = #eggsChosen == 0
	-- A sea's first-entry event (stage 3 plan, part 3, decision 2): gates
	-- 2 and 3 mark theirs, none comes before 10:00.
	local seaEventsOk = current.seaEventsEarly == 0 and current.seaEventsMarked == current.players
	local seaBossesOk = current.seaBossesEarly == 0
	-- Whatever the luck (the greedy run is one seed): the egg's upper bound
	-- (every find in an empty slot, Budget.eggGain) against the SPEC §1
	-- threshold c / G of the gate after it -- sea 2 with one boat; sea 3 on
	-- the sloop, which earns most of the fleet's coins once it is built: the
	-- stricter case (from commit F the sloop comes after 10:00, and a find on
	-- one of two boats would face about 5.6%, not 3.3%).
	local function emptyMarket(seaId: number): number
		return config.seas[seaId].baseValue
	end
	local probe = ProfileSchema.template()
	probe.seaUnlocked = 3
	local sloop = { class = Ships.classForSea(3, config), equipped = {}, crew = {} }
	local boat = { class = ProfileSchema.FIRST_SHIP_CLASS, equipped = {}, crew = {} }
	local sloopIncome = Ships.incomePerMinute(probe, sloop, config, items, emptyMarket)
	local sloopShare = sloopIncome / (sloopIncome + Ships.incomePerMinute(probe, boat, config, items, emptyMarket))
	local egg2, egg3 = eggs.egg_s2_basic, eggs.egg_s3_basic
	local ceiling2 = Budget.eggPrice(egg2, config) / config.seas[3].gateCostToEnter
	local ceiling3 = Budget.eggPrice(egg3, config) / config.seas[4].gateCostToEnter / sloopShare
	local bound2, bound3 = Budget.eggGain(egg2, items, config), Budget.eggGain(egg3, items, config)
	local boundOk = bound2 < ceiling2 and bound3 < ceiling3
	-- Crowding: where the crowd's median lands against each window.
	local function crowdGate(gate: number, list, median: number, target: number, tolerance: number)
		local crowdMedian = percentile(list, 0.5)
		local inside = math.abs(crowdMedian - target) <= tolerance
		local text = string.format(
			"gate %d %s (%+.1f s) %s %s +/- %d s",
			gate,
			clock(crowdMedian),
			crowdMedian - median,
			if inside then "inside" else "outside",
			clock(target),
			tolerance
		)
		return inside, text
	end
	local crowd2Inside, crowd2Text = crowdGate(2, crowd.gate2, gate2Median, GATE2_TARGET, GATE2_TOLERANCE)
	local crowd3Inside, crowd3Text = crowdGate(3, crowd.gate3, gate3Median, GATE3_TARGET, GATE3_TOLERANCE)
	local crowdInside = crowd2Inside and crowd3Inside
	-- Owner's invariant (stage 3 plan, part 1, decision 2): coins per minute
	-- never drop at a gate or when ftueBoost ends, alone and in a crowd.
	local function incomeText(dist): (boolean, string)
		local i = dist.income
		local ok = i.incomeGate2 >= 1 - 1e-9 and i.incomeBoostEnd >= 1 - 1e-9 and i.incomeGate3 >= 1 - 1e-9
		return ok,
			string.format(
				"gate 2 x%.2f, boost end x%.2f, gate 3 x%.2f; fish left at the boost end %d",
				i.incomeGate2,
				i.incomeBoostEnd,
				i.incomeGate3,
				i.fish
			)
	end
	local incomeAloneOk, incomeAloneText = incomeText(current)
	local incomeCrowdOk, incomeCrowdText = incomeText(crowd)
	local incomeOk = incomeAloneOk and incomeCrowdOk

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
		"p10-p90 (every player counted on crowded servers). Percentiles: the",
		"ceil(p * n)-th of n sorted values (the median is the lower middle one).",
		"",
		"## Purchase policy (shared with the early estimate)",
		"",
		"Sea 1: first sale automatic; board for boat 1 when affordable (after the",
		"hint delay); free egg at 1:30, equip its find; no levels (hidden), no coin",
		"eggs; gate 2 when affordable. Sea 2: the free dock finishes at 4:00; from",
		"gate 2 the frozen list below, each item when affordable, gate 3 first;",
		"crab when it opens (5:00 after the dock); merge 2 crab boards + boat 1's",
		"board into gold on boat 1. From gate 3 to 10:00 (stage 3): the second",
		"frozen list, the rebuild done at a boat's return; the early estimate",
		"(FtueEstimate) stops at gate 3 and shares only the sea-2 list. From",
		"10:00 to 15:00 (commit G): the third frozen list by the same rule, the",
		"sea-2 boss fought once it opens and the power is enough.",
		"",
		`Frozen sea-2 list: {table.concat(FtuePolicy.sea2Purchases, " -> ")}`,
		`Gate 3 to 10:00, frozen list: {table.concat(FtuePolicy.sea3Purchases, " -> ")} (at a boat's return)`,
		`10:00 to 15:00, frozen list: {table.concat(FtuePolicy.to15Purchases, " -> ")}`,
		"",
		string.format(
			"Timing: first send %ss, claim %ss after return, first sale %ss after claim (the server's, config.ftue), later sales %ss after claim, hint -> action %ss, gate %ss, fight %ss.",
			tostring(timing.firstSendSeconds),
			tostring(timing.claimDelaySeconds),
			tostring(timing.firstSaleDelaySeconds),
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
			"| Frozen lists = re-derived on game modules (sea 2; gate 3 to 10:00) | %s | identical | %s |",
			if listOk
				then `identical; 8:59-10:00: {if frozen3Text == "" then "nothing" else frozen3Text}`
				else `re-derived: {rederivedText}; 8:59-10:00: {if rederived3Text == ""
					then "nothing"
					else rederived3Text}`,
			verdict(listOk)
		),
		string.format(
			"| The first sloop (rebuild at a boat's return), median (p10 .. p90) | %s (%s .. %s) | -- | info |",
			clock(percentile(current.rebuilds, 0.5)),
			clock(percentile(current.rebuilds, 0.1)),
			clock(percentile(current.rebuilds, 0.9))
		),
		string.format(
			"| No egg bought before gate 3 (egg_s2_basic a candidate) or before 10:00 (egg_s3_basic) | %s | none | %s |",
			if eggOk then "none" else table.concat(eggsChosen, ", "),
			verdict(eggOk)
		),
		string.format(
			"| First-entry events of seas 2-3: given before %d:00 / gates 2 and 3 marked both (players) | %d / %d of %d | 0 / all | %s |",
			config.ftue.quietEvents.untilSeconds // 60,
			current.seaEventsEarly,
			current.seaEventsMarked,
			current.players,
			verdict(seaEventsOk)
		),
		string.format(
			"| Bosses of seas 2-7 open before %d:00 (players) | %d of %d | 0 | %s |",
			config.ftue.quietEvents.untilSeconds // 60,
			current.seaBossesEarly,
			current.players,
			verdict(seaBossesOk)
		),
		string.format(
			"| Frozen list 10:00 to 15:00 = re-derived (commit G) | %s | identical | %s |",
			if frozen15Text == rederived15Text then frozen15Text else `re-derived: {rederived15Text}`,
			verdict(frozen15Text == rederived15Text)
		),
		string.format(
			"| The book at 15:00 (funnel step 12): sea 1's section, rows found, median (p10 .. p90) | %d of %d, %.1f%% (%d .. %d) | 6 of 21 (SPEC_ENGAGEMENT §2) | info |",
			if #sea1Rows > 0 then percentile(sea1Rows, 0.5) else 0,
			sea1Total,
			if #sea1Rows > 0 and sea1Total > 0 then percentile(sea1Rows, 0.5) / sea1Total * 100 else 0,
			if #sea1Rows > 0 then percentile(sea1Rows, 0.1) else 0,
			if #sea1Rows > 0 then percentile(sea1Rows, 0.9) else 0
		),
		string.format(
			"| No catalog reward by 15:00 in any run of the scenario (commit I: the gates' windows hold, the owner's rule; sea 1's rows at 10:00, median, of %d; its first threshold, %d%%, at %d rows) | %d in every simulate of the scenario's design in this run, the tuning's candidates and the pool's jobs included (%d in the comparison designs -- in random every departure rolls its event, and the chests' eggs bring sea 1's section to 30%% before 10:00; info); %d before 10:00 and %d by 15:00 in the 300 players; %d rows | 0 (else: rerun without the rewards, plan, commit I) | %s |",
			sea1Total,
			config.catalog.rewards.thresholds[1],
			(config.catalog.rewards.thresholds[1] * sea1Total + 99) // 100,
			rewardsAll,
			rewardsOther,
			rewardsEarly,
			rewardsBy15,
			if #sea1At10 > 0 then percentile(sea1At10, 0.5) else 0,
			verdict(rewardsOk)
		),
		string.format(
			"| The whole book at 15:00, median (p10 .. p90) | %.2f%% (%.2f .. %.2f), %d players | -- | info |",
			if #bookShares > 0 then percentile(bookShares, 0.5) else 0,
			if #bookShares > 0 then percentile(bookShares, 0.1) else 0,
			if #bookShares > 0 then percentile(bookShares, 0.9) else 0,
			bookPlayers
		),
		string.format(
			"| The sea-2 boss by 15:00: opened at %s / beaten (players), the win's minute; effective power at 15:00 vs its requirement, median (p10 .. p90) | %d / %d of 300, %s; %.0f (%.0f .. %.0f) vs %.0f | -- | info |",
			clock(config.bosses.monkey_king.notBeforeSeconds),
			bossOpened,
			bossBeaten,
			if #bossMinutes > 0
				then `{clock(percentile(bossMinutes, 0.5))} ({clock(percentile(bossMinutes, 0.1))} .. {clock(
					percentile(bossMinutes, 0.9)
				)})`
				else "none",
			if #bossPowers > 0 then percentile(bossPowers, 0.5) else 0,
			if #bossPowers > 0 then percentile(bossPowers, 0.1) else 0,
			if #bossPowers > 0 then percentile(bossPowers, 0.9) else 0,
			bossNeed
		),
		string.format(
			"| Whatever the luck: an egg's share of a ship's income (every find in an empty slot) vs the §1 threshold | sea 2 %.2f%% vs %.1f%%; sea 3 %.2f%% vs %.1f%% (on the sloop, %.0f%% of the fleet's coins) | below | %s |",
			bound2 * 100,
			ceiling2 * 100,
			bound3 * 100,
			ceiling3 * 100,
			sloopShare * 100,
			verdict(boundOk)
		),
		string.format(
			"| Crab requirement vs the least fleet power at the first try | %d vs %s (%d of %d players got there) | requirement <= least power, every player | %s |",
			crab.requiredPower,
			if minPower ~= nil then tostring(minPower) else "none",
			#worst.powers,
			#worst.gate3,
			verdict(crabOk)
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
			"| %d newcomers on one server, medians | %s; %s | both windows | %s |",
			CHECKED_CROWD,
			crowd2Text,
			crowd3Text,
			verdict(crowdInside)
		),
		string.format(
			"| Income does not drop (least after / before over every player): one player | %s | >= x1.00 | %s |",
			incomeAloneText,
			verdict(incomeAloneOk)
		),
		string.format(
			"| Income does not drop: %d newcomers on one server | %s | >= x1.00 | %s |",
			CHECKED_CROWD,
			incomeCrowdText,
			verdict(incomeCrowdOk)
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
		"Owner's income invariant (stage 3 plan, part 1, decision 2): coins per minute on the fleet's routes right before and right after each event, on the same market. Gate 2 carries the boost condition (boosted fish before, bananas without the boost after); the boost-end row is equal by definition (no route leads to sea 1 by then) and shows the fish left to sell without the boost; gate 3 guards the route rule.",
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
			"The crab: requirement %d; least fleet power at the first try with every egg's worst find %s (the free egg is a forced rare). Crab beaten at %s .. %s (p10 .. p90).",
			crab.requiredPower,
			if minPower ~= nil then tostring(minPower) else "none (no player reached the crab)",
			if #current.fights > 0 then clock(percentile(current.fights, 0.1)) else "never",
			if #current.fights > 0 then clock(percentile(current.fights, 0.9)) else "never"
		),
		if crabOk
			then "Egg luck never delays the fight or, through its chest, gate 3; in stage 2 egg finds give fleet power only, no income."
			else "The requirement is ABOVE the worst case (or a player never reached the crab): egg luck can delay the fight and gate 3.",
		"",
		"## Newcomers on one server: before and after edit 10",
		"",
		'Before: one fish market per server. After (the game now): each player\'s own fish market (sea 1 marketScope "player", owner 2026-11-07); banana (sea 2) is shared in both. One player and three newcomers are in the verdict; 4-8 newcomers are for information.',
		"",
		"| Players | Fish market | Gate 2 median (p10 .. p90) | Gate 2 window | Gate 3 median (p10 .. p90) | Gate 3 window |",
		"| --- | --- | --- | --- | --- | --- |",
	}
	local outsideNow = {}
	for _, count in CROWD_SIZES do
		for _, pair in { { "before", "one per server" }, { "after", "own (the game now)" } } do
			local dist = crowds[count][pair[1]]
			local g2, g3 = percentile(dist.gate2, 0.5), percentile(dist.gate3, 0.5)
			local in2 = math.abs(g2 - GATE2_TARGET) <= GATE2_TOLERANCE
			local in3 = math.abs(g3 - GATE3_TARGET) <= GATE3_TOLERANCE
			if pair[1] == "after" and not (in2 and in3) then
				table.insert(
					outsideNow,
					string.format("%d newcomers (gate 2 %s, gate 3 %s)", count, clock(g2), clock(g3))
				)
			end
			table.insert(
				lines,
				string.format(
					"| %d | %s | %s (%s .. %s) | %s | %s (%s .. %s) | %s |",
					count,
					pair[2],
					clock(g2),
					clock(percentile(dist.gate2, 0.1)),
					clock(percentile(dist.gate2, 0.9)),
					if in2 then "inside" else "outside",
					clock(g3),
					clock(percentile(dist.gate3, 0.1)),
					clock(percentile(dist.gate3, 0.9)),
					if in3 then "inside" else "outside"
				)
			)
		end
	end
	table.insert(lines, "")
	table.insert(
		lines,
		if #outsideNow == 0
			then "The game now: every crowd size keeps both gates inside their windows."
			else `The game now, outside a window: {table.concat(outsideNow, "; ")}. Sea 2's banana market is shared (owner); open question for stage 4 in docs/plans/stage2.md.`
	)
	-- Where a crowd's spread comes from: the seeds, or the players' order
	-- within a server tick (who sells first).
	local largest = CROWD_SIZES[#CROWD_SIZES]
	local byPlace: { [number]: { [number]: boolean } } = {}
	for seed = 1, SEEDS do
		for place, result in Ftue.simulate({ seed = seed, design = "current", players = largest } :: any) do
			byPlace[place] = byPlace[place] or {}
			byPlace[place][result.gate3At] = true
		end
	end
	local sameEverySeed = true
	for _, times in byPlace do
		local count = 0
		for _ in times do
			count += 1
		end
		sameEverySeed = sameEverySeed and count == 1
	end
	table.insert(
		lines,
		string.format(
			"Spread on a full server (%d newcomers, the game now): %s",
			largest,
			if sameEverySeed
				then "each player's gate 3 is the same on every seed; the p10 .. p90 spread comes from the players' order within a tick (who sells first), not from luck."
				else "gate 3 differs between seeds for the same place in the tick; the spread includes luck."
		)
	)
	table.insert(lines, "")
	table.insert(lines, "## The gate 2 plateau (information)")

	-- The gate 2 plateau, scanned in 0.01 steps like Ftue.tuneBoost: for
	-- each kind of player, the run of boosts with the plateau's gate 2 and
	-- the values just outside it.
	local scan = {}
	for step = math.round(PLATEAU_SCAN.from * 100), math.round(PLATEAU_SCAN.to * 100) do
		local option = step / 100
		local price = Ftue.boardPriceFor(option)
		local function gate2(extra: { [string]: any }): number
			local run: { [string]: any } = { design = "current", boost = option, boardPrice = price }
			for key, value in extra do
				run[key] = value
			end
			return percentile(Ftue.distribution(run :: any, PLATEAU_SCAN.seeds).gate2, 0.5)
		end
		table.insert(scan, {
			boost = option,
			one = gate2({}),
			three = gate2({ players = 3 }),
			slow = gate2({ extraDelay = 1 }),
		})
	end
	local function at(boostValue: number)
		for _, entry in scan do
			if math.abs(entry.boost - boostValue) < 1e-9 then
				return entry
			end
		end
		error(`boost {boostValue} is outside the plateau scan`)
	end
	-- The longest run of consecutive scanned boosts where `key` equals `value`.
	local function runOf(key: string, value: number): (number, number)
		local bestFirst, bestLast, first = 0, -1, nil
		for index, entry in scan do
			if entry[key] == value then
				first = first or index
				if index - first > bestLast - bestFirst then
					bestFirst, bestLast = first, index
				end
			else
				first = nil
			end
		end
		return bestFirst, bestLast
	end
	local plateau = at(boost).one
	table.insert(lines, "")
	table.insert(
		lines,
		string.format(
			"The gate 2 plateau: boosts %.2f .. %.2f in 0.01 steps, %d seeds each (gate 2 does not depend on the scripted chest).",
			PLATEAU_SCAN.from,
			PLATEAU_SCAN.to,
			PLATEAU_SCAN.seeds
		)
	)
	table.insert(lines, "")
	table.insert(lines, "| Player | Gate 2 on the plateau | Plateau | Just below | Just above |")
	table.insert(lines, "| --- | --- | --- | --- | --- |")
	for _, kind in
		{
			{ key = "one", label = "one player", value = plateau },
			{ key = "three", label = "three newcomers", value = plateau },
			{ key = "slow", label = "one player, +1 s per action", value = at(boost).slow },
		}
	do
		local first, last = runOf(kind.key, kind.value)
		local function edge(index: number): string
			local entry = scan[index]
			return if entry then string.format("%.2f: %s", entry.boost, clock(entry[kind.key])) else "outside the scan"
		end
		table.insert(
			lines,
			if last < first
				then string.format("| %s | %s | none in the scan | -- | -- |", kind.label, clock(kind.value))
				else string.format(
					"| %s | %s | %.2f .. %.2f | %s | %s |",
					kind.label,
					clock(kind.value),
					scan[first].boost,
					scan[last].boost,
					edge(first - 1),
					edge(last + 1)
				)
		)
	end
	for _, line in
		{
			"",
			"## A slower player (nothing is tuned for this)",
			"",
			"Seconds the player adds to every claim, send and sale (not the server's first sale), on top of the policy's timing.",
			"",
			"| Extra delay | Gate 2 | Gate 3 |",
			"| --- | --- | --- |",
		}
	do
		table.insert(lines, line)
	end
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
		if entry[1] % 1 == 0 or math.abs(entry[1] - tunedMultiple) <= 0.5 + 1e-9 then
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
	table.insert(
		lines,
		string.format(
			"Chosen: %.2f V, gate 3 at %s (the config's sum stays while its gate 3 is among the closest to 9:00; else the smallest of them -- stage 2 plan, R2).",
			tunedMultiple,
			clock(tunedGate3)
		)
	)
	table.insert(lines, "")

	local passed = boostOk
		and gate2Ok
		and gate3Ok
		and tuned
		and listOk
		and crabOk
		and crowdInside
		and incomeOk
		and eggOk
		and seaEventsOk
		and seaBossesOk
		and boundOk
		and rewardsOk
	table.insert(lines, `Overall: **{verdict(passed)}**`)
	table.insert(lines, "")
	return { markdown = table.concat(lines, "\n"), passed = passed }
end

if process.env.FTUE_NO_REPORT == "1" then
	return Ftue
end

-- Commit K: the distributions in the pool (--jobs J), the time to the
-- console, never to the report.
local started = os.clock()
local Parallel = require("./Parallel")
-- With one job Ftue counts here: Parallel.call would require this script
-- again as a module (the main script isn't in require's cache).
local jobCount = Parallel.jobCount()
local pooled = if jobCount > 1 then Parallel.run(Ftue.jobs(), jobCount).Ftue else nil
local result = Ftue.run(pooled)
fs.writeFile("reports/stage2_ftue.md", result.markdown)
print(result.markdown)
local total = os.clock() - started
print(string.format("[time] %6.1f s  Ftue in all (%d:%02d)", total, total // 60, total % 60))
print(
	if result.passed then "Ftue: PASS -- wrote reports/stage2_ftue.md" else "Ftue: FAIL -- wrote reports/stage2_ftue.md"
)
if not result.passed then
	process.exit(1)
end

return Ftue
