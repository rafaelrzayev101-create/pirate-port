-- SPEC_SYSTEMS §11 test 6, property test: random sequences of player
-- requests -- garbage arguments included (0, negatives, fractions, NaN,
-- math.huge, unknown ids, foreign ships) -- go through the same argument
-- check as the server (RemoteSchemas) and the same pure logic as the
-- services, with time passing and the server's timers ticking (free egg,
-- second dock, crab, funnel). After every step:
--   1. coins are whole and never negative; coinRemainder stays in [0, 1);
--   2. boards in the profile (normal-equivalents: gold = 3, rainbow = 15)
--      never exceed those bought plus those given by rewards, and
--      purchases never exceed the fleet's hull slots;
--   3. ftueBoost multiplies fish only, and only before flags.ftueBoostEnded
--      (checked against an independent revenue computation), and the flag
--      never goes back;
--   4. one-off events happen at most once and match their profile flags,
--      across random rejoins (the profile is copied and migrated, session
--      state is dropped): free egg <-> rewards.free_egg, crab chest <->
--      bosses.old_crab, scripted chest <-> its key; voyage chests equal the
--      first unloads that rolled one; ships equal docks (at most 2); at most
--      2 boards come from rewards; the first sale happens once; a sea's
--      first-entry event comes at most once, never in the first ten
--      minutes, matches its key, and its key is set only for an open sea;
--   5. the send on leave: no boat before the first voyage, only boats at
--      their docks, each once and departing now, chest pity untouched in
--      the quiet minutes, lastLeftAt set; it does happen, quiet or not;
--   6. the own fish market: the S in the profile matches the test's own
--      tracker, which survives every rejoin and decays by os.time(); fish
--      revenue is priced at it; fish is sold after a rejoin on a market
--      already moved (the S was kept, not reset);
--   7. ship classes (stage 3 plan, part 1): a ship's class never goes back
--      down the ladder and is never above the furthest sea's class; a
--      rebuild takes exactly the class price; a rejoin changes no class
--      and no equipped item;
--   8. speed from items (stage 3 plan, part 2, commit 2a): with three test
--      speed items equipped, unequipped and merged like any find, a ship's
--      voyage is never 0 and never longer than without items, and a voyage
--      keeps a duration above 0; with a test cook too, luck stays within
--      1..10 (commit 2b);
--   9. the seas' first-entry events and the aurora (commit B, own test):
--      from sea 1 to sea 7, each event is granted at most once and never
--      lost, and departuresLeft equals an independent count of the
--      aurora's departures spent; seas past the launch's last one never
--      open (commit A, own test);
--  10. the engine's autosend (commit 5.6, own test): in sea 7 with ships of
--      the line, a claim that unloads a ship with an engine sends it again
--      at once, one with cargo left waits, one without an engine stays at
--      its dock; every departure is counted, every unit carried is unloaded
--      or still on board, coins stay whole and non-negative;
--  11. barrels (stage 4 plan, S3, own test): each barrel pays at most once,
--      only to a player with 10:00 of play; a click after a teleport past
--      the slack, a dash of a second or more, or a jump to the barrel and a
--      click in one frame never pays, however long the wait (Barrels:
--      the ground path over any stretch of the server's record);
-- plus: inventory counts are whole and non-negative, warehouse stock stays
-- within capacity (Ships.capacity).

local Testkit = require("./testkit")
local RemoteGuard = require("../src/shared/logic/RemoteGuard")
local RemoteSchemas = require("../src/shared/logic/RemoteSchemas")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local Ships = require("../src/shared/logic/Ships")
local Warehouse = require("../src/shared/logic/Warehouse")
local Shipyard = require("../src/shared/logic/Shipyard")
local EggShop = require("../src/shared/logic/EggShop")
local Items = require("../src/shared/logic/Items")
local Forge = require("../src/shared/logic/Forge")
local Economy = require("../src/shared/logic/Economy")
local Gates = require("../src/shared/logic/Gates")
local Boss = require("../src/shared/logic/Boss")
local Rewards = require("../src/shared/logic/Rewards")
local SeaEvents = require("../src/shared/logic/SeaEvents")
local Onboarding = require("../src/shared/logic/Onboarding")
local FtueEvents = require("../src/shared/logic/FtueEvents")
local Slots = require("../src/shared/logic/Slots")
local Market = require("../src/shared/logic/Market")
local VoyageRewards = require("../src/shared/logic/VoyageRewards")
local Departures = require("../src/shared/logic/Departures")
local Pets = require("../src/shared/logic/Pets")
local Tavern = require("../src/shared/logic/Tavern")
local Catalog = require("../src/shared/logic/Catalog")
local CatalogRewards = require("../src/shared/logic/CatalogRewards")
local Barrels = require("../src/shared/logic/Barrels")
local config = require("../src/shared/data/config")
-- The game's items plus three speed items (no item in the data has a speed
-- effect yet, stage 3 part 2 commit 2a): sequences equip and merge them
-- like any find.
local items = table.clone(require("../src/shared/data/items"))
items.sail_fast_test = {
	id = "sail_fast_test",
	kind = "sail",
	name = "test",
	rarity = "rare",
	seaId = 2,
	effect = "sailSpeed",
	value = 0.5,
	power = 1,
}
items.mast_fast_test = {
	id = "mast_fast_test",
	kind = "mast",
	name = "test",
	rarity = "rare",
	seaId = 2,
	effect = "sailBoost",
	value = 0.2,
	power = 1,
}
items.crew_nav_test = {
	id = "crew_nav_test",
	kind = "crew",
	role = "navigator",
	name = "test",
	rarity = "rare",
	seaId = 2,
	effect = "speed",
	value = 0.1,
	power = 1,
}
items.crew_cook_test = {
	id = "crew_cook_test",
	kind = "crew",
	role = "cook",
	name = "test",
	rarity = "rare",
	seaId = 2,
	effect = "luck",
	value = 0.3,
	power = 1,
}
local SPEED_TEST_ITEMS = { "sail_fast_test", "mast_fast_test", "crew_nav_test" }
-- Auto-sell (stage 3 plan, part 4, decision 2) needs repeats of one common
-- with no slot: a test engine (the boats of these sequences have no engine
-- slot -- it comes with sea 7's class) from a test egg whose every rarity
-- holds only it.
items.engine_test = {
	id = "engine_test",
	kind = "engine",
	name = "test",
	rarity = "common",
	seaId = 1,
	power = 1,
}
local eggs = table.clone(require("../src/shared/data/eggs"))
eggs.egg_test_engine = { id = "egg_test_engine", seaId = 1, tier = "basic", inShop = true, pool = {} }
for _, rarity in config.eggs.rarityOrder do
	eggs.egg_test_engine.pool[rarity] = { "engine_test" }
end

local t = Testkit.new("Property")

local SEQUENCES = 120
local STEPS = 250
local T0 = 1_800_000_000

local GARBAGE: { any } =
	{ 0, -1, 1.5, -0.5, 0 / 0, math.huge, -math.huge, 1e308, "", "ship 1", "../x", "ALL", true, {} }
local SHIP_IDS = { "ship_1", "ship_2", "ship_3", "ship_9" }
local RESOURCES = { "fish", "fish", "banana", "pearl", "gold_bars" }
local ITEM_IDS = {
	"plank_pine",
	"plank_pine",
	"mast_spruce",
	"cannon_bronze_carved",
	"crew_sailor",
	"crew_ghost_cabin_boy",
	"nope_item",
	"sail_fast_test",
	"mast_fast_test",
	"crew_nav_test",
	"crew_cook_test",
	-- Pets (commit 5.3): merged and sold like any item, a worn one too.
	"pet_s3_rare",
	"pet_s3_rare",
	"pet_s4_epic",
}
local SLOT_IDS =
	{ "plank_1", "mast_1", "cannon_1", "cannon_2", "crew_1", "crew_2", "sail_1", "mast_9", "crew_01", "cannon_001" }
local VARIANTS = { "normal", "normal", "gold", "rainbow", "golden" }
-- Sea 1's, eggs of seas 2-3 (open or not yet), sea 7's (locked for long)
-- and a future one (never sold).
local EGG_IDS = {
	"egg_s1_basic",
	"egg_s1_basic",
	"egg_s1_gold",
	"egg_s2_basic",
	"egg_s3_basic",
	"egg_s7_basic",
	"egg_s9_basic",
	"egg_test_engine",
	"egg_test_engine",
}
local REMOTES = {
	"Voyage_Send",
	"Voyage_Send",
	"Voyage_Claim",
	"Voyage_Claim",
	"Warehouse_Sell",
	"Warehouse_Sell",
	"Egg_Open",
	"Item_Merge",
	"Item_Sell",
	"Item_AutoSell",
	"Ship_Equip",
	"Ship_Unequip",
	"Pet_Equip",
	"Pet_Unequip",
	"Gate_Unlock",
	"Shipyard_Buy",
	"Ship_Upgrade",
	"Boss_Fight",
	"Boss_Fight",
	"Reward_Claim",
	"Catalog_Seen",
	"Catalog_Seen",
}

local rng = {
	NextNumber = function(_self)
		return math.random()
	end,
}

local function pick<T>(list: { T }): T
	return list[math.random(1, #list)]
end

-- A valid-looking value most of the time, garbage sometimes.
local function maybe(valid: any): any
	if math.random() < 0.15 then
		return pick(GARBAGE)
	end
	return valid
end

local function randomCall(): (string, { n: number, [number]: any })
	local name = pick(REMOTES)
	local args
	if name == "Voyage_Send" or name == "Voyage_Claim" then
		args = table.pack(maybe(pick(SHIP_IDS)))
	elseif name == "Warehouse_Sell" then
		args = table.pack(maybe(pick(RESOURCES)), maybe(if math.random() < 0.5 then "all" else math.random(1, 250)))
	elseif name == "Egg_Open" then
		args = table.pack(maybe(pick(EGG_IDS)), maybe(pick({ 1, 1, 1, 3, 10 })))
	elseif name == "Item_Merge" then
		args = table.pack(maybe(pick(ITEM_IDS)), maybe(pick(VARIANTS)))
	elseif name == "Item_Sell" then
		args = table.pack(maybe(pick(ITEM_IDS)), maybe(pick(VARIANTS)), maybe(pick({ 1, 1, 1, 2, 5 })))
	elseif name == "Item_AutoSell" then
		args = table.pack(maybe(pick({ "common", "uncommon", "common", "rare" })), maybe(math.random() < 0.7))
	elseif name == "Ship_Equip" then
		args = table.pack(maybe(pick(SHIP_IDS)), maybe(pick(SLOT_IDS)), maybe(pick(ITEM_IDS)), maybe(pick(VARIANTS)))
	elseif name == "Ship_Unequip" then
		args = table.pack(maybe(pick(SHIP_IDS)), maybe(pick(SLOT_IDS)))
	elseif name == "Pet_Equip" then
		args = table.pack(
			maybe(pick({ "pet_1", "pet_2", "pet_01", "pet_0" })),
			maybe(pick({ "pet_s3_rare", "pet_s3_rare", "pet_s4_epic", "crew_sailor", "nope_pet" })),
			maybe(pick(VARIANTS))
		)
	elseif name == "Pet_Unequip" then
		args = table.pack(maybe(pick({ "pet_1", "pet_2", "pet_1x" })))
	elseif name == "Gate_Unlock" then
		args = table.pack(maybe(math.random(1, 4)))
	elseif name == "Shipyard_Buy" then
		args = table.pack(
			maybe(
				pick({ "plank_pine", "plank_pine", "dock_2", "plank_oak", "sloop", "sloop", "brig", "boat", "future_9" })
			)
		)
	elseif name == "Ship_Upgrade" then
		args = table.pack(maybe(pick(SHIP_IDS)), maybe(pick({ "cargo", "speed", "luck" })))
	elseif name == "Boss_Fight" then
		args = table.pack(maybe(pick({ "old_crab", "old_crab", "kraken" })))
	elseif name == "Catalog_Seen" then
		args = table.pack(maybe(pick({ 1, 1, 1, 2, 3, 7, 8, 0, 1.5 })))
	else
		args = table.pack(maybe("ftue"), maybe(pick({ "free_egg", "free_egg", "gold_rush" })))
	end
	if math.random() < 0.05 then
		args.n += 1 -- an extra argument
		args[args.n] = 1
	end
	return name, args
end

-- Every copy the player has: in the hold and equipped (any variant).
local function allCopies(data): number
	local total = 0
	for _, entry in data.inventory do
		total += entry.normal + entry.gold + entry.rainbow
	end
	for _, ship in data.ships do
		for _ in ship.equipped do
			total += 1
		end
	end
	-- Worn pets (commit 5.3).
	for _ in (data.pets and data.pets.equipped or {}) :: any do
		total += 1
	end
	return total
end

local function deepEqualTables(a, b): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for key, value in a do
		if not deepEqualTables(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

local function boardEquivalents(data): number
	local weight = { normal = 1, gold = 3, rainbow = 15 }
	local total = 0
	local entry = data.inventory.plank_pine
	if entry ~= nil then
		total += entry.normal + 3 * entry.gold + 15 * entry.rainbow
	end
	for _, ship in data.ships do
		for _, equipped in ship.equipped do
			if equipped.id == "plank_pine" then
				total += weight[equipped.variant]
			end
		end
	end
	return total
end

-- Expected sale revenue, computed independently of Warehouse.sell.
local function expectedRevenue(entry, S: number, resourceId: string, amount, boostEnded: boolean, data, now: number)
	local seaId = Warehouse.seaOf(resourceId, config) :: number
	local base, K = config.seas[seaId].baseValue, config.market.K
	local held = entry.units + entry.goldUnits + entry.rainbowUnits
	local left = if amount == "all" then held else amount
	local revenue = 0
	for _, batch in { { entry.units, 1 }, { entry.goldUnits, 5 }, { entry.rainbowUnits, 20 } } do
		local q = math.min(batch[1], left)
		if q > 0 then
			revenue += base * K * math.log((K + S + q) / (K + S)) * batch[2]
			S += q
			left -= q
		end
	end
	if resourceId == "fish" and not boostEnded then
		revenue *= config.ftue.boost
	end
	local coinsMult = if data.boosts.coins.expiresAt > now then data.boosts.coins.mult else 1
	local caravanMult = if data.boosts.caravan.expiresAt > now then data.boosts.caravan.mult else 1
	return revenue * math.max(coinsMult, caravanMult)
end

-- Counted over all sequences: the send on leave must actually happen,
-- also in the quiet first minutes.
local leaveSends, quietLeaveSends = 0, 0
-- Fish sold on a market already moved before a rejoin (the own S survived).
local ownSalesAfterRejoin = 0
-- Ships rebuilt into a new class (the sequences must reach it).
local rebuilds = 0
-- Items sold by hand and by auto-sell (the sequences must reach both).
local itemsSold, autoSold = 0, 0
-- Items taken off a ship at its dock; swaps tried off a ship at sea.
local unequips, swapsTried, forgedSlots = 0, 0, 0
-- Pets put on or taken off, and merges that took a worn pet (commit 5.3).
local petMoves, petWornMerges = 0, 0
-- Commit G: the NEW rows Catalog_Seen cleared.
local catalogSeenCleared = 0
-- Commit H: the section rewards paid, and paid by a load's check.
local catalogPaid, catalogPaidAtRejoin, catalogCosmetics = 0, 0, 0
-- Commit J: the master's thresholds paid, paid by a load's check, the
-- secret titles.
local masterPaid, masterPaidAtRejoin, secretPaid = 0, 0, 0
-- Gold finds put in just before a leave (commit J).
local masterInjected = 0
-- Steps that touched a ship back with its cargo and kept its voyage (5.6a).
local readyKept = 0
-- Replacements and «Снять» done on a ship back with its cargo (5.6a).
local readyActs = 0
-- Rebuilds of a ship back with its cargo (5.6a).
local readyRebuilds = 0
-- First-entry events granted (counted at each check; the sequences must
-- reach them).
local firstEntryGrants = 0
local QUIET_UNTIL = config.ftue.quietEvents.untilSeconds
-- Departures with a speed item on board, and merges of a speed item (the
-- sequences must reach both).
local speedySends, speedyMerges = 0, 0
-- Departures to a sea nearer than the furthest open one (a ship of an
-- older class keeps its own sea): the route rule is exercised.
local nearerRouteSends = 0
-- Eggs bought past gate 2, at the furthest sea's price; eggs refused as
-- beyond the furthest open sea.
local furtherSeaEggs = 0
local lockedEggs = 0
-- Eggs bought with luck above 1 from a cook (the sequences must reach it).
local luckyEggs = 0

local function runSequence(seed: number)
	math.randomseed(seed)
	local data = ProfileSchema.template()
	-- The book's start marks, as every profile load gives (commit G); sea
	-- 1's section at 6 of 21, so a find reaches its 30% (commits H, I) --
	-- at 10 on even seeds, so one reaches 50% and its flag.
	Catalog.startMarks(data, config)
	local startRows = if seed % 2 == 0 then 10 else 6
	for _, row in Catalog.rows(1, items, config) do
		if (Catalog.progress(data, 1, items, config)) >= startRows then
			break
		end
		if Catalog.counted(items[row.itemId], row.variant, config) then
			Catalog.mark(data, row.itemId, row.variant)
		end
	end
	-- Sea 1's «Мастер коллекции» track (commit J) one row short of its 50
	-- or 75% (of this test's rows: its test items are on the track too), so
	-- a find reaches it; rainbow and mythic rows first, so gold rows of
	-- sea 1's items stay to find before a rejoin.
	local _, trackTotal = Catalog.masterProgress(data, 1, items, config)
	local function oneShort(pct: number): number
		return math.ceil(pct * trackTotal / 100) - 1
	end
	local trackRows = if seed % 3 == 0 then oneShort(50) elseif seed % 3 == 1 then oneShort(75) else 0
	for _, variant in { "rainbow", "normal", "gold" } do
		for _, row in Catalog.rows(1, items, config) do
			if (Catalog.masterProgress(data, 1, items, config)) >= trackRows then
				break
			end
			if row.variant == variant and Catalog.inMaster(items[row.itemId], row.variant, config) then
				Catalog.mark(data, row.itemId, row.variant)
			end
		end
	end
	-- A few copies of the speed and cook test items, to equip and merge.
	for _, id in SPEED_TEST_ITEMS do
		Items.add(data, id, "normal", math.random(1, 4))
	end
	Items.add(data, "crew_cook_test", "normal", math.random(1, 4))
	-- Pets of seas 3-4 (commit 5.3), to put on and take off once sea 3 opens;
	-- three or four of one, so a worn copy and two in the hold can merge.
	Items.add(data, "pet_s3_rare", "normal", math.random(3, 4))
	Items.add(data, "pet_s4_epic", "normal", math.random(0, 2))
	local now = T0
	-- The server's market (marketScope "server"): one per server, it stays
	-- across these rejoins to the same server.
	local market = {}
	-- The player's own fish market (marketScope "player"), tracked by the
	-- test itself: it survives every rejoin and decays by os.time().
	local own: { [string]: { S: number, at: number } } = {}
	local rejoinedSinceFishSale = false
	local boardsGranted = 0
	local boostEndedSeen = false
	-- One-off events, counted by the test itself.
	local scriptedKey = config.ftue.quietEvents.scriptedChest.key
	local grantsByKey: { [string]: number } = {}
	-- Commit H: the book's section rewards granted, by key; the roll of
	-- "left before the sync", apart from math.random.
	local catalogKeys: { [string]: number } = {}
	local syncRoll = seed * 7919 + 1
	local freeEggOpens = 0
	local voyageChestsRolled, voyageChestsGranted = 0, 0
	local firstSales = 0
	-- Session state, dropped on rejoin: the 5-second first-sale timer.
	local firstSaleAt: number? = nil
	-- The highest class (by its sea) each ship has had.
	local classSeaSeen: { [string]: number } = {}

	local function ctx(seaId: number?)
		return { rng = rng, cfg = config, eggs = eggs, items = items, now = now, seaId = seaId or data.seaUnlocked }
	end

	-- Copies that came in and went out during the current step: the copies
	-- in the hold and on the ships change only by these (stage 3 plan,
	-- part 4: given, bought, sold, merged).
	local stepIn, stepOut = 0, 0

	-- An egg's find (stage 3 plan, part 4, decision 2): a new one is always
	-- kept; an auto-sold one leaves at least one merge of copies behind.
	local function checkAutoSold(result)
		if result.isNew then
			Testkit.expectTrue(
				Items.count(data, result.itemId, result.variant) >= 1,
				`seed {seed}: a new find {result.itemId} left the hold`
			)
		end
		if result.autoSold then
			stepOut += 1
			autoSold += 1
			Testkit.expectTrue(
				not result.isNew and result.variant == "normal",
				`seed {seed}: auto-sold a new or gold find`
			)
			Testkit.expectTrue(
				Items.count(data, result.itemId, "normal") >= config.merge.requirements[1],
				`seed {seed}: auto-sell left fewer than one merge of {result.itemId}`
			)
			Testkit.expectTrue(data.stats.playSeconds >= QUIET_UNTIL, `seed {seed}: auto-sold in the first ten minutes`)
			Testkit.expectEqual(
				Items.slotFor(data, result.itemId, "normal", config, items),
				nil,
				`seed {seed}: auto-sold {result.itemId} that had a slot`
			)
			Testkit.expectTrue(
				data.settings.autoSell[items[result.itemId].rarity] == true,
				`seed {seed}: auto-sold {result.itemId} with its checkbox off`
			)
		end
	end

	local function grant(reward, seaId: number?)
		local ok, parts = Rewards.grant(data, reward, ctx(seaId))
		if ok then
			if reward.key ~= nil then
				grantsByKey[reward.key] = (grantsByKey[reward.key] or 0) + 1
			end
			for _, part in parts do
				if part.kind == "item" and part.itemId == "plank_pine" then
					boardsGranted += part.count
				end
				if part.kind == "item" then
					stepIn += part.count
				elseif part.kind == "egg" then
					stepIn += 1
					checkAutoSold(part.result)
				end
			end
		end
	end

	local function supply(resourceId: string): number
		local entry = market[resourceId]
		if entry == nil then
			return 0
		end
		return Market.decaySupply(entry.S, (now - entry.at) / 60, config.market.decayPerMinute)
	end

	local function ownSupply(resourceId: string): number
		local entry = own[resourceId]
		if entry == nil then
			return 0
		end
		return entry.S * 0.95 ^ (math.max(0, now - entry.at) / 60)
	end

	-- The section rewards as the server checks them on a sync (commit H):
	-- each key once, the coins exactly the thresholds', and after it a
	-- threshold reached is a threshold paid (nothing lost).
	local function serverCheck(context: string, atRejoin: boolean)
		local where = `seed {seed}, {context}`
		local coinsBefore = data.coins
		local granted = CatalogRewards.grantDue(data, config, items, ctx(nil))
		local expected = 0
		for _, given in granted do
			local key = CatalogRewards.key(given.seaId, given.pct)
			catalogKeys[key] = (catalogKeys[key] or 0) + 1
			Testkit.expectEqual(catalogKeys[key], 1, `{where}: {key} granted more than once`)
			local index = table.find(config.catalog.rewards.thresholds, given.pct) :: number
			expected += CatalogRewards.coins(given.seaId, index, config)
			catalogPaid += 1
			catalogPaidAtRejoin += if atRejoin then 1 else 0
			catalogCosmetics += if given.cosmetic ~= nil then 1 else 0
		end
		Testkit.expectEqual(data.coins - coinsBefore, expected, `{where}: the book's coins`)
		-- «Мастер коллекции» (commit J), after the main track as the server:
		-- each key once, no coins; a track threshold's key exactly when it
		-- is reached, its cosmetic exactly with its key; a secret title,
		-- key and record exactly when a row of the sea's secret item is
		-- found.
		local coinsBeforeMaster = data.coins
		for _, given in CatalogRewards.grantMasterDue(data, config, items, ctx(nil)) do
			local key = if given.track == "secret"
				then CatalogRewards.secretKey(given.seaId)
				else CatalogRewards.masterKey(given.seaId, given.pct)
			catalogKeys[key] = (catalogKeys[key] or 0) + 1
			Testkit.expectEqual(catalogKeys[key], 1, `{where}: {key} granted more than once`)
			if given.track == "secret" then
				secretPaid += 1
			else
				masterPaid += 1
				masterPaidAtRejoin += if atRejoin then 1 else 0
			end
		end
		Testkit.expectEqual(data.coins, coinsBeforeMaster, `{where}: the master's track paid coins`)
		for _, seaId in Catalog.sections(config) do
			local seaKey = tostring(seaId)
			local found, total = Catalog.masterProgress(data, seaId, items, config)
			for _, pct in config.catalog.master.thresholds do
				local key = CatalogRewards.masterKey(seaId, pct)
				local claimed = data.rewards[key] == "claimed"
				Testkit.expectEqual(
					claimed,
					CatalogRewards.reached(found, total, pct),
					`{where}: {key} paid vs reached ({found} of {total})`
				)
				local kind = config.catalog.master.cosmetics[pct]
				Testkit.expectEqual(
					data.cosmetics[kind][seaKey] == true,
					claimed,
					`{where}: {kind} of sea {seaId} vs {key}`
				)
			end
			local secretRow = false
			for _, row in Catalog.rows(seaId, items, config) do
				if Catalog.isSecret(items[row.itemId]) and Catalog.has(data, row.itemId, row.variant) then
					secretRow = true
				end
			end
			local secretKey = CatalogRewards.secretKey(seaId)
			Testkit.expectEqual(data.rewards[secretKey] == "claimed", secretRow, `{where}: {secretKey} vs a find`)
			Testkit.expectEqual(data.cosmetics.secretTitles[seaKey] == true, secretRow, `{where}: secret title {seaId}`)
			Testkit.expectEqual(data.catalogSecrets[seaKey] ~= nil, secretRow, `{where}: secret record {seaId}`)
		end
		for _, seaId in Catalog.sections(config) do
			local found, total = Catalog.progress(data, seaId, items, config)
			for _, pct in config.catalog.rewards.thresholds do
				local key = CatalogRewards.key(seaId, pct)
				Testkit.expectEqual(
					data.rewards[key] == "claimed",
					CatalogRewards.reached(found, total, pct),
					`{where}: {key} paid vs reached ({found} of {total})`
				)
				-- A threshold's cosmetic is held exactly when its key is
				-- claimed (commit I).
				local kind = config.catalog.rewards.cosmetics[pct]
				if kind ~= nil then
					Testkit.expectEqual(
						data.cosmetics[kind][tostring(seaId)] == true,
						data.rewards[key] == "claimed",
						`{where}: {kind} of sea {seaId} vs {key}`
					)
				end
			end
		end
	end

	local function check(context: string)
		local where = `seed {seed}, {context}`
		for resourceId, entry in data.market do
			Testkit.expectTrue(entry.S >= 0 and entry.S < math.huge, `{where}: own {resourceId} S {entry.S}`)
		end
		Testkit.expectTrue(data.coins == data.coins and data.coins % 1 == 0, `{where}: coins {data.coins} not whole`)
		Testkit.expectTrue(data.coins >= 0 and data.coins < math.huge, `{where}: coins {data.coins} out of range`)
		Testkit.expectTrue(data.coinRemainder >= 0 and data.coinRemainder < 1, `{where}: remainder`)
		Testkit.expectTrue(
			boardEquivalents(data) <= data.shipyard.boardsBought + boardsGranted,
			`{where}: {boardEquivalents(data)} boards > bought {data.shipyard.boardsBought} + granted {boardsGranted}`
		)
		Testkit.expectTrue(data.shipyard.boardsBought <= Slots.fleetCount(data, "plank", config), `{where}: over cap`)
		-- Pets (commit 5.3): no more worn than open slots, each in an open
		-- slot, the owner's caps.
		local worn = 0
		for slotId in data.pets.equipped do
			worn += 1
			Testkit.expectTrue(
				Pets.openSlot(data, slotId, config) ~= nil,
				`{where}: a pet in {slotId}, not an open slot`
			)
		end
		Testkit.expectTrue(worn <= Pets.slotCount(data.seaUnlocked, config), `{where}: {worn} pets worn`)
		Testkit.expectTrue(Pets.coinMult(data, items, config) <= 1 + config.pets.coinCap + 1e-12, `{where}: pet coins`)
		Testkit.expectTrue(Pets.luckMult(data, items, config) <= 1 + config.pets.luckCap + 1e-12, `{where}: pet luck`)
		-- Every worn item sits in a real slot of its ship's class.
		for shipId, ship in data.ships do
			local real = {}
			for _, slotId in Slots.ids(ship.class, config) do
				real[slotId] = true
			end
			for slotId in ship.equipped do
				Testkit.expectTrue(real[slotId] == true, `{where}: {shipId} wears {slotId}, not a slot of {ship.class}`)
			end
		end
		if boostEndedSeen then
			Testkit.expectTrue(data.flags.ftueBoostEnded, `{where}: ftueBoostEnded went back`)
		end
		boostEndedSeen = data.flags.ftueBoostEnded
		for itemId, entry in data.inventory do
			for _, variant in Items.VARIANTS do
				local count = entry[variant]
				Testkit.expectTrue(count >= 0 and count % 1 == 0, `{where}: {itemId} {variant} = {count}`)
			end
		end
		for resourceId, entry in data.warehouse do
			Testkit.expectTrue(
				Ships.warehouseTotal(entry) <= Ships.capacity(data.seaUnlocked, config),
				`{where}: warehouse {resourceId} over capacity`
			)
		end
		-- 4. One-off events.
		Testkit.expectTrue(freeEggOpens <= 1, `{where}: free egg opened {freeEggOpens} times`)
		Testkit.expectEqual(freeEggOpens == 1, data.rewards.free_egg == "claimed", `{where}: free egg vs its flag`)
		local crabGrants = grantsByKey.boss_old_crab or 0
		Testkit.expectTrue(crabGrants <= 1, `{where}: crab chest given {crabGrants} times`)
		Testkit.expectEqual(crabGrants == 1, data.bosses.old_crab == "defeated", `{where}: crab chest vs its flag`)
		-- A sea's first-entry event: at most once, claimed exactly when
		-- granted, and only for an open sea.
		for seaId = 1, #config.seas do
			local key = SeaEvents.keyFor(seaId)
			local given = grantsByKey[key] or 0
			Testkit.expectTrue(given <= 1, `{where}: {key} given {given} times`)
			Testkit.expectEqual(given == 1, data.rewards[key] == "claimed", `{where}: {key} vs its key`)
			if data.rewards[key] ~= nil then
				Testkit.expectTrue(data.seaUnlocked >= seaId, `{where}: {key} set with sea {data.seaUnlocked} open`)
				Testkit.expectTrue(SeaEvents.eventOf(seaId, config) ~= nil, `{where}: {key} for a sea without one`)
			end
			if given == 1 then
				firstEntryGrants += 1
			end
		end
		local scriptedGrants = grantsByKey[scriptedKey] or 0
		Testkit.expectTrue(scriptedGrants <= 1, `{where}: scripted chest given {scriptedGrants} times`)
		Testkit.expectEqual(
			scriptedGrants == 1,
			data.rewards[scriptedKey] == "claimed",
			`{where}: scripted chest vs its key`
		)
		local chestsAtSea = 0
		for _, ship in data.ships do
			local voyage = ship.voyage
			if voyage ~= nil and config.voyage.chestContents[voyage.event] ~= nil and not voyage.unloadStarted then
				chestsAtSea += 1
			end
		end
		Testkit.expectEqual(
			voyageChestsGranted + chestsAtSea,
			voyageChestsRolled,
			`{where}: voyage chests granted + still at sea vs rolled at departure`
		)
		local shipCount = 0
		for _ in data.ships do
			shipCount += 1
		end
		Testkit.expectEqual(shipCount, data.docks, `{where}: {shipCount} ships for {data.docks} docks`)
		Testkit.expectTrue(data.docks <= 2, `{where}: {data.docks} docks`)
		local luck = EggShop.luck(data, now, config, items)
		Testkit.expectTrue(luck >= 1 and luck <= EggShop.MAX_LUCK, `{where}: luck {luck}`)
		for shipId, ship in data.ships do
			local route = Ships.routeSea(data, ship, config)
			local with = Ships.duration(data, ship, route, config, items)
			local without = Ships.duration(data, ship, route, config, {})
			Testkit.expectTrue(with > 0 and with <= without + 1e-9, `{where}: {shipId} duration {with} vs {without}`)
			if ship.voyage ~= nil then
				Testkit.expectTrue(ship.voyage.duration > 0, `{where}: {shipId} voyage duration`)
			end
		end
		local topSea = config.shipClasses[Ships.classForSea(data.seaUnlocked, config)].seaId
		for shipId, ship in data.ships do
			local classSea = config.shipClasses[ship.class].seaId
			Testkit.expectTrue(classSea <= topSea, `{where}: {shipId} is a {ship.class} above the furthest sea`)
			Testkit.expectTrue(
				classSea >= (classSeaSeen[shipId] or 0),
				`{where}: {shipId} went down the class ladder to {ship.class}`
			)
			classSeaSeen[shipId] = classSea
		end
		Testkit.expectTrue(boardsGranted <= 2, `{where}: {boardsGranted} boards from rewards`)
		Testkit.expectTrue(firstSales <= 1, `{where}: {firstSales} automatic first sales`)
	end

	-- Sells resourceId on its market, as SellService does: the server's S
	-- for a shared market, the profile's own S for fish. Returns the S the
	-- sale should have been priced at, by the test's own bookkeeping.
	local function sell(resourceId: string, amount: number | string)
		local scope = Warehouse.marketScope(resourceId, config)
		local serverS = if scope == "server" then supply(resourceId) else 0
		local S = if scope == "player" then ownSupply(resourceId) else serverS
		local held = Warehouse.stock(data, resourceId)
		local ok, result = Warehouse.sellOnMarket(data, serverS, resourceId, amount, now, config)
		if ok then
			if scope == "player" then
				if rejoinedSinceFishSale and S > 0 then
					ownSalesAfterRejoin += 1
				end
				rejoinedSinceFishSale = false
				local units = if amount == "all" then held else amount :: number
				own[resourceId] = { S = S + units, at = now }
				Testkit.expectEqual(result.newServerS, nil, `seed {seed}: own market reported a server S`)
				Testkit.expectClose(
					data.market[resourceId].S,
					own[resourceId].S,
					1e-9 * math.max(1, own[resourceId].S),
					`seed {seed}: own {resourceId} S in the profile`
				)
			else
				market[resourceId] = { S = result.newServerS, at = now }
			end
		end
		return ok, result, S
	end

	-- A rejoin: leaving sends the boats standing at their docks out once
	-- (Departures.beforeRelease), the saved profile comes back through
	-- migrate, session state is gone, and an owed first sale happens on
	-- join (SellService).
	local function rejoin()
		local idleBefore = {}
		for shipId, ship in data.ships do
			idleBefore[shipId] = Ships.state(ship, now) == "Idle"
		end
		local pityBefore = data.chestPity
		local quiet = FtueEvents.forcedDeparture(data, config) ~= nil
		local firstVoyageDone = data.stats.voyages > 0
		local voyagesBefore = data.stats.voyages
		local sent = Departures.beforeRelease(data, now, rng, config, items)
		Testkit.expectEqual(data.stats.voyages, voyagesBefore + #sent, `seed {seed}: one voyage per boat sent on leave`)
		if firstVoyageDone then
			for shipId, wasIdle in idleBefore do
				if wasIdle then
					Testkit.expectEqual(
						Ships.state(data.ships[shipId], now),
						"AtSea",
						`seed {seed}: {shipId} stayed docked`
					)
				end
			end
			leaveSends += #sent
			if quiet then
				quietLeaveSends += #sent
			end
		end
		Testkit.expectTrue(firstVoyageDone or #sent == 0, `seed {seed}: a boat left before the first voyage`)
		local seen = {}
		for _, shipId in sent do
			Testkit.expectTrue(idleBefore[shipId], `seed {seed}: {shipId} left on leave without standing at its dock`)
			Testkit.expectEqual(seen[shipId], nil, `seed {seed}: {shipId} sent twice on one leave`)
			seen[shipId] = true
			Testkit.expectEqual(data.ships[shipId].voyage.departedAt, now, `seed {seed}: {shipId} departs now`)
			if config.voyage.chestContents[data.ships[shipId].voyage.event] ~= nil then
				voyageChestsRolled += 1
			end
		end
		if quiet then
			Testkit.expectEqual(data.chestPity, pityBefore, `seed {seed}: a quiet leave changed chest pity`)
		end
		Testkit.expectEqual(data.stats.lastLeftAt, now, `seed {seed}: lastLeftAt`)
		local ok, loaded = ProfileSchema.migrate(ProfileSchema.deepCopy(data))
		Testkit.expectTrue(ok, `seed {seed}: the profile did not load back`)
		-- As PlayerData's load: the book's start marks, no "NEW" (commit G).
		local newBefore = ProfileSchema.deepCopy(loaded.catalogNew)
		Catalog.startMarks(loaded, config)
		Testkit.expectTrue(deepEqualTables(loaded.catalogNew, newBefore), `seed {seed}: start marks set NEW`)
		for shipId, ship in data.ships do
			local back = loaded.ships[shipId]
			Testkit.expectEqual(back.class, ship.class, `seed {seed}: {shipId} class after a rejoin`)
			for slotId, equipped in ship.equipped do
				local same = back.equipped[slotId]
				Testkit.expectTrue(
					same ~= nil and same.id == equipped.id and same.variant == equipped.variant,
					`seed {seed}: {shipId} {slotId} after a rejoin`
				)
			end
		end
		data = loaded
		-- The first full sync on load checks the rewards (commit H).
		serverCheck("rejoin", true)
		firstSaleAt = nil
		rejoinedSinceFishSale = true
		local due = Warehouse.firstSaleDue(data, config)
		if due ~= nil and sell(due, "all") then
			firstSales += 1
		end
	end

	for step = 1, STEPS do
		local copiesStart = allCopies(data)
		stepIn, stepOut = 0, 0
		-- What every ship at sea wears now (stage 3 plan, part 4, decision
		-- 3): while it is still at sea on the same voyage, an occupied slot
		-- stays occupied by the same item, its variant may only grow (a merge
		-- in place). A ship back with its cargo stands at its dock (commit
		-- 5.6a): there a replacement is allowed.
		local wornAtSea = {}
		for shipId, ship in data.ships do
			if ship.voyage ~= nil then
				local worn = {}
				for slotId, equipped in ship.equipped do
					worn[slotId] = { id = equipped.id, tier = Ships.VARIANT_TIER[equipped.variant] }
				end
				wornAtSea[shipId] = { departedAt = ship.voyage.departedAt, worn = worn }
			end
		end
		-- Time passes; the server's timers tick (PlayerData, EggService,
		-- ProgressService, BossService, OnboardingService).
		local dt = math.random(0, 30)
		now += dt
		data.stats.playSeconds += dt
		-- The voyages of ships back with their cargo (commit 5.6a): a
		-- replacement, «Снять» or a rebuild at the dock leaves the voyage's
		-- sea, cargo and length as they sailed.
		local readyVoyages = {}
		for shipId, ship in data.ships do
			if Ships.state(ship, now) == "Ready" then
				local voyage = ship.voyage
				readyVoyages[shipId] = {
					departedAt = voyage.departedAt,
					seaId = voyage.seaId,
					cargo = voyage.cargo,
					duration = voyage.duration,
				}
			end
		end
		if data.rewards.free_egg == nil and data.stats.playSeconds >= config.ftue.freeEggAtSeconds then
			data.rewards.free_egg = "ready"
		end
		if Gates.dock2Status(data, config) == "ready" then
			Gates.completeDock2(data, config)
		end
		for bossId, def in config.bosses do
			if Boss.status(data, bossId) == "locked" and Boss.shouldOpen(data, def, config) then
				data.bosses[bossId] = "available"
			end
		end
		Onboarding.advance(data, items)
		-- Now and then a legitimate windfall, to reach upgrades and gates.
		if math.random() < 0.03 then
			grant({ kind = "coins", amount = math.random() * 20000 })
		end

		if math.random() < 0.04 then
			-- Commit J: finds just before a leave, first checked by the load's
			-- check -- a gold copy of a sea-1 item whose gold row is not found
			-- (no boards: a gold board counts as three), and the secret crew.
			if seed % 3 ~= 2 then
				for _, row in Catalog.rows(1, items, config) do
					local def = items[row.itemId]
					if
						row.variant == "gold"
						and def.kind ~= "plank"
						and Catalog.inMaster(def, "gold", config)
						and not Catalog.has(data, row.itemId, "gold")
					then
						grant({ kind = "item", itemId = row.itemId, variant = "gold" })
						masterInjected += 1
						break
					end
				end
			end
			if seed % 4 == 1 and not Catalog.has(data, "crew_ghost_cabin_boy", "normal") then
				grant({
					kind = "item",
					itemId = "crew_ghost_cabin_boy",
					variant = if seed % 8 == 1 then "normal" else "gold",
				})
			end
			rejoin()
			check(`step {step} (rejoin)`)
		end
		-- The first sale's 5-second timer (SellService), if still running.
		if firstSaleAt ~= nil and now >= firstSaleAt then
			firstSaleAt = nil
			local due = Warehouse.firstSaleDue(data, config)
			if due ~= nil and sell(due, "all") then
				firstSales += 1
			end
		end

		local name, args = randomCall()
		-- A worn pet with one copy short in the hold: now and then the merge
		-- that takes the worn one (commit 5.3), so the case doesn't hang on
		-- the random requests' luck (commit J's finds moved them).
		for _, worn in data.pets.equipped do
			local needed = config.merge.requirements[if worn.variant == "normal" then 1 else 2]
			if Items.count(data, worn.id, worn.variant) == needed - 1 and math.random() < 0.3 then
				name, args = "Item_Merge", table.pack(worn.id, worn.variant)
				break
			end
		end
		local offeredEquip = false
		if name == "Ship_Equip" and math.random() < 0.5 then
			-- The "Надеть" button: an owned copy into its best slot, as the
			-- client sends it (keeps sequences reaching the crab).
			local owned = {}
			for itemId, entry in data.inventory do
				for _, variant in Items.VARIANTS do
					if entry[variant] > 0 then
						table.insert(owned, { itemId, variant })
					end
				end
			end
			if #owned > 0 then
				local choice = pick(owned)
				local shipId, slotId = Items.bestSlotAtDock(data, choice[1], choice[2], config, items, now)
				if shipId ~= nil then
					args = table.pack(shipId, slotId, choice[1], choice[2])
					offeredEquip = true
				end
			end
			-- Now and then a forged slot id for a copy the player owns
			-- (fix(slots)): "<kind>_0<n>" read as seat n once; the server
			-- must refuse it, or the real-slot invariant fails.
			local forged = nil
			if #owned > 0 and math.random() < 0.3 then
				local choice = pick(owned)
				local kind = items[choice[1]].kind
				forged = table.pack(pick({ "ship_1", "ship_2" }), `{kind}_0{math.random(1, 2)}`, choice[1], choice[2])
				args = forged
				offeredEquip = false
			end
			-- Now and then a swap off a ship at sea (stage 3 plan, part 4,
			-- decision 3): an owned item into an occupied slot of its kind;
			-- the server must refuse it, or the at-sea check below fails.
			if math.random() < 0.3 then
				local swaps = {}
				for shipId, ship in data.ships do
					-- At sea only: a ship back with its cargo stands at its dock
					-- (commit 5.6a), a swap there is allowed.
					if Ships.state(ship, now) == "AtSea" then
						for slotId in ship.equipped do
							local kind = Slots.kindOf(ship.class, slotId, config)
							for _, copy in owned do
								if items[copy[1]] ~= nil and items[copy[1]].kind == kind then
									table.insert(swaps, { shipId, slotId, copy[1], copy[2] })
								end
							end
						end
					end
				end
				if #swaps > 0 then
					args = table.pack(table.unpack(pick(swaps)))
					offeredEquip = false
					swapsTried += 1
				end
			end
			-- Counted only when the forged call is the one that goes.
			if forged ~= nil and args == forged then
				forgedSlots += 1
			end
		end
		-- The book's "NEW" before the request (commit G).
		local newBefore = table.clone(data.catalogNew)
		local bookBefore = ProfileSchema.deepCopy(data.catalog)
		local mutationsBefore = ProfileSchema.deepCopy(data.mutationCatalog)
		if RemoteGuard.validate(RemoteSchemas[name], args) then
			local a1, a2, a3, a4 = args[1], args[2], args[3], args[4]
			if name == "Catalog_Seen" then
				local ok, result = Catalog.seen(data, a1, items, config)
				if ok then
					catalogSeenCleared += result.cleared
				end
			elseif name == "Voyage_Send" then
				if Departures.sendWithRules(data, a1, now, rng, config, items) then
					-- A ship sails to its class's sea, never past the furthest
					-- open one (owner, stage 3 plan, part 1, decision 2).
					local sentShip = data.ships[a1]
					local voyageSea = sentShip.voyage.seaId
					local classSea = config.shipClasses[sentShip.class].seaId
					Testkit.expectEqual(voyageSea, math.min(classSea, data.seaUnlocked), `seed {seed}: route`)
					Testkit.expectTrue(voyageSea <= data.seaUnlocked, `seed {seed}: sea {voyageSea} not open`)
					if voyageSea < data.seaUnlocked then
						nearerRouteSends += 1
					end
					if Ships.itemSpeed(data.ships[a1], items, config) > 0 then
						speedySends += 1
					end
					if config.voyage.chestContents[data.ships[a1].voyage.event] ~= nil then
						voyageChestsRolled += 1
					end
				end
			elseif name == "Voyage_Claim" then
				local ok, result = Ships.claim(data, a1, now, config)
				if ok then
					-- As VoyageService: a ship with an engine leaves again once
					-- unloaded (commit 5.6; no boat has an engine slot here).
					Departures.afterClaim(data, a1, now, rng, config, items)
					if data.stats.sales == 0 and firstSaleAt == nil then
						firstSaleAt = now + config.ftue.autoSellDelaySeconds
					end
					for _, chest in VoyageRewards.afterClaim(data, result, rng, config) do
						if chest.source == "voyage" then
							voyageChestsGranted += 1
						end
						Testkit.expectTrue(
							chest.source ~= "first_entry" or data.stats.playSeconds >= QUIET_UNTIL,
							`seed {seed} step {step}: a first-entry event in the first ten minutes`
						)
						grant(chest.reward, chest.seaId)
					end
				end
			elseif name == "Warehouse_Sell" then
				if Warehouse.seaOf(a1, config) ~= nil then
					local entry = data.warehouse[a1]
					local snapshot = if entry then table.clone(entry) else nil
					local boostEnded = data.flags.ftueBoostEnded
					local ok, result, S = sell(a1, a2)
					if ok then
						local expected = expectedRevenue(snapshot, S, a1, a2, boostEnded, data, now)
						Testkit.expectClose(
							result.revenue,
							expected,
							1e-6 * math.max(1, expected),
							`seed {seed} step {step}: {a1} revenue`
						)
						if a1 ~= "fish" then
							Testkit.expectTrue(
								data.flags.ftueBoostEnded,
								`seed {seed}: non-fish sale left the boost on`
							)
						end
					end
				end
			elseif name == "Egg_Open" then
				local luckBefore = EggShop.luck(data, now, config, items)
				local coinsBefore = data.coins
				local egg = eggs[a1]
				local price = if egg ~= nil then EggShop.price(egg, data, config) else nil
				local bought, reason = EggShop.buy(data, a1, a2, rng, config, eggs, now, items)
				if bought then
					stepIn += a2
					checkAutoSold(reason)
					-- Paid exactly the price of the moment (the furthest sea's),
					-- for an egg of an open sea that is on sale.
					-- (An auto-sold find paid its coins back in the same step.)
					Testkit.expectEqual(
						coinsBefore - data.coins + (reason.soldCoins or 0),
						price,
						`seed {seed}: egg price`
					)
					Testkit.expectTrue(egg.seaId <= data.seaUnlocked, `seed {seed}: {a1} bought before its sea`)
					Testkit.expectTrue(egg.inShop and not egg.future, `seed {seed}: {a1} is not on sale`)
				elseif reason == "egg_locked" then
					lockedEggs += 1
				end
				if bought and luckBefore > 1 then
					luckyEggs += 1
				end
				if bought and data.seaUnlocked >= 2 then
					furtherSeaEggs += 1
				end
			elseif name == "Item_Merge" then
				local copiesBefore = allCopies(data)
				local ok, merged = Items.merge(data, a1, a2, config, items)
				if ok and table.find(SPEED_TEST_ITEMS, a1) ~= nil then
					speedyMerges += 1
				end
				if ok and merged.shipId == Items.PETS then
					petWornMerges += 1
				end
				-- A merge turns n copies into one.
				local needed = if ok then config.merge.requirements[if a2 == "normal" then 1 else 2] else 1
				stepOut += needed - 1
				Testkit.expectEqual(
					allCopies(data),
					copiesBefore - (needed - 1),
					`seed {seed} step {step}: copies after a merge`
				)
			elseif name == "Item_AutoSell" then
				Items.setAutoSell(data, a1, a2)
			elseif name == "Item_Sell" then
				-- Stage 3 plan, part 4, decision 1: the sale pays sellValue x
				-- count, no multipliers, no totalEarned or stats.sales; the
				-- copies go down by exactly the count.
				local copiesBefore = allCopies(data)
				local before = data.coins + data.coinRemainder
				local earned, sales = data.totalEarned, data.stats.sales
				local catalogBefore = ProfileSchema.deepCopy(data.catalog)
				local ok, result = Items.sell(data, a1, a2, a3, config, items)
				if ok then
					itemsSold += 1
					stepOut += a3
					local def = items[a1]
					local value = Economy.sellValue(def.rarity, a2, def.seaId or 1, config) * a3
					Testkit.expectClose(
						data.coins + data.coinRemainder - before,
						value,
						1e-6,
						`seed {seed} step {step}: sale revenue`
					)
					Testkit.expectEqual(allCopies(data), copiesBefore - a3, `seed {seed} step {step}: copies sold`)
					Testkit.expectTrue(
						data.stats.playSeconds >= QUIET_UNTIL,
						`seed {seed} step {step}: a sale in the first ten minutes`
					)
					Testkit.expectTrue(a1 ~= "plank_pine" and a1 ~= "crew_ghost_cabin_boy", `seed {seed}: sold {a1}`)
				else
					Testkit.expectClose(data.coins + data.coinRemainder, before, 0, `seed {seed}: refused {result}`)
					Testkit.expectEqual(allCopies(data), copiesBefore, `seed {seed} step {step}: refused sale`)
				end
				Testkit.expectEqual(data.totalEarned, earned, `seed {seed} step {step}: totalEarned after a sale`)
				Testkit.expectEqual(data.stats.sales, sales, `seed {seed} step {step}: stats.sales after a sale`)
				Testkit.expectTrue(
					deepEqualTables(data.catalog, catalogBefore),
					`seed {seed} step {step}: catalog after a sale`
				)
			elseif name == "Ship_Equip" then
				local copiesBefore = allCopies(data)
				local equipped, equipResult = Items.equip(data, a1, a2, a3, a4, config, items, now)
				if equipped and equipResult.replaced ~= nil and readyVoyages[a1] ~= nil then
					readyActs += 1
				end
				-- What the client offers, the server takes (stage 3 plan,
				-- part 4, decision 3: the offer filters ships at sea).
				if offeredEquip then
					Testkit.expectTrue(equipped, `seed {seed} step {step}: an offered «Надеть» refused`)
				end
				Testkit.expectEqual(allCopies(data), copiesBefore, `seed {seed} step {step}: copies after equip`)
			elseif name == "Ship_Unequip" then
				local copiesBefore = allCopies(data)
				-- A forged id of a worn seat ("<kind>_0<n>"): a strike,
				-- nothing moves (fix(slots)).
				for shipId, ship in data.ships do
					for slotId in ship.equipped do
						local kind, n = string.match(slotId, "^(%a+)_(%d+)$")
						if kind ~= nil and math.random() < 0.3 then
							local ok, reason, invalid = Items.unequip(data, shipId, `{kind}_0{n}`, config, now)
							Testkit.expectTrue(
								not ok and reason == "wrong_slot" and invalid == true,
								`seed {seed} step {step}: a forged {kind}_0{n} unequipped`
							)
							forgedSlots += 1
						end
					end
				end
				if Items.unequip(data, a1, a2, config, now) then
					unequips += 1
					if readyVoyages[a1] ~= nil then
						readyActs += 1
					end
					Testkit.expectTrue(data.stats.playSeconds >= QUIET_UNTIL, `seed {seed}: unequipped before 10:00`)
				end
				Testkit.expectEqual(allCopies(data), copiesBefore, `seed {seed} step {step}: copies after unequip`)
			elseif name == "Pet_Equip" then
				local copiesBefore = allCopies(data)
				if Pets.equip(data, a1, a2, a3, config, items) then
					petMoves += 1
				end
				Testkit.expectEqual(allCopies(data), copiesBefore, `seed {seed} step {step}: copies after a pet on`)
			elseif name == "Pet_Unequip" then
				local copiesBefore = allCopies(data)
				if Pets.unequip(data, a1, config) then
					petMoves += 1
				end
				Testkit.expectEqual(allCopies(data), copiesBefore, `seed {seed} step {step}: copies after a pet off`)
			elseif name == "Gate_Unlock" then
				-- As ProgressService: a waiting first-entry event comes with
				-- the gate once the first ten minutes are over.
				if Gates.unlock(data, a1, config) then
					local due = SeaEvents.due(data, config)
					if due ~= nil then
						Testkit.expectTrue(
							data.stats.playSeconds >= QUIET_UNTIL,
							`seed {seed} step {step}: a first-entry event at a gate in the first ten minutes`
						)
						grant(SeaEvents.reward(due, config), due)
					end
				end
			elseif name == "Shipyard_Buy" then
				if config.shipyard.goods[a1] ~= nil then
					if Shipyard.buyGoods(data, a1, config, items) then
						stepIn += 1
					end
				elseif config.shipClasses[a1] ~= nil then
					local coinsBefore = data.coins
					local docked = {}
					for shipId, ship in data.ships do
						docked[shipId] = Ships.atDock(ship, now)
					end
					local readyBefore = {}
					for shipId, ship in data.ships do
						readyBefore[shipId] = Ships.state(ship, now) == "Ready"
					end
					local ok, result = Shipyard.rebuild(data, a1, config, now)
					if ok then
						rebuilds += 1
						if readyBefore[result.shipId] then
							readyRebuilds += 1
						end
						Testkit.expectTrue(
							docked[result.shipId],
							`seed {seed} step {step}: rebuilt a ship away from its dock`
						)
						Testkit.expectEqual(
							coinsBefore - data.coins,
							config.shipClasses[a1].price,
							`seed {seed} step {step}: a rebuild took its price`
						)
						Testkit.expectEqual(data.ships[result.shipId].class, a1, `seed {seed}: rebuilt class`)
					else
						Testkit.expectEqual(data.coins, coinsBefore, `seed {seed} step {step}: a refused rebuild`)
					end
				end
			elseif name == "Ship_Upgrade" then
				Shipyard.upgrade(data, a1, a2, config)
			elseif name == "Boss_Fight" then
				local ok, result = Boss.fight(data, a1, config, items, now)
				if ok then
					grant(result.reward)
				end
			elseif name == "Reward_Claim" then
				if a1 == "ftue" and a2 == "free_egg" then
					if FtueEvents.claimFreeEgg(data, rng, config, eggs, items, now) then
						freeEggOpens += 1
						stepIn += 1
					end
				end
			end
		end
		-- The server's sync after the request -- or the player left before
		-- it: a rejoin at once, whose load pays what the request reached.
		-- (Its own generator: the main stream stays as it was.)
		syncRoll = (syncRoll * 1103515245 + 12345) % 2147483648
		if syncRoll / 2147483648 < 0.85 then
			serverCheck(`step {step} ({name}) sync`, false)
		else
			-- The load alone (copy, migrate, start marks, its full sync):
			-- the leave's departures would draw on the main stream.
			local ok, loaded = ProfileSchema.migrate(ProfileSchema.deepCopy(data))
			Testkit.expectTrue(ok, `seed {seed}: the profile did not load back`)
			Catalog.startMarks(loaded, config)
			data = loaded
			serverCheck(`step {step} ({name}) left before the sync`, true)
		end
		check(`step {step} ({name})`)
		-- "NEW" is set only with a new mark, cleared only by Catalog_Seen
		-- of its section (commit G).
		for rowKey in data.catalogNew do
			if not newBefore[rowKey] then
				local id, variant = string.match(rowKey, "^(.+)%.(%a+)$")
				local resourceId = string.match(id :: string, "^mutation:(.+)$")
				local was = if resourceId
					then mutationsBefore[resourceId] and mutationsBefore[resourceId][variant]
					else bookBefore[id] and bookBefore[id][variant]
				local marked = if resourceId
					then data.mutationCatalog[resourceId] and data.mutationCatalog[resourceId][variant]
					else data.catalog[id] and data.catalog[id][variant]
				Testkit.expectTrue(
					not was and marked == true,
					`seed {seed} step {step} ({name}): NEW {rowKey} with no new mark`
				)
			end
		end
		-- And the other way: every new mark (the start marks are there from
		-- the start) has its NEW (review of G: a purchase at the shipyard).
		for itemId, entry in data.catalog do
			for _, variant in Catalog.VARIANTS do
				local was = bookBefore[itemId] and bookBefore[itemId][variant]
				if entry[variant] and not was then
					local rowKey = Catalog.key(itemId, variant)
					Testkit.expectTrue(
						data.catalogNew[rowKey] == true,
						`seed {seed} step {step} ({name}): NEW missing for a new mark {rowKey}`
					)
				end
			end
		end
		for resourceId, entry in data.mutationCatalog do
			for _, variant in { "gold", "rainbow" } do
				local was = mutationsBefore[resourceId] and mutationsBefore[resourceId][variant]
				if entry[variant] and not was then
					Testkit.expectTrue(
						data.catalogNew[Catalog.key(`mutation:{resourceId}`, variant)] == true,
						`seed {seed} step {step} ({name}): NEW missing for a new mutation {resourceId}.{variant}`
					)
				end
			end
		end
		for rowKey in newBefore do
			if not data.catalogNew[rowKey] then
				local id = string.match(rowKey, "^(.+)%.%a+$") :: string
				local resourceId = string.match(id, "^mutation:(.+)$")
				local inSection = name == "Catalog_Seen"
					and (
						(items[id] ~= nil and items[id].seaId == args[1])
						or (resourceId ~= nil and config.seas[args[1]].resourceId == resourceId)
					)
				Testkit.expectTrue(inSection, `seed {seed} step {step} ({name}): NEW {rowKey} cleared`)
			end
		end
		for shipId, before in wornAtSea do
			local ship = data.ships[shipId]
			if
				ship ~= nil
				and ship.voyage ~= nil
				and ship.voyage.departedAt == before.departedAt
				and Ships.state(ship, now) == "AtSea"
			then
				for slotId, was in before.worn do
					local wornNow = ship.equipped[slotId]
					Testkit.expectTrue(
						wornNow ~= nil and wornNow.id == was.id and Ships.VARIANT_TIER[wornNow.variant] >= was.tier,
						`seed {seed} step {step} ({name}): {shipId} {slotId} changed at sea`
					)
				end
			end
		end
		if name == "Ship_Equip" or name == "Ship_Unequip" or name == "Shipyard_Buy" then
			for shipId, was in readyVoyages do
				local voyage = data.ships[shipId] and data.ships[shipId].voyage
				if voyage ~= nil and voyage.departedAt == was.departedAt then
					Testkit.expectTrue(
						voyage.seaId == was.seaId and voyage.cargo == was.cargo and voyage.duration == was.duration,
						`seed {seed} step {step} ({name}): {shipId}'s voyage changed at its dock`
					)
					readyKept += 1
				end
			end
		end
		Testkit.expectEqual(
			allCopies(data),
			copiesStart + stepIn - stepOut,
			`seed {seed} step {step} ({name}): copies change only by given, bought, sold and merged`
		)
	end
	return data
end

t:test("random request sequences keep coins, boards and ftueBoost invariants", function()
	local reachedSea2, defeatedCrab, merged = 0, 0, 0
	for seed = 1, SEQUENCES do
		local data = runSequence(seed)
		reachedSea2 += if data.seaUnlocked >= 2 then 1 else 0
		defeatedCrab += if data.bosses.old_crab == "defeated" then 1 else 0
		merged += if data.stats.merges > 0 then 1 else 0
	end
	-- The sequences must actually reach the interesting states.
	Testkit.expectTrue(reachedSea2 > SEQUENCES / 4, `only {reachedSea2} sequences opened sea 2`)
	Testkit.expectTrue(defeatedCrab >= SEQUENCES / 10, `only {defeatedCrab} sequences beat the crab`)
	Testkit.expectTrue(leaveSends > 0, "no boat ever sailed on leave")
	Testkit.expectTrue(quietLeaveSends > 0, "no boat sailed on leave in the quiet first minutes")
	Testkit.expectTrue(merged > 0, "no sequence merged")
	Testkit.expectTrue(ownSalesAfterRejoin > 0, "no fish was sold on a moved own market after a rejoin")
	Testkit.expectTrue(rebuilds > 0, "no sequence rebuilt a ship")
	Testkit.expectTrue(itemsSold > 0, "no sequence sold an item")
	Testkit.expectTrue(autoSold > 0, "no sequence auto-sold a find")
	Testkit.expectTrue(unequips > 0, "no sequence took an item off")
	Testkit.expectTrue(petMoves > 0, "no sequence put a pet on or took one off")
	Testkit.expectTrue(petWornMerges > 0, "no merge took a worn pet")
	Testkit.expectTrue(readyKept > 0, "no sequence acted on a ship back with its cargo")
	Testkit.expectTrue(readyRebuilds > 0, "no sequence rebuilt a ship back with its cargo")
	Testkit.expectTrue(readyActs > 0, `no replacement or «Снять» on a ship back with its cargo ({readyActs})`)
	Testkit.expectTrue(swapsTried > 0, "no sequence tried a swap off a ship at sea")
	Testkit.expectTrue(forgedSlots > 0, "no forged slot id was tried")
	Testkit.expectTrue(firstEntryGrants > 0, "no sequence got a first-entry event")
	Testkit.expectTrue(speedySends > 0, "no ship sailed with a speed item")
	Testkit.expectTrue(nearerRouteSends > 0, "no ship sailed to a sea nearer than the furthest open one")
	Testkit.expectTrue(furtherSeaEggs > 0, "no egg was bought past gate 2")
	Testkit.expectTrue(lockedEggs > 0, "no egg was refused as egg_locked")
	Testkit.expectTrue(speedyMerges > 0, "no sequence merged a speed item")
	Testkit.expectTrue(luckyEggs > 0, "no egg was bought with a cook's luck")
	Testkit.expectTrue(catalogSeenCleared > 0, "no Catalog_Seen cleared a NEW row")
	Testkit.expectTrue(catalogPaid > 0, "no section reward was paid")
	Testkit.expectTrue(catalogPaidAtRejoin > 0, "no section reward was paid by a load's check")
	Testkit.expectTrue(catalogCosmetics > 0, "no threshold's cosmetic was granted (the cosmetic invariant ran idle)")
	Testkit.expectTrue(masterPaid > 0, "no master's threshold was granted")
	Testkit.expectTrue(masterPaidAtRejoin > 0, "no master's threshold was granted by a load's check")
	Testkit.expectTrue(secretPaid > 0, "no secret title was granted")
	Testkit.expectTrue(masterInjected > 0, "the gold find before a rejoin never ran")
end)

-- Owner's answer 5: random gate requests (garbage included) from two seas
-- before the launch's last one, with endless coins, never pass it; a
-- refused closed gate is a strike and changes nothing.
t:test("random gate requests never open a sea past the launch's last one", function()
	math.randomseed(77)
	local reachedLast, closed = 0, 0
	for _ = 1, 60 do
		local data = ProfileSchema.template()
		data.coins = 1e15
		data.seaUnlocked = config.launchLastSea - 2
		for _ = 1, 30 do
			local before = ProfileSchema.deepCopy(data)
			local ok, reason, invalid = Gates.unlock(data, maybe(math.random(1, #config.seas + 1)), config)
			Testkit.expectTrue(data.seaUnlocked <= config.launchLastSea, `sea {data.seaUnlocked} past the launch`)
			if not ok and reason == "gate_closed" then
				closed += 1
				Testkit.expectEqual(invalid, true)
				Testkit.expectTrue(deepEqualTables(data, before), "a closed gate changed the profile")
			end
		end
		reachedLast += if data.seaUnlocked == config.launchLastSea then 1 else 0
	end
	Testkit.expectTrue(reachedLast > 0, "no sequence reached the launch's last sea")
	Testkit.expectTrue(closed > 0, "no closed gate was ever refused")
end)

-- Commit B: from sea 1 past 10:00 with endless coins -- random gates
-- (garbage too), claims, sends (garbage ship ids too), the send on leave
-- and rejoins, the seas' events granted as the game does (SeaEvents.due
-- after a gate or a claim). Each sea's event comes once and none is lost;
-- the aurora spends exactly one of its departures on each departure that
-- rolls, never more than three a grant.
t:test("random play to sea 7: each first-entry event once, the aurora's departures counted exactly", function()
	math.randomseed(91)
	local playRng = {
		NextNumber = function(_self)
			return math.random()
		end,
	}
	local auroraGrants, boostedSends, reachedLast = 0, 0, 0
	for _ = 1, 40 do
		local data = ProfileSchema.template()
		data.coins = 1e15
		data.stats.playSeconds = QUIET_UNTIL
		data.stats.voyages = 1
		data.docks = 2
		data.ships.ship_2 = { class = "boat", equipped = {}, crew = {} }
		local now = 1_800_000_000
		local expectedLeft, grants = 0, {}
		local function grantDue()
			local due = SeaEvents.due(data, config)
			if due == nil then
				return
			end
			local reward = SeaEvents.reward(due, config)
			local ctx = { rng = playRng, cfg = config, eggs = eggs, items = items, now = now, seaId = due }
			if Rewards.grant(data, reward, ctx) then
				grants[due] = (grants[due] or 0) + 1
				if reward.boost == "aurora" then
					expectedLeft += reward.departures
					auroraGrants += 1
				end
			end
		end
		local function spent(count: number)
			for _ = 1, count do
				if expectedLeft > 0 then
					expectedLeft -= 1
					boostedSends += 1
				end
			end
		end
		for step = 1, 80 do
			now += math.random(0, 3000)
			local roll = math.random()
			if roll < 0.3 then
				if Gates.unlock(data, maybe(math.random(1, #config.seas + 1)), config) then
					grantDue()
				end
			elseif roll < 0.7 then
				-- Claim a returned ship (as Voyage_Claim, cargo aside), then send.
				local shipId = maybe(pick({ "ship_1", "ship_2" }))
				local ship = data.ships[shipId]
				if ship ~= nil and ship.voyage ~= nil and Ships.state(ship, now) == "Ready" then
					ship.voyage = nil
					grantDue()
				end
				if Departures.sendWithRules(data, shipId, now, playRng, config, items) then
					spent(1)
				end
			elseif roll < 0.85 then
				-- Leave (the send on leave), then join again.
				spent(#Departures.beforeRelease(data, now, playRng, config, items))
				local _, rejoined = ProfileSchema.migrate(ProfileSchema.deepCopy(data))
				data = rejoined
			end
			local where = `step {step}, sea {data.seaUnlocked}`
			Testkit.expectEqual(data.boosts.aurora.departuresLeft, expectedLeft, `{where}: aurora departures`)
			Testkit.expectTrue(boostedSends <= 3 * auroraGrants, `{where}: {boostedSends} boosted sends`)
			for seaId, count in grants do
				Testkit.expectEqual(count, 1, `{where}: sea {seaId}'s event granted {count} times`)
			end
		end
		-- None lost: each opened sea's event was granted or still waits.
		for seaId = 2, data.seaUnlocked do
			local key = SeaEvents.keyFor(seaId)
			Testkit.expectTrue(
				grants[seaId] == 1 or data.rewards[key] == "ready",
				`sea {seaId}: {tostring(data.rewards[key])}, granted {grants[seaId] or 0}`
			)
		end
		reachedLast += if data.seaUnlocked == config.launchLastSea then 1 else 0
	end
	Testkit.expectTrue(reachedLast > 0, "no run reached sea 7")
	Testkit.expectTrue(auroraGrants > 0, "no aurora was granted")
	Testkit.expectTrue(boostedSends > 0, "the aurora never covered a departure")
end)

-- Commit 5.6: random play in sea 7 with three ships of the line, two of
-- them with an engine, requests through RemoteGuard (garbage too), a near
-- full warehouse (claims that leave cargo on board), rejoins with the send
-- on leave, real event rolls (chests and mutations).
t:test("random engine play in sea 7: an unloaded ship with an engine sails again, cargo and coins kept", function()
	math.randomseed(56)
	local playRng = {
		NextNumber = function(_self)
			return math.random()
		end,
	}
	local SHIPS = { "ship_1", "ship_2", "ship_3", "ship_9" }
	local autoSends, partialWithEngine, autoAfterChest, refits = 0, 0, 0, 0
	local engineBuys, engineLimitsSeen = 0, 0
	local tavernBuys = 0
	-- The forge (commit 5.5; plan 5.5: both Remotes in the play with
	-- rejoins) on its own stream, so the sequence's other rolls keep theirs;
	-- coins for its price come with each call (net nothing), copies of
	-- sea 7 it alone uses go into the hold.
	local forgeState = 5501
	local function forgeRoll(): number
		forgeState = (forgeState * 1103515245 + 12345) % 2147483648
		return forgeState / 2147483648
	end
	local function forgePick<T>(list: { T }): T
		return list[1 + math.floor(forgeRoll() * #list)]
	end
	local FORGE_IN = { "plank_s7_common", "plank_s7_common", "cannon_s7_rare", "mast_s7_rare", "plank_pine", "nope", 7 }
	local FORGE_OUT = { "plank_s7_rare", "mast_s7_rare", "cannon_s7_rare", "captain_s7_rare", "crew_cook_s7_secret", 7 }
	local forgeUps, forgeKinds = 0, 0
	for seed = 1, 30 do
		local data = ProfileSchema.template()
		data.seaUnlocked = 7
		data.stats.playSeconds = QUIET_UNTIL
		data.stats.voyages = 1
		data.docks = 3
		for _, shipId in { "ship_1", "ship_2", "ship_3" } do
			data.ships[shipId] = { class = "ship_of_the_line", equipped = {}, crew = {} }
		end
		data.upgrades.ship_of_the_line = { cargo = 0, speed = 0 }
		data.ships.ship_1.equipped.engine_1 = { id = "engine_s7_common", variant = "normal" }
		data.ships.ship_2.equipped.engine_1 = { id = "engine_s7_common", variant = "normal" }
		Items.add(data, "engine_s7_common", "normal")
		local capacity = Ships.capacity(data.seaUnlocked, config)
		local now = T0
		local sends, carried, unloaded = data.stats.voyages, 0, 0
		-- The shipyard's engines this sequence: bought, and refused at the limit.
		local shopBuys, engineLimits = 0, 0
		local function sentNow(shipId: string)
			sends += 1
			carried += data.ships[shipId].voyage.cargo
		end
		-- The tavern's purchases by window and slot (commit 5.4).
		local tavernBought = {}
		for step = 1, 150 do
			now += math.random(0, 2400)
			data.stats.playSeconds += 60
			local where = `seed {seed} step {step}`
			-- A rejoin, sometimes to a server whose clock runs up to 10 s
			-- behind (DECISIONS: servers' clocks differ by seconds): the
			-- profile copied and migrated, the tavern's window and offers kept.
			local tavernNow = now
			if math.random() < 0.1 then
				local ok, loaded = ProfileSchema.migrate(ProfileSchema.deepCopy(data))
				Testkit.expectTrue(ok, `{where}: rejoin`)
				Testkit.expectTrue(deepEqualTables(loaded.tavern, data.tavern), `{where}: the tavern after a rejoin`)
				data = loaded
				tavernNow = now - math.random(0, 10)
			end
			-- As TavernService's tick: the window's offers once it turns.
			Tavern.refresh(data, tavernNow, playRng, config)
			if math.random() < 0.2 then
				local window = Tavern.window(tavernNow, config) + pick({ 0, 0, 0, -1, 1 })
				local args = table.pack(maybe(window), maybe(pick({ 1, 2, 3, 3, 4 })))
				if RemoteGuard.validate(RemoteSchemas.Tavern_Buy, args) then
					data.coins += 10_000_000
					local coinsBefore = data.coins
					local offer = data.tavern.offers[args[2]]
					local held = if offer ~= nil then Items.count(data, offer.itemId, "normal") else 0
					local ok, result = Tavern.buy(data, args[1], args[2], tavernNow, config, items)
					if ok then
						local key = `{args[1]}:{args[2]}`
						Testkit.expectEqual(tavernBought[key], nil, `{where}: an offer bought twice`)
						tavernBought[key] = true
						Testkit.expectEqual(
							coinsBefore - data.coins,
							result.price,
							`{where}: the tavern took its price`
						)
						Testkit.expectEqual(
							Items.count(data, result.itemId, "normal"),
							held + 1,
							`{where}: the captain`
						)
						tavernBuys += 1
					else
						Testkit.expectEqual(data.coins, coinsBefore, `{where}: a refused purchase`)
					end
				end
			end
			if forgeRoll() < 0.2 then
				for _ = 1, 3 do
					Items.add(data, forgePick({ "plank_s7_common", "cannon_s7_rare", "mast_s7_rare" }), "normal")
				end
				local enginesBefore = Shipyard.bought(data, "engine")
				local wornBefore = ProfileSchema.deepCopy(data.ships)
				local coinsBefore = data.coins
				if forgeRoll() < 0.5 then
					local args = table.pack(forgePick(FORGE_IN), forgePick({ "normal", "normal", "gold", "golden" }))
					if RemoteGuard.validate(RemoteSchemas.Forge_Rarity, args) then
						local price = Forge.rarityPrice(args[1], args[2], data, config, items) or 0
						data.coins += price
						local ok, result = Forge.upRarity(data, args[1], args[2], config, items)
						if ok then
							forgeUps += 1
							Testkit.expectEqual(result.price, price, `{where}: the forge's price`)
						end
						Testkit.expectEqual(
							data.coins,
							coinsBefore + (if ok then 0 else price),
							`{where}: the forge took its price exactly`
						)
						data.coins = coinsBefore
					end
				else
					local a = forgePick(FORGE_IN)
					local args = table.pack(a, a, forgePick(FORGE_IN), "normal", forgePick(FORGE_OUT))
					if RemoteGuard.validate(RemoteSchemas.Forge_Kind, args) then
						local ok = Forge.reforge(data, { args[1], args[2], args[3] }, args[4], args[5], config, items)
						forgeKinds += if ok then 1 else 0
						Testkit.expectEqual(data.coins, coinsBefore, `{where}: the kind change is free`)
					end
				end
				Testkit.expectEqual(
					Shipyard.bought(data, "engine"),
					enginesBefore,
					`{where}: the forge moved enginesBought`
				)
				Testkit.expectTrue(deepEqualTables(data.ships, wornBefore), `{where}: the forge took a worn copy`)
			end
			local roll = math.random()
			if roll < 0.25 then
				local args = table.pack(maybe(pick(SHIPS)))
				if RemoteGuard.validate(RemoteSchemas.Voyage_Send, args) then
					if Departures.sendWithRules(data, args[1], now, playRng, config, items) then
						sentNow(args[1])
					end
				end
			elseif roll < 0.6 then
				local args = table.pack(maybe(pick(SHIPS)))
				if RemoteGuard.validate(RemoteSchemas.Voyage_Claim, args) then
					local shipId = args[1]
					-- As VoyageService: the claim, the engine's departure in the
					-- same update, then the chest.
					local ok, result = Ships.claim(data, shipId, now, config)
					if ok then
						unloaded += result.moved
						local sent = Departures.afterClaim(data, shipId, now, playRng, config, items)
						local ship = data.ships[shipId]
						local engine = Ships.hasEngine(ship, items)
						if result.remaining > 0 then
							Testkit.expectEqual(Ships.state(ship, now), "Ready", `{where}: cargo left on board waits`)
							Testkit.expectTrue(not sent, `{where}: sailed with cargo on board`)
							partialWithEngine += if engine then 1 else 0
						elseif engine then
							Testkit.expectTrue(sent, `{where}: an unloaded ship with an engine stayed`)
							Testkit.expectEqual(Ships.state(ship, now), "AtSea", `{where}: autosend state`)
							Testkit.expectEqual(ship.voyage.departedAt, now, `{where}: autosend time`)
							sentNow(shipId)
							autoSends += 1
						else
							Testkit.expectTrue(not sent, `{where}: a ship without an engine sailed by itself`)
							Testkit.expectEqual(Ships.state(ship, now), "Idle", `{where}: no engine waits at its dock`)
						end
						local chests = VoyageRewards.afterClaim(data, result, playRng, config)
						autoAfterChest += if sent and #chests > 0 then 1 else 0
						for _, chest in chests do
							local ctx =
								{ rng = playRng, cfg = config, eggs = eggs, items = items, now = now, seaId = 7 }
							Rewards.grant(data, chest.reward, ctx)
						end
					end
				end
			elseif roll < 0.75 then
				local args =
					table.pack(maybe("fur"), maybe(if math.random() < 0.5 then "all" else math.random(1, 5000)))
				if RemoteGuard.validate(RemoteSchemas.Warehouse_Sell, args) then
					Warehouse.sellOnMarket(data, 0, args[1], args[2], now, config)
				end
			elseif roll < 0.85 then
				-- The engine off or on at a ship's dock (back with its cargo
				-- too, commit 5.6a).
				local shipId = maybe(pick(SHIPS))
				if math.random() < 0.5 then
					local args = table.pack(shipId, maybe("engine_1"))
					if RemoteGuard.validate(RemoteSchemas.Ship_Unequip, args) then
						refits += if Items.unequip(data, args[1], args[2], config, now) then 1 else 0
					end
				else
					local args = table.pack(shipId, maybe("engine_1"), maybe("engine_s7_common"), maybe("normal"))
					if RemoteGuard.validate(RemoteSchemas.Ship_Equip, args) then
						refits += if Items.equip(data, args[1], args[2], args[3], args[4], config, items, now)
							then 1
							else 0
					end
				end
			elseif roll < 0.92 then
				-- The shipyard's engine (commit 5.6b), garbage ids too; the
				-- engine three times out of five and a wider share of steps,
				-- so sequences reach the engine limit (engineLimits) at any k.
				local args = table.pack(maybe(pick({
					"engine_s7_common",
					"engine_s7_common",
					"engine_s7_common",
					"plank_pine",
					"engine_s7_rare",
				})))
				if RemoteGuard.validate(RemoteSchemas.Shipyard_Buy, args) and config.shipyard.goods[args[1]] ~= nil then
					data.coins += 2_000_000
					local bought, why = Shipyard.buyGoods(data, args[1], config, items)
					if args[1] == "engine_s7_common" then
						shopBuys += if bought then 1 else 0
						engineLimits += if why == "engine_limit" then 1 else 0
					end
				end
			elseif roll < 0.95 then
				-- A near full warehouse: the next claims leave cargo on board.
				local entry = Ships.warehouseEntry(data, "fur")
				entry.units = math.max(0, capacity - math.random(0, 6000) - entry.goldUnits - entry.rainbowUnits)
			else
				for _, shipId in Departures.beforeRelease(data, now, playRng, config, items) do
					sentNow(shipId)
				end
				local _, rejoined = ProfileSchema.migrate(ProfileSchema.deepCopy(data))
				data = rejoined
			end
			local onBoard = 0
			for _, ship in data.ships do
				onBoard += if ship.voyage then ship.voyage.cargo else 0
			end
			Testkit.expectEqual(data.shipyard.enginesBought, shopBuys, `{where}: engines bought counted`)
			Testkit.expectTrue(
				data.shipyard.enginesBought <= Slots.fleetCount(data, "engine", config),
				`{where}: {data.shipyard.enginesBought} engines bought for the fleet's engine slots`
			)
			Testkit.expectEqual(data.stats.voyages, sends, `{where}: every departure counted`)
			Testkit.expectEqual(carried, unloaded + onBoard, `{where}: every unit carried unloaded or on board`)
			Testkit.expectTrue(data.coins >= 0 and data.coins % 1 == 0, `{where}: coins {data.coins}`)
		end
		engineBuys += shopBuys
		engineLimitsSeen += engineLimits
	end
	Testkit.expectTrue(autoSends > 0, "no ship sailed by itself")
	Testkit.expectTrue(partialWithEngine > 0, "no ship with an engine was left with cargo on board")
	Testkit.expectTrue(autoAfterChest > 0, "no ship sailed by itself after a chest")
	Testkit.expectTrue(refits > 0, "no engine went on or off")
	Testkit.expectTrue(engineBuys > 0, "no engine bought at the shipyard")
	Testkit.expectTrue(tavernBuys > 0, "no captain bought at the tavern")
	Testkit.expectTrue(engineLimitsSeen > 0, "no purchase refused at the engine limit")
	Testkit.expectTrue(forgeUps > 0 and forgeKinds > 0, `the forge in sea 7: {forgeUps} up, {forgeKinds} kind`)
end)

-- Commit E: random fights at a sea's boss with rejoins and clocks moving
-- by hours or days, back too (servers' clocks differ) -- the first win
-- pays once, a repeat only on a UTC day after the last win and at most
-- once a day, the win days never go back, and the crab never repeats.
t:test("random boss fights: the first win once, repeats at most once a UTC day", function()
	math.randomseed(17)
	local wins, repeats = 0, 0
	for _ = 1, 40 do
		local data = ProfileSchema.template()
		data.seaUnlocked = 3
		data.stats.playSeconds = 5000
		data.bosses.monkey_king = "available"
		data.bosses.old_crab = "defeated"
		data.ships.ship_1.equipped.cannon_1 = { id = "cannon_s3_common", variant = "normal" }
		local now = 1_800_000_000
		local firstWins, paidDays, lastDay = 0, {}, -1
		for _ = 1, 40 do
			now += math.random(-1, 3) * 3600 * math.random(1, 12)
			if math.random() < 0.2 then
				local _, rejoined = ProfileSchema.migrate(ProfileSchema.deepCopy(data))
				data = rejoined
			end
			local bossId = pick({ "monkey_king", "monkey_king", "old_crab", "giant_moray" })
			local lastWin = data.bossDays.monkey_king
			local ok, result = Boss.fight(data, bossId, config, items, now)
			if ok then
				Testkit.expectTrue(bossId == "monkey_king", `a fight at {bossId} won`)
				local day = Boss.dayOf(now)
				if result.repeatWin then
					repeats += 1
					Testkit.expectTrue(lastWin ~= nil and day > lastWin, "a repeat on or before the last win's day")
					Testkit.expectEqual(paidDays[day], nil, "two repeats in one UTC day")
				else
					firstWins += 1
				end
				paidDays[day] = true
				Rewards.grant(
					data,
					result.reward,
					{ rng = rng, cfg = config, eggs = eggs, items = items, now = now, seaId = 2 }
				)
			end
			local day = data.bossDays.monkey_king or -1
			Testkit.expectTrue(day >= lastDay, "the win day went back")
			lastDay = day
			Testkit.expectEqual(data.bossDays.old_crab, nil, "the crab repeated")
		end
		Testkit.expectTrue(firstWins <= 1, `{firstWins} first wins`)
		wins += firstWins
	end
	Testkit.expectTrue(wins > 0 and repeats > 0, "no first win or no repeat")
end)

-- Commit 5.5: random forge play in seas 5-7 -- both Remotes through
-- RemoteGuard (garbage too), copies of every kind in the hold (the pine,
-- secrets, captains, worn copies), rejoins between. The forge opens at
-- gate 5 and the shared request list stays in seas 1-4 (Gate_Unlock 1-4),
-- so the Remotes are here and in the sea 7 engine play above (voyages,
-- claims, the shipyard, the tavern, rejoins with the send on leave).
t:test(
	"random forge play: coins down by the price exactly, 1 -> 1 and 3 -> 1 copies, no pine or secret made",
	function()
		math.randomseed(55)
		local IDS = {
			"plank_s5_common",
			"plank_s5_common",
			"mast_s5_common",
			"pet_s5_common",
			"crew_cook_s5_common",
			"captain_s5_common",
			"plank_s5_rare",
			"cannon_s5_rare",
			"plank_s5_epic",
			"plank_s2_common",
			"sail_s2_common",
			"plank_s7_uncommon",
			"plank_pine",
			"crew_navigator_s5_secret",
			"crew_cook_s7_secret",
			"mast_spruce",
			"nope_item",
		}
		local ups, kinds, strikes, short = 0, 0, 0, 0
		local function held(data): number
			local total = 0
			for _, entry in data.inventory do
				total += entry.normal + entry.gold + entry.rainbow
			end
			return total
		end
		local function pineCopies(data): number
			local entry = data.inventory.plank_pine
			return if entry then entry.normal + entry.gold + entry.rainbow else 0
		end
		for seed = 1, 40 do
			local data = ProfileSchema.template()
			data.seaUnlocked = pick({ 5, 6, 7 })
			data.coins = pick({ 0, 1e6, 1e9, 1e12 })
			for _ = 1, 30 do
				local itemId = pick(IDS)
				if items[itemId] ~= nil then
					Items.add(data, itemId, pick({ "normal", "normal", "gold", "rainbow" }), math.random(1, 3))
				end
			end
			data.ships.ship_1.equipped.mast_1 = { id = "mast_s5_common", variant = "normal" }
			local worn = ProfileSchema.deepCopy(data.ships)
			for step = 1, 120 do
				local where = `seed {seed} step {step}`
				if math.random() < 0.08 then
					local ok, loaded = ProfileSchema.migrate(ProfileSchema.deepCopy(data))
					Testkit.expectTrue(ok, `{where}: rejoin`)
					data = loaded
				end
				if math.random() < 0.05 then
					data.coins += pick({ 1e6, 1e9 })
				end
				local coinsBefore, heldBefore, pineBefore = data.coins, held(data), pineCopies(data)
				local ok, result, invalid
				if math.random() < 0.5 then
					local args = table.pack(maybe(pick(IDS)), maybe(pick(VARIANTS)))
					if not RemoteGuard.validate(RemoteSchemas.Forge_Rarity, args) then
						continue
					end
					ok, result, invalid = Forge.upRarity(data, args[1], args[2], config, items)
					if ok then
						ups += 1
						Testkit.expectEqual(coinsBefore - data.coins, result.price, `{where}: the price`)
						Testkit.expectEqual(held(data), heldBefore, `{where}: one copy for one`)
						Testkit.expectEqual(items[result.itemId].seaId, items[result.from].seaId, `{where}: the sea`)
					end
				else
					local args = table.pack(
						maybe(pick(IDS)),
						maybe(pick(IDS)),
						maybe(pick(IDS)),
						maybe(pick(VARIANTS)),
						maybe(pick(IDS))
					)
					if math.random() < 0.6 then
						-- Mostly three copies of one group, so changes succeed.
						local base = pick(IDS)
						local targets = if items[base] then Forge.kindTargets(base, config, items) else {}
						if #targets > 0 then
							args = table.pack(base, base, pick(targets), pick({ "normal", "gold" }), pick(targets))
						end
					end
					if not RemoteGuard.validate(RemoteSchemas.Forge_Kind, args) then
						continue
					end
					ok, result, invalid =
						Forge.reforge(data, { args[1], args[2], args[3] }, args[4], args[5], config, items)
					if ok then
						kinds += 1
						Testkit.expectEqual(data.coins, coinsBefore, `{where}: free`)
						Testkit.expectEqual(held(data), heldBefore - 2, `{where}: three for one`)
						Testkit.expectTrue(items[result.itemId].kind ~= "captain", `{where}: a captain made`)
					end
				end
				if ok then
					Testkit.expectTrue(items[result.itemId].rarity ~= "secret", `{where}: a secret made`)
					Testkit.expectTrue(Catalog.has(data, result.itemId, result.variant), `{where}: the book`)
				else
					Testkit.expectEqual(data.coins, coinsBefore, `{where}: a refusal took coins`)
					Testkit.expectEqual(held(data), heldBefore, `{where}: a refusal took copies`)
					strikes += if invalid then 1 else 0
					short += if result == "not_enough_coins" then 1 else 0
				end
				Testkit.expectEqual(pineCopies(data), pineBefore, `{where}: the forge moved pine copies`)
				Testkit.expectTrue(deepEqualTables(data.ships, worn), `{where}: a worn copy was taken`)
				for itemId, entry in data.inventory do
					for _, variant in Items.VARIANTS do
						Testkit.expectTrue(entry[variant] >= 0, `{where}: {itemId}.{variant} below zero`)
					end
				end
			end
		end
		Testkit.expectTrue(ups > 0 and kinds > 0, `forge actions: {ups} rarity, {kinds} kind`)
		Testkit.expectTrue(strikes > 0 and short > 0, `refusals: {strikes} strikes, {short} short of coins`)
	end
)

-- Stage 4 plan, S3 (invariant 11): three players by the barrels -- honest
-- walkers, a teleport and a wait, a dash over frames, a jump and a click in
-- one frame, our respawns on the plot, a player who reaches 10:00 of play
-- midway -- the server's record of each every DT seconds, clicks at random.
t:test(
	"random barrel play: each pays once, only past 10:00, never after a teleport, a dash or a jump-and-click",
	function()
		math.randomseed(23)
		local DT, WALK, DASH = 0.1, 16, 4.3
		local paidHonest, refusedCheats = 0, 0
		for _ = 1, 30 do
			local state = Barrels.newState()
			local now = 5000
			local players = {}
			for index = 1, 3 do
				local home = { x = (index - 2) * 85, y = 3, z = 30 }
				table.insert(players, {
					id = index,
					home = home,
					pos = home,
					ring = Barrels.newRing(now, home),
					quietUntil = if index == 3 then now + math.random(0, 60) else now - 1,
					mode = "walk",
					target = home,
					teleports = {},
				})
			end
			local paid = {}
			local nextSpawn = now + math.random() * 3
			for _ = 1, 600 do
				now += DT
				if now >= nextSpawn then
					local owner = players[math.random(1, 3)]
					Barrels.spawn(
						state,
						now,
						{
							x = owner.home.x + math.random(-18, 18),
							y = 3,
							z = 40 + math.random() * 16,
						},
						owner.id,
						{
							NextNumber = function()
								return math.random()
							end,
						},
						config
					)
					nextSpawn = now + 2 + math.random() * 3
				end
				local alive = Barrels.alive(state, now, config)
				for _, player in players do
					local roll = math.random()
					if roll < 0.01 then
						-- Our code puts the character back on its plot.
						player.pos = player.home
						Barrels.reset(player.ring, now, player.pos)
						player.mode = "walk"
					elseif roll < 0.02 and #alive > 0 then
						-- A teleport next to a barrel, then a wait.
						local barrel = alive[math.random(1, #alive)]
						local before = player.pos
						player.pos = { x = barrel.point.x + 1, y = 3, z = barrel.point.z - 1 }
						-- A hop within the slack (already by the barrel) is no cheat.
						if Barrels.distance(before, player.pos) > config.barrels.pathSlackStuds + 2 then
							table.insert(player.teleports, { from = now, to = now })
						end
						player.mode = "wait"
					elseif roll < 0.025 and #alive > 0 and player.mode ~= "dash" then
						-- A dash to a barrel over several frames, DASH studs each.
						local barrel = alive[math.random(1, #alive)]
						player.mode = "dash"
						player.target = { x = barrel.point.x + 1, y = 3, z = barrel.point.z - 1 }
						player.dashFrom = now
					elseif roll < 0.06 then
						player.mode = "walk"
						local barrel = if #alive > 0 then alive[math.random(1, #alive)] else nil
						player.target = if barrel then barrel.point else player.home
					end
					if player.mode == "dash" then
						local dx, dz = player.target.x - player.pos.x, player.target.z - player.pos.z
						local left = math.sqrt(dx * dx + dz * dz)
						local step = math.min(left, DASH)
						if left > 0 then
							player.pos =
								{ x = player.pos.x + dx / left * step, y = 3, z = player.pos.z + dz / left * step }
						end
						if left <= DASH then
							-- Over a second of dashing is past any slack; shorter ones aren't counted.
							if now - player.dashFrom >= 1 then
								table.insert(player.teleports, { from = player.dashFrom, to = now })
							end
							player.mode = "wait"
						end
					elseif player.mode == "walk" then
						local dx, dz = player.target.x - player.pos.x, player.target.z - player.pos.z
						local left = math.sqrt(dx * dx + dz * dz)
						local step = math.min(left, WALK * math.random() * DT)
						if left > 0 then
							player.pos =
								{ x = player.pos.x + dx / left * step, y = 3, z = player.pos.z + dz / left * step }
						end
					end
					Barrels.record(player.ring, now, player.pos, config)
					if #alive > 0 and math.random() < 0.08 then
						local barrel = alive[math.random(1, #alive)]
						local jump = math.random() < 0.3
						local point = if jump then { x = barrel.point.x, y = 3, z = barrel.point.z - 1 } else player.pos
						local from = math.max(barrel.at, player.ring.since)
						local teleported = false
						-- Strictly after the path's start: a move recorded at that very
						-- instant is where the character is when the path begins.
						for _, span in player.teleports do
							teleported = teleported or (span.from > from and span.to <= now)
						end
						local farJump = jump and Barrels.distance(player.pos, point) > config.barrels.pathSlackStuds + 1
						local quietOver = now >= player.quietUntil
						local ok = Barrels.claim(
							state,
							barrel.id,
							now,
							{ quietOver = quietOver, point = point, ring = player.ring, walkSpeed = WALK },
							config
						)
						if ok then
							Testkit.expectEqual(paid[barrel.id], nil, `barrel {barrel.id} paid twice`)
							paid[barrel.id] = player.id
							Testkit.expectTrue(quietOver, "a barrel paid before 10:00 of play")
							Testkit.expectTrue(not teleported, `paid after a teleport (barrel {barrel.id})`)
							Testkit.expectTrue(not farJump, "paid a jump to the barrel and a click in one frame")
							paidHonest += 1
						elseif teleported or farJump then
							refusedCheats += 1
						end
					end
				end
				Barrels.expire(state, now, config)
			end
		end
		Testkit.expectTrue(
			paidHonest > 0 and refusedCheats > 0,
			`{paidHonest} honest takes, {refusedCheats} cheats refused`
		)
	end
)

return t
