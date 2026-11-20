-- Stage 1 economy balance numbers. See docs/GAME_DESIGN.md section 13 and
-- the eggs/seas tables for where each value comes from.

local config = {}

-- SPEC_SYSTEMS §1: price(S) = base(n) / (1 + S/K), one market per resource.
-- K is global (market depth in units); base is per-sea --
-- base(n) = 5^(n-1), already computed by Voyage.resourceValueMultiplier --
-- so it is not duplicated here. GAME_DESIGN §13's "base=10, K=500" is only
-- an illustration of the integral mechanic, not real config values.
config.market = {
	K = 50000,
	decayPerMinute = 0.95, -- 5% decay per minute, half-life ~13.5 min
	-- The price's arrow (stage 4 plan, reading 6; my number): a move of at
	-- least 1% against the price a minute ago, so decay alone on a quiet
	-- market (S below 0.25 K moves the price less than 1% a minute) leaves
	-- no arrow.
	trendDeadZone = 0.01,
	-- The market event (SPEC_SYSTEMS §7; stage 4 plan, M2, reading 5): once
	-- an hour by the server's clock (the first uniform(0, 60) min after its
	-- start) one shared resource of a sea open to a player with 10:00 of
	-- play gets x multiplier to its base for durationMinutes. In the
	-- reference since the owner's answer 29: it comes by itself.
	event = { everyMinutes = 60, multiplier = 2, durationMinutes = 20 },
}

-- The server's storms (SPEC_SYSTEMS §8; stage 4 plan, S1): the next one
-- starts uniform(everyMinMinutes, everyMaxMinutes) after the previous
-- one's start (GAME_DESIGN §7), lasts durationMinutes, multiplies the
-- chances of every voyage event but "nothing" by eventMult. A player's
-- storms come from 10:00 of play (owner, 2026-11-17). The reference gets
-- them, and their share of its income stays within 10-15% as the chests'
-- (owner's answer 24): fitted by tools/sim/CalibrateStorms.luau (S2b;
-- reading 16): at x3 (SPEC_SYSTEMS §8 had x3 and 5 min) sea 4 sat at
-- -19..-20% after the k refit at every length, so x4 by the same rule.
config.storms = {
	everyMinMinutes = 15,
	everyMaxMinutes = 20,
	durationMinutes = 4,
	eventMult = 4,
	-- The shared goal (SPEC_SYSTEMS §8; S2): this many minutes of the
	-- reference income of every player present with 10:00 of play.
	goalMinutes = 10,
	-- A storm egg needs the storm to start at least everyMinMinutes after
	-- the storm of the last egg, less this slack for the servers' clocks
	-- (S2; changing servers mid-storm; my number).
	eggGapSlackSeconds = 60,
}

-- Barrels and wreckage in the harbour (SPEC_SYSTEMS §8; stage 4 plan, S3,
-- reading 7): one every uniform(everyMinSeconds, everyMaxSeconds) while a
-- player with 10:00 of play has a ship at sea, on the water before that
-- player's dock; at most maxAlive at once, each for lifeSeconds. The first
-- to click it gets coins uniform(coinsMinM, coinsMaxM) x M of their
-- furthest sea (M = the reference income a minute, §1), or in eggChance a
-- basic egg of that sea. Not in the reference (owner's answer 29: they
-- need clicks). Mine (plan, S3): maxDistance -- the plots' step of 85
-- studs and room for the dock; historySeconds -- the barrel's life and a
-- second; speedSlack and pathSlackStuds -- over any stretch of the
-- character's path across the ground, walking's speed x speedSlack plus
-- pathSlackStuds (a bunch of positions after a network stall; S3: 1.25,
-- the plan's 1.5 was for jumps, which the ground path leaves out);
-- spawnAhead and spawnSpread -- where on the water
-- before the dock (from the plot's point: z from spawnAhead[1] to
-- spawnAhead[2], x within +-spawnSpread), past the moored boats and short
-- of a risen boss's body (BossSpot at z 60).
config.barrels = {
	everyMinSeconds = 20,
	everyMaxSeconds = 30,
	maxAlive = 3,
	lifeSeconds = 12,
	coinsMinM = 0.03,
	coinsMaxM = 0.1,
	eggChance = 0.03,
	maxDistance = 120,
	historySeconds = 13,
	speedSlack = 1.25,
	pathSlackStuds = 10,
	spawnAhead = { 40, 50 },
	spawnSpread = 18,
}

-- SPEC_SYSTEMS §1: income(n) = referenceIncomePerMinuteAtSea1 * 5^(n-1);
-- eggPrice(n, basic) = income(n) * (simpleEggEffortSeconds / 60) -- a
-- simple egg costs 20 seconds of reference income. Used by Economy.luau.
-- shipUnitsPerMinute is SPEC_SYSTEMS §1's r: one ship's cargo at cargo
-- level 0, in units per minute. The fleet is the sum of its ships (two
-- from sea 2 on). Fixed by the owner with c0 = 10 (stage 2): sea 2 (the
-- boat, k = 1) checks it strictly, +1.2% by the median in the stage 1
-- report; the classes of seas 3-9 are fitted by their k instead
-- (shipClasses.cargoFactor; SPEC_SYSTEMS §1, §11).
-- olderClassFactor (stage 3 plan, part 1, decision 2; owner, 2026-11-08):
-- a ship sent to a sea beyond its class's own carries this much per
-- minute for every sea past its own -- 1/5, the inverse of the resource
-- value ratio, so it earns as many coins as in its own sea. A ship sails
-- to its class's sea (Ships.routeSea), so no stage 3 voyage goes past it;
-- the rule waits for stage 4's sea choice.
config.economy = {
	referenceIncomePerMinuteAtSea1 = 333.3,
	simpleEggEffortSeconds = 20,
	shipUnitsPerMinute = 84,
	olderClassFactor = 0.2,
}

-- Section 3: rarity chances per egg tier (must each sum to 1.0).
config.eggs = {
	tierPriceMultiplier = { basic = 1, silver = 3, gold = 10 },
	rarityOrder = { "common", "uncommon", "rare", "epic", "legendary", "mythic" },
	chances = {
		basic = { common = 0.65, uncommon = 0.24, rare = 0.08, epic = 0.025, legendary = 0.004, mythic = 0.001 },
		silver = { common = 0.40, uncommon = 0.32, rare = 0.18, epic = 0.08, legendary = 0.016, mythic = 0.004 },
		gold = { common = 0.15, uncommon = 0.30, rare = 0.30, epic = 0.18, legendary = 0.055, mythic = 0.015 },
	},
	secretChance = 1 / 50000, -- independent roll on every open, any tier
	goldenItemChance = 0.02, -- independent "drops as golden" bonus roll
	-- SPEC_SYSTEMS §2/§4: pityN = 1 + round(ln(10) / -ln(1 - q)), where q is
	-- P(legendary-or-rarer, i.e. legendary+mythic+secret) at luck 1 -- Eggs
	-- resets pity on legendary OR RARER, so q must include mythic and secret,
	-- not just the legendary share alone.
	pity = {
		basic = { legendaryChance = 0.004, guaranteeAfter = 459 },
		silver = { legendaryChance = 0.016, guaranteeAfter = 115 },
		gold = { legendaryChance = 0.055, guaranteeAfter = 33 },
	},
}

-- Section 5: 3 normal -> 1 gold (x3 power), 5 gold -> 1 rainbow (x20 power,
-- an explicit bonus above the "fair" x15 for the 15 copies invested).
config.merge = {
	tiers = { "normal", "gold", "rainbow" },
	requirements = { 3, 5 },
	powerMultiplier = { 1, 3, 20 },
}

-- SPEC_SYSTEMS §5: item sell value = sellFrac(rarity) * eggPrice(seaId,
-- basic tier) * the variant's sell multiplier. Rainbow sells at x15 (not
-- merge's x20 power multiplier): 5 gold (x3 each = x15) and 1 rainbow
-- (x15) must cash out identically, or merging would create or destroy
-- money.
config.items = {
	sellFrac = {
		common = 0.10,
		uncommon = 0.25,
		rare = 0.60,
		epic = 2.00,
		legendary = 10.00,
		mythic = 50.00,
	},
	sellVariantMultiplier = { normal = 1, gold = 3, rainbow = 15 },
}

-- The budget of egg items (GAME_DESIGN §14; stage 3 plan, part 2,
-- decision 6; owner's answer 4):
--   value = valueBase[rarity] x valueWeight[kind or role] x valueGrowth^(sea-2)
--     for seas 2+ (sea 1's egg items give fleet power only);
--   power = round(powerBase[rarity] x powerWeight[kind or role] x powerGrowth^(sea-1))
--     for every sea from sea 1.
-- Fleet power (the owner's answer 4) grows like the resource's value, x5
-- a sea, and inside a sea no rarity is above x10 the common one ("one
-- lucky find doesn't replace a sea"): common 2 ... legendary 13 (x6.5),
-- mythic and secret 20 (x10). The rare of sea 1 is 5 (a cannon 10), so
-- the crab's requirement 3 rests on the free egg's find as before.
-- valueGrowth = 1 (owner's answer 4: income effects are percents, they
-- don't grow x5 a sea): the percent table is the same in every sea, set
-- by the hardest egg -- the owner's check: an egg's expected income gain
-- a coin is no more than the best first level's, cargo or speed ("levels
-- by CostCurve"; Budget.levelGainPerCoin), and level prices grow x10 a sea
-- against x5 for eggs. An egg of a sea past sells at the furthest sea's
-- price (answer 2), so the hardest pair is an old pool in sea 7: sea 2's
-- basic egg (four of six items with income) on sea 7's ships of the line
-- (stage 3 plan, «5.5 по ответу 19»). The mast's weight 0.65 (was 1)
-- holds it with the forge's free kind change and the slot limit at 0.89
-- of the bound (tools/sim/EggStream in RunAll; one find, no forge: 0.85).
-- A rarity step of 2.75 keeps a rainbow copy (x20) below a plain copy
-- three rarities up (20 <= 2.75^3). valueBase put sea 7's basic egg at
-- about 90% of the bound in its own sea (3.1% of a ship's cargo, commit
-- D); with the boarders, seahorses and captains of the pools and the
-- mast's weight 0.65 it is at 0.539 (1.87%; engines.spec). Sea 3's basic
-- egg (1.98%) stays below the first ten minutes' ceiling (3.3% on the
-- sloop, Ftue). A
-- mast's share grows with the sails' speed too (Budget.sailUpper), so the
-- check rises faster than valueBase. Weight 0 =
-- no effect (cannons, gunners: fleet power only); boards weigh more (one
-- slot a ship). Engines (seas 7+, one slot from sea 7's class; stage 3
-- plan, part 5, commit 5.1): speed outside the masts' formula, like a
-- navigator, and fleet power like a sail. checkShips: the docks of stage 3, for a level's gain over
-- the fleet.
local BUDGET_COMMON, BUDGET_STEP = 0.0081, 2.75
config.budget = {
	checkShips = 2,
	valueBase = {
		common = BUDGET_COMMON,
		uncommon = BUDGET_COMMON * BUDGET_STEP,
		rare = BUDGET_COMMON * BUDGET_STEP ^ 2,
		epic = BUDGET_COMMON * BUDGET_STEP ^ 3,
		legendary = BUDGET_COMMON * BUDGET_STEP ^ 4,
		mythic = BUDGET_COMMON * BUDGET_STEP ^ 5,
		secret = BUDGET_COMMON * BUDGET_STEP ^ 6,
	},
	valueWeight = {
		plank = 3,
		mast = 0.65,
		sail = 1,
		cannon = 0,
		sailor = 1,
		navigator = 1,
		cook = 1,
		gunner = 0,
		engine = 1,
		boarder = 0,
		petCoins = 0,
		petLuck = 0,
		petOpen = 0,
		captain = 0,
	},
	valueGrowth = 1,
	-- Pets (stage 3 plan, commit 5.3): their values come from config.pets
	-- (Budget.value), not from a weight; no fleet power.
	-- (petCoins / petLuck / petOpen are in valueWeight and powerWeight
	-- below as 0 so every pool item has its budget key.)
	-- Boarders (seas 5+, stage 3 plan, part 5, commit 5.2): boss damage,
	-- a share of the effective power, not income -- bossDamageShare for a
	-- common normal one, up the rarities like power (x powerBase / common:
	-- +1 / 1.5 / 2.5 / 4 / 6.5 / 10%), merge tiers like power (x3, x20).
	-- The owner's "one lucky find doesn't replace a sea" (answer 4): the
	-- strongest single find, a rainbow mythic, +200% (x3), stays below a
	-- sea's x5 (validate); 0.02 would make it exactly x5.
	bossDamageShare = 0.01,
	powerBase = { common = 2, uncommon = 3, rare = 5, epic = 8, legendary = 13, mythic = 20, secret = 20 },
	powerWeight = {
		plank = 0,
		mast = 1,
		sail = 1,
		cannon = 2,
		sailor = 1,
		navigator = 1,
		cook = 1,
		gunner = 2,
		engine = 1,
		boarder = 1,
		petCoins = 0,
		petLuck = 0,
		petOpen = 0,
		captain = 0,
	},
	powerGrowth = 5,
}

-- Captains (stage 3 plan, answers 11-16, readings 6-10; owner's answer 14):
-- a captain multiplies its own ship's cargo; a normal mythic x1.5
-- (topIncome), down the egg budget's step (Budget.value: topIncome x
-- valueBase[r] / valueBase.mythic: +0.3 / 0.9 / 2.4 / 6.6 / 18 / 50%); no
-- fleet power. The skills of the legendaries of seas 4-7 are their items'
-- perks (items.luau, logic/Captains).
config.captains = {
	topIncome = 0.5,
}

-- The tavern (stage 3 plan, reading 10; owner's answer 14): from gate 4,
-- three captains of the furthest sea, rarities common to epic by the basic
-- egg's shares among them, new every refreshSeconds by the UTC clock (no
-- paid refresh). A captain costs priceMinutes of the reference income of
-- its sea (Economy.incomePerMinute) -- no better a coin than the sea's
-- basic egg in seas 4-7 (validate checks it). Raised with the mast's
-- weight 0.65 (stage 3 plan, «5.5 по ответу 19»): a captain at most 0.94
-- of the basic egg a coin, the tightest seas 5 and 7.
config.tavern = {
	opensAtSea = 4,
	refreshSeconds = 1800,
	offers = 3,
	rarities = { "common", "uncommon", "rare", "epic" },
	priceMinutes = { common = 0.065, uncommon = 0.17, rare = 0.46, epic = 1.27 },
}

-- The forge (stage 3 plan, answers 11-16 reading 11; owner's answers 15
-- and 17): from gate 5, two actions, neither random. A rarity up one step
-- (to `topRarity` at most) for rarityPriceEggs x the furthest open sea's
-- basic egg / P(that rarity or better) x the variant's copies (1, 3, 15 --
-- as its merge), rounded to the nearest coin, for an item of any sea (the
-- old eggs' rule, answer 2). A kind for free: `kindInputs` copies of one
-- sea, rarity and variant into one chosen item of the same; no captains.
config.forge = {
	opensAtSea = 5,
	rarityPriceEggs = 2,
	topRarity = "epic",
	kindInputs = 3,
}

-- Pets (stage 3 plan, answers 11-16, readings 1-5; owner's answer 13): one
-- species a sea from sea 3 on the GAME_DESIGN §4 ladder, six rarities, in
-- its sea's pool; bySea is each species' bonus (reading 2). Slots open
-- with gates 3, 6, 9. The owner's caps: all pets together at most x1.5
-- coins and x2 luck; open speed has none (cosmetic). A normal mythic pet
-- alone reaches its bonus's cap, down the rarities by the egg budget's
-- step (Budget.value: cap x valueBase[r] / valueBase.mythic: coins +0.3 /
-- 0.9 / 2.4 / 6.6 / 18 / 50%, luck twice that); open speed is the power
-- ladder / 20 (+10 / 15 / 25 / 40 / 65 / 100%).
config.pets = {
	slotsFromSea = { 3, 6, 9 },
	coinCap = 0.5,
	luckCap = 1,
	bySea = {
		[3] = "luck",
		[4] = "coins",
		[5] = "openSpeed",
		[6] = "coins",
		[7] = "luck",
		[8] = "coins",
		[9] = "luck",
		[10] = "coins",
	},
}

-- GAME_DESIGN §13: price of a ship's next cargo/speed level =
-- c0 * growth^L * seaMultiplier^(m-1), where L is the ship's level on that
-- track and m is the player's furthest open sea. Read only through
-- CostCurve.upgradeCost. Levels and the x2-every-25-levels milestones
-- belong to the ship and start over with a new class.
-- time(L) = base / (1 + timeDecay*L).
config.costCurve = {
	c0 = 10,
	growth = 1.15,
	seaMultiplier = 10,
	milestoneInterval = 25,
	milestoneFactor = 2,
	timeDecay = 0.1,
}

-- Disproven flat variant, GAME_DESIGN §13: cost(L) = 100 * 1.15^L with no
-- sea scaling and levels carried across seas; it crosses seven seas in
-- ~39 minutes instead of 189 (stage 1 report, run (c)). Kept only as the baseline of the reference
-- player's run (c); nothing in the game reads it.
config.disprovenFlatCost = {
	baseCost = 100,
	growth = 1.15,
}

-- Section 6: gate costs x10 and resource value x5 from sea to sea, which
-- makes time-to-gate double every sea for any base income rate. Sea 1 has
-- no entry gate (starting sea). gateTimeMinutesRef is the doc's own
-- reference numbers: the simulations' targets and, as T(n) on sea n + 1,
-- the clock of sea n's boss (Boss.openAt, commit E); not an input to
-- Voyage.timeToGateSeconds.
--
-- SPEC_SYSTEMS §1/§2: baseValue(n) = 5^(n-1) is this sea's own resource
-- value on an empty market (Voyage.resourceValueMultiplier computes the
-- same number; kept here too as the SeaDef schema's own field, expressed
-- as the formula rather than a copied-in literal). resourceId is the
-- sea's one resource for now (GAME_DESIGN §6 lists two; the second is an
-- open question for stage 4, SPEC_SYSTEMS §7). voyageSeconds is this
-- sea's own voyage duration before any speed upgrades: 20s/45s/2min/
-- 5min/12min/30min for seas 1-6, capped at 60 minutes for seas 7-10
-- (uncapped x2.5/sea growth made a single voyage 50-75% of the whole
-- gate's time budget by sea 9, per the reference-player simulation).
-- marketScope (SPEC_SYSTEMS §7): "server" -- one market per server, shared
-- by every player on it; "player" -- each player's own supply S, kept in
-- the profile (owner, 2026-11-07: on launch day every server is all
-- newcomers, so sea 1's fish has its own price per player; from sea 2 the
-- market is shared). A second resource of a sea (stage 4) takes the sea's
-- scope.
config.seas = {
	{
		name = "QuietBay",
		resourceId = "fish",
		marketScope = "player",
		gateCostToEnter = nil,
		gateTimeMinutesRef = nil,
		baseValue = 5 ^ 0,
		voyageSeconds = 20,
	},
	{
		name = "BananaIsles",
		bossId = "monkey_king",
		firstEntryEvent = "monkey_find",
		resourceId = "banana",
		marketScope = "server",
		gateCostToEnter = 1e3,
		gateTimeMinutesRef = 3,
		baseValue = 5 ^ 1,
		voyageSeconds = 45,
	},
	{
		name = "CoralReef",
		bossId = "giant_moray",
		firstEntryEvent = "giant_oyster",
		resourceId = "pearl",
		marketScope = "server",
		gateCostToEnter = 1e4,
		gateTimeMinutesRef = 6,
		baseValue = 5 ^ 2,
		voyageSeconds = 2 * 60,
	},
	{
		name = "SpiceIslands",
		bossId = "trading_flagship",
		firstEntryEvent = "caravan",
		resourceId = "pepper",
		marketScope = "server",
		gateCostToEnter = 1e5,
		gateTimeMinutesRef = 12,
		baseValue = 5 ^ 3,
		voyageSeconds = 5 * 60,
	},
	{
		name = "IronCliffs",
		bossId = "coastal_fortress",
		firstEntryEvent = "cave_chest",
		resourceId = "iron",
		marketScope = "server",
		gateCostToEnter = 1e6,
		gateTimeMinutesRef = 24,
		baseValue = 5 ^ 4,
		voyageSeconds = 12 * 60,
	},
	{
		name = "EmeraldShore",
		bossId = "galleon_admiral",
		firstEntryEvent = "golden_galleon",
		resourceId = "emerald",
		marketScope = "server",
		gateCostToEnter = 1e7,
		gateTimeMinutesRef = 48,
		baseValue = 5 ^ 5,
		voyageSeconds = 30 * 60,
	},
	{
		name = "FrozenSea",
		bossId = "ice_leviathan",
		firstEntryEvent = "northern_lights",
		resourceId = "fur",
		marketScope = "server",
		gateCostToEnter = 1e8,
		gateTimeMinutesRef = 96,
		baseValue = 5 ^ 6,
		voyageSeconds = 60 * 60,
	},
	{
		name = "VolcanicArchipelago",
		resourceId = "obsidian",
		marketScope = "server",
		gateCostToEnter = 1e9,
		gateTimeMinutesRef = 192,
		baseValue = 5 ^ 7,
		voyageSeconds = 60 * 60,
	},
	{
		name = "GhostWaters",
		resourceId = "ectoplasm",
		marketScope = "server",
		gateCostToEnter = 1e10,
		gateTimeMinutesRef = 384,
		baseValue = 5 ^ 8,
		voyageSeconds = 60 * 60,
	},
	{
		name = "KrakensDen",
		resourceId = "black_pearl",
		marketScope = "server",
		gateCostToEnter = 1e11,
		gateTimeMinutesRef = 768,
		baseValue = 5 ^ 9,
		voyageSeconds = 60 * 60,
	},
}

-- The item book (stage 3 plan, part 4, commit G; owner's answers 9-11):
-- its kinds in order inside a section; the start marks, the boat's own gear
-- of sea 1 (in the book from the first minute, no copies, no "NEW"); the
-- rows not in the book (the radiant pine: at most 7 copies, so its rainbow
-- would promise a find there is none of -- GAME_DESIGN §7).
config.catalog = {
	kindOrder = { "plank", "mast", "sail", "engine", "cannon", "crew", "captain", "pet" },
	startMarks = { "mast_spruce", "sail_burlap", "cannon_bronze", "crew_sailor" },
	hidden = { plank_pine = { rainbow = true } },
	-- A section's percent counts the normal rows of these rarities only
	-- (owner's catalog rule of 2026-11-16, stage 3 plan, commit I): the
	-- mythic and secret items and the gold and rainbow rows stay in the
	-- book, outside the percent -- the «Мастер коллекции» track (commit J).
	countedRarities = { "common", "uncommon", "rare", "epic", "legendary" },
	-- The section rewards (commit H; owner's answers 10-11, the catalog
	-- rule and its cap of 2026-11-16; commit I): at 30 / 50 / 75 / 100% of
	-- sea n's section (the first threshold raised from 25%: at 25% sea 1's
	-- section paid at 1:50 and moved the first minutes' gates), coins of
	-- `gateShare` of the gate into sea n + 1, at most `eggCostShare` of the
	-- expected cost of sea n's basic eggs to that threshold (`eggCapCoins`,
	-- by tools/sim/CatalogCapTable.luau, re-derived in RunAll); and the
	-- threshold's cosmetic: the sea's flag at 50%, its title «Знаток
	-- <моря>» at 75%, its figurehead at 100%. No power, cargo or speed.
	rewards = {
		thresholds = { 30, 50, 75, 100 },
		gateShare = { 0.05, 0.10, 0.15, 0.20 },
		cosmetics = { [50] = "flags", [75] = "titles", [100] = "figureheads" },
		eggCostShare = 0.5,
		-- By sea, by threshold (CatalogCapTable; checked by RunAll).
		eggCapCoins = {
			{ 350, 1619, 8432, 118127 },
			{ 4066, 12620, 74576, 1042856 },
			{ 25851, 80485, 456085, 6432504 },
			{ 136760, 424328, 2212257, 38520696 },
			{ 569232, 1754117, 8341311, 107680276 },
			{ 2846145, 8770534, 41706314, 538398280 },
			{ 14500978, 44424944, 233515653, 2972265664 },
		},
	},
	-- «Мастер коллекции» (owner's answer 18, stage 3 plan, commit J): a
	-- track per section of the rows outside the percent but the secret
	-- items' (mythic normal rows, gold and rainbow rows), no coins: at 50%
	-- the sea's gold flag, at 75% the title «Мастер <моря>», at 100% the
	-- rainbow figurehead, announced to the server (`announce`). A secret
	-- item's find, any variant, gives the sea's title «Хранитель тайны
	-- <моря>» (`secretCosmetic`) and its record for the hall of fame.
	master = {
		thresholds = { 50, 75, 100 },
		cosmetics = { [50] = "masterFlags", [75] = "masterTitles", [100] = "masterFigureheads" },
		secretCosmetic = "secretTitles",
		announce = true,
	},
	-- Every cosmetic a reward may grant (Rewards: unknown -> error).
	cosmeticKinds = {
		"flags",
		"titles",
		"figureheads",
		"masterFlags",
		"masterTitles",
		"masterFigureheads",
		"secretTitles",
	},
}

-- The last sea of the launch (CLAUDE.md: seas 1-7 now, 8-10 come with
-- updates). The gate beyond it is closed: Gate_Unlock refuses it, the
-- port shows it shut with its name and "в обновлении", and after this
-- sea the goal bar turns to merges, levels and the catalog (owner's
-- answer 5, stage 3 plan). Config and simulations still count all ten seas.
config.launchLastSea = 7

-- Gifts for play time (SPEC_ENGAGEMENT §3.1; reset at 00:00 UTC; idle
-- longer than 5 minutes doesn't count): the day's minutes and the reward,
-- M being a minute of the current sea's reference income. Stage 3 reads it
-- only in the reference player (SPEC_SYSTEMS §11 sim 7); the game gets the
-- gifts in stage 7 -- gifts 1-3 then fall inside the first ten minutes
-- (stage 3 plan, part 6, task 1, open question).
config.timeGifts = {
	{ minutes = 2, kind = "coins", minutesOfIncome = 3 },
	{ minutes = 5, kind = "egg", tier = "basic", count = 1 },
	{ minutes = 9, kind = "coins", minutesOfIncome = 6 },
	{ minutes = 14, kind = "luck_boost", multiplier = 2, durationMinutes = 10 },
	{ minutes = 20, kind = "egg", tier = "silver", count = 1 },
	{ minutes = 27, kind = "coins", minutesOfIncome = 12 },
	{ minutes = 35, kind = "egg", tier = "basic", count = 3 },
	{ minutes = 45, kind = "luck_boost", multiplier = 2, durationMinutes = 15 },
	{ minutes = 60, kind = "egg", tier = "gold", count = 1 },
	{ minutes = 80, kind = "coins", minutesOfIncome = 30 },
	{ minutes = 100, kind = "egg", tier = "silver", count = 2 },
	{ minutes = 120, kind = "chest", chestId = "gold_chest" },
}

-- A sea's event on its first entry (SPEC_SYSTEMS §6.4; stage 3 plan, part
-- 3, decision 2): once per profile, on the gate purchase into the sea
-- (Gates.unlock marks rewards["first_entry_s<n>"] "ready"); before
-- ftue.quietEvents.untilSeconds of play it waits and comes with the first
-- claims after it, one per trigger, lowest sea first (SeaEvents). Sea 1
-- has none: its first voyage is the fixed 0:05-0:25 of SPEC_ENGAGEMENT §2.
-- Sizes do not follow the voyage's value: coins are `nextGateShare` of the
-- gate into the next sea, the same share in every sea, so the
-- voyage/T(n) drift of the voyage value does not repeat -- or, for the
-- golden galleon, the owner's V = 10 M of the sea (`offVoyageChest`).
-- Seas 6-7 by the owner's answer 6.
config.seaEvents = {
	-- Sea 2: a monkey brings a random item, a find of the sea's basic egg
	-- pool at least rare (like an item from a chest).
	monkey_find = { reward = { kind = "randomItem", minRarity = "rare" } },
	-- Sea 3: a giant oyster with a pearl.
	giant_oyster = { reward = { kind = "coins", nextGateShare = 0.05 } },
	-- Sea 4: a caravan, sale x3 for 2 minutes (GAME_DESIGN §6). Its own
	-- boost kind: instead of the other coin boosts while bigger, never
	-- stretching them (Warehouse.saleMultiplier).
	caravan = { reward = { kind = "boost", boost = "caravan", mult = 3, durationMinutes = 2 } },
	-- Sea 5: a rockfall opens a cave with a chest of coins (not the gold
	-- chest's table: its V would be the voyage's).
	cave_chest = { reward = { kind = "coins", nextGateShare = 0.05 } },
	-- Sea 6: a golden galleon, a chest of coins V = 10 M of sea 6 by the
	-- rule of a chest not from a voyage (owner's answer 6; SPEC_SYSTEMS
	-- §6.3): voyage.offVoyageChestMinutes minutes of the sea's reference
	-- income, 10 x 1 041 562.5 = 10 415 625 coins.
	golden_galleon = { reward = { kind = "coins", offVoyageChest = true } },
	-- Sea 7: the northern lights -- the fleet's next three departures roll
	-- with mutation chances x2 (owner's answer 6: "the first three voyages
	-- come back with mutations x2"; any ship, any sea, the send on leave
	-- too).
	northern_lights = { reward = { kind = "boost", boost = "aurora", mult = 2, departures = 3 } },
}

-- SPEC_ENGAGEMENT §2, first minutes. `boost` is ftueBoost: it multiplies
-- revenue from fish (sea 1's resource) until the first sale of sea-2 cargo
-- and must stay below 5. 4.17 is the smallest value putting gate 2 at 3:00
-- in the scenario simulation (reports/stage2_ftue.md). The first sale
-- happens by itself autoSellDelaySeconds after the first unload (the
-- conveyor ride, 0:25 -> 0:30 in §2).
config.ftue = {
	boost = 4.17,
	autoSellDelaySeconds = 5,
	-- Funnel step 12 `reached_min_15` (SPEC_ENGAGEMENT §2): logged once at
	-- this much play, apart from steps 1-10 (step 11 comes with stage 5).
	reachedMin15Seconds = 15 * 60,
	-- Cargo/speed level buttons stay hidden (and the server refuses them)
	-- until this sea is open, so the first minutes show one goal and the
	-- ftueBoost calibration holds (owner decision, stage 2 plan).
	upgradesUnlockSea = 2,
	-- 1:30 free egg with a guaranteed rare find (SPEC_ENGAGEMENT §2).
	freeEggAtSeconds = 90,
	freeEgg = { eggId = "egg_s1_basic", rarity = "rare" },
	-- The second dock: free, opened by the gate into `sea`, built on the
	-- plot from that gate until notBeforeSeconds of play (4:00, SPEC_ENGAGEMENT
	-- §2; owner decision after the stage 2 early estimate), then it comes
	-- with a second boat.
	dock2 = { sea = 2, notBeforeSeconds = 240 },
	-- Income is deterministic until untilSeconds of play: departures roll
	-- no event (mutations, chests), randomness is only in eggs (owner
	-- decision after the stage 2 scenario simulation: departure events were
	-- all of the gates' spread). Instead one scripted chest with fixed
	-- coins (vMultiple x that voyage's V) comes with the first voyage
	-- returning after afterSeconds -- tied to time, not a voyage number, so
	-- a slow player gets it at the same moment. afterSeconds 450 (7:30) is
	-- the middle of the longest pause of the SPEC_ENGAGEMENT §2 timeline
	-- (6:00 first merge -> 9:00 gate 3). vMultiple 2.5 (inside a silver
	-- chest's 2-6 V) was the smallest putting gate 3 closest to 9:00 in the
	-- scenario simulation, which plays on whole seconds like os.time(); it
	-- is tuned again only when gate 3 moves (stage 2 plan, R2) and is kept
	-- while its gate 3 ties the closest -- with the warehouse of 540 in sea
	-- 2 (commit F), 2-3 V all give 8:59.
	quietEvents = {
		untilSeconds = 600,
		scriptedChest = { key = "ftue_scripted_chest", chestId = "silver_chest", afterSeconds = 450, vMultiple = 2.5 },
	},
}

-- Ship classes (docs/plans/stage3.md, part 1; GAME_DESIGN §4). A class
-- belongs to a sea: `seaId` is the furthest sea where it gives r * k
-- units per minute, and the sea it sails to (Ships.routeSea). The boat's
-- is sea 2 -- it carries the first ten minutes in seas 1-2, as in stage 2.
-- Sent beyond its own sea a class would carry economy.olderClassFactor as
-- much per minute for each sea (Ships.baseCargo; stage 4's sea choice).
-- Only the class of the player's furthest open sea is sold, `price` coins
-- per rebuilt ship = shipyard.classPriceShareOfGate x the gate into its
-- sea; the boat is the first ship and the second dock's boat, never sold.
-- cargoFactor is k, the per-sea lever of SPEC_SYSTEMS §11 п. 3: 1 for the
-- boat for good (the first ten minutes), the rest calibrated by
-- tools/sim/CalibrateReference.luau, with the seas' first-entry events
-- (stage 3 plan, part 1, decision 6; part 3, decision 2; seas 6-9 again
-- with the events of seas 6-7, commit B; seas 3-9 again with the
-- reference wearing items and buying eggs, commit D -- the flagship and
-- the class of sea 9 at the bisection's floor 0.5, their seas inside the
-- +/-20% all the same, as the finds of seas 6-7 stay worn after a rebuild;
-- fitted without the bosses of seas 2-7, which cap a sea near T(n) and
-- would sink k below a paying rebuild, commit E; seas 3-9 again with the
-- engines of seas 7+ and no shop egg while a find that raises the income
-- waits for a ship, stage 3 part 5 commit 5.1, on the floor 0.25; seas
-- 5-9 again with the boarders of seas 5+, commit 5.2; seas 7-9 again with
-- the shipyard's engine, commit 5.6b; seas 3-9 again with the pets of
-- seas 3+, commit 5.3; seas 4-9 again with the captains and the tavern of
-- seas 4+, commit 5.4 (after its review's fixes to the tavern); seas 6-9
-- again with the book's section rewards, commit H; seas 5-9 again with
-- the forge of seas 5+ and the mast's weight 0.65, commit 5.5, seas 3-9;
-- seas 3-9 again with the book's normal rows and the cap, commit I;
-- seas 3-9 again with the server's storms in the reference, stage 4 S2b
-- (owner's answer 24); seas 3-9 again with the market event in the
-- reference, stage 4 M2 (owner's answer 29); seas 3-9 again on 200
-- trajectories, stage 4 M2b (owner, 2026-11-20: on 50 the bisection's
-- noise moved the ship of the line to 0.74, on 200 it is 0.85): seas in
-- order, the median time to the next gate on T(n), seeds 444,
-- 50 trajectories (the owner's rule of 2026-11-16: fitting on 50 seeds,
-- 200 for the final report only; 200 before it; M2b on 200 by the
-- owner's word); the class of sea 10 takes sea 9's k). `future` classes (seas 9-10) come
-- with updates: no name, never sold, there so the simulations count all
-- ten seas. Slot counts per item kind (GAME_DESIGN §4: one hull, masts
-- 1-4, a sail per mast, cannons 2-8, crew 2-12); slot ids are
-- "<kind>_<n>", e.g. plank_1, cannon_2. One engine slot (GAME_DESIGN §4)
-- on the classes from sea 7 on, with the engines of sea 7's eggs (stage 3
-- plan, part 5, commit 5.1); one captain slot on the classes from sea 4
-- (the brig on; stage 3 plan, commit 5.4, owner's answer 14).
config.shipClasses = {
	boat = {
		seaId = 2,
		cargoFactor = 1,
		slots = { plank = 1, mast = 1, sail = 1, cannon = 2, crew = 2 },
	},
	sloop = {
		seaId = 3,
		price = 2e3,
		cargoFactor = 0.91,
		slots = { plank = 1, mast = 1, sail = 1, cannon = 2, crew = 3 },
	},
	brig = {
		seaId = 4,
		price = 2e4,
		cargoFactor = 0.99,
		slots = { plank = 1, mast = 2, sail = 2, cannon = 4, crew = 4, captain = 1 },
	},
	frigate = {
		seaId = 5,
		price = 2e5,
		cargoFactor = 1.00,
		slots = { plank = 1, mast = 2, sail = 2, cannon = 4, crew = 6, captain = 1 },
	},
	galleon = {
		seaId = 6,
		price = 2e6,
		cargoFactor = 0.88,
		slots = { plank = 1, mast = 3, sail = 3, cannon = 6, crew = 8, captain = 1 },
	},
	ship_of_the_line = {
		seaId = 7,
		price = 2e7,
		cargoFactor = 0.85,
		slots = { plank = 1, mast = 3, sail = 3, cannon = 8, crew = 10, engine = 1, captain = 1 },
	},
	flagship = {
		seaId = 8,
		price = 2e8,
		cargoFactor = 0.49,
		slots = { plank = 1, mast = 4, sail = 4, cannon = 8, crew = 12, engine = 1, captain = 1 },
	},
	future_9 = {
		seaId = 9,
		price = 2e9,
		cargoFactor = 0.43,
		future = true,
		slots = { plank = 1, mast = 4, sail = 4, cannon = 8, crew = 12, engine = 1, captain = 1 },
	},
	future_10 = {
		seaId = 10,
		price = 2e10,
		cargoFactor = 0.43,
		future = true,
		slots = { plank = 1, mast = 4, sail = 4, cannon = 8, crew = 12, engine = 1, captain = 1 },
	},
}

-- Bosses (GAME_DESIGN §6: no losing -- with too little fleet power the
-- fight doesn't start and the bar shows the shortfall). The Old Crab is
-- the first-minutes boss (SPEC_ENGAGEMENT §2, 5:00): available from
-- availableAtSeconds of play once the second dock is built, one press,
-- an auto-battle of battleSeconds, then a scripted chest (owner
-- decision): 2 pine boards and 0.5 minute of sea 2's reference income in
-- coins (~833). A rolled wooden chest at V = 10 M would give 1,700-5,000
-- coins and pull gate 3 from 9:00 to about 7:00. requiredPower 3 is below
-- the 5 fleet power the free egg's rare find gives by then (10 for a
-- cannon; config.budget, sea 1 on the rule).
config.bosses = {
	old_crab = {
		availableAtSeconds = 300,
		afterSecondDock = true,
		requiredPower = 3,
		hp = 120,
		volleys = 6,
		battleSeconds = 4,
		chest = { coinsSea = 2, coinsSeaMinutes = 0.5, items = { plank_pine = 2 } },
	},
	-- The bosses of seas 2-7 (GAME_DESIGN §6; owner's answer 7, stage 3
	-- plan): like the crab -- an auto-battle of battleSeconds, no losing.
	-- The requirement is the fleet power of the sea's class with every
	-- slot holding the sea's weakest common find that fits it
	-- (Boss.requiredPower): a sure path without luck. Each opens
	-- bossRules.openAfterSeaTimes x T(n) of play after its sea's gate, and
	-- not before notBeforeSeconds (sea 2: 11:00, after the first ten
	-- minutes' waiting events). hp and volleys are the battle's look only.
	monkey_king = { seaId = 2, notBeforeSeconds = 660, hp = 400, volleys = 8, battleSeconds = 4 },
	giant_moray = { seaId = 3, hp = 600, volleys = 8, battleSeconds = 4 },
	trading_flagship = { seaId = 4, hp = 900, volleys = 9, battleSeconds = 4 },
	coastal_fortress = { seaId = 5, hp = 1200, volleys = 10, battleSeconds = 5 },
	galleon_admiral = { seaId = 6, hp = 1600, volleys = 10, battleSeconds = 5 },
	ice_leviathan = { seaId = 7, hp = 2000, volleys = 10, battleSeconds = 5 },
}

-- The bosses' rules (owner's answer 7): the first win is a scripted chest
-- of coins V = voyage.offVoyageChestMinutes M of the boss's sea and one
-- find of firstWinRarity from the sea's basic egg pool; then one win a
-- UTC day, a small chest of repeatIncomeMinutes M. openAfterSeaTimes: the
-- boss opens T(n) of play after the gate into sea n (stage 3 plan,
-- interpretation 5; owner question 12 -- at T(n)/2 the bosses of seas 2-3
-- and the oyster together paid more than gate 4 and sea 3 ran 35-44%
-- short whatever k).
config.bossRules = {
	openAfterSeaTimes = 1,
	firstWinRarity = "rare",
	repeatIncomeMinutes = 1,
}

-- Shipyard goods (SPEC_SYSTEMS §9 Shipyard_Buy). The first boards cost
-- about 90% of the first voyage's revenue, so at 0:45 the player can afford
-- exactly them (owner decision): round(0.9 * 28 fish * ftueBoost 4.17) =
-- round(0.9 * 116.7) = 105. A board needs an empty hull slot and is capped
-- by profile.shipyard.boardsBought < hull slots in the fleet.
-- classPriceShareOfGate: a ship class costs this share of the gate into its
-- sea, per rebuilt ship (config.shipClasses[*].price, checked by validate).
-- A good has a fixed `price` or `priceEggs` (that many basic eggs of the
-- furthest open sea, at the egg's price -- 20 s of reference income each).
-- Goods "only from the shipyard" (no `inEggs`: the pine board) are in no
-- egg pool, can't be sold and stay in the hold while the next purchase
-- would merge them. The common engine of sea 7 (stage 3 plan, commit 5.6b;
-- the Claude recommendation (b) to question 16 the answer kept): one a
-- ship's engine slot in the fleet (profile.shipyard.enginesBought), so the
-- autosend doesn't wait for an egg's luck; it stays in sea 7's eggs too
-- (`inEggs`): the shop can't sell more copies than engine slots.
config.shipyard = {
	classPriceShareOfGate = 0.2,
	goods = {
		plank_pine = { itemId = "plank_pine", price = 105 },
		engine_s7_common = { itemId = "engine_s7_common", priceEggs = 1, inEggs = true },
	},
}

-- SPEC_SYSTEMS §6.1: warehouse capacity per resource (all mutation
-- variants together). Cargo that doesn't fit waits on the ship. The
-- capacity grows with the gates, no purchase (owner's answer 8; stage 3
-- plan, commit F): capacityBySea[n] while sea n is the furthest open, for
-- every resource -- full fleet returns in sea n by the reference player
-- (tools/sim/WarehouseTable.luau, the owner's rule of 2026-11-20, stage 4
-- M2b: over 200 trajectories and the whole sea, seeds 444, the larger of
-- two of the second largest return and the largest, rounded up to two
-- significant digits -- no single trajectory sets the capacity, and the
-- largest return still fits one «Продать всё»), never under
-- capacityPerResource (sea 1) nor under an earlier sea's; sea 10 takes
-- sea 9's. The pass
-- «Расширение склада» (+50%) comes with stage 5 (SPEC_ENGAGEMENT §5.2).
config.warehouse = {
	capacityPerResource = 200,
	-- Derived once by the rule above from the k of M2b (stage 4; M2's,
	-- two of the largest: 200 / 480 / 1500 / 6200 / 17000 / 41000 / 110000
	-- / 110000 / 110000 / 110000; S2b's: 200 / 480 / 1500 / 4200 / 9600 /
	-- 40000 / 91000 / 91000 / 92000 / 92000).
	capacityBySea = { 200, 460, 1300, 3500, 10000, 37000, 82000, 82000, 82000, 82000 },
}

-- SPEC_ENGAGEMENT §3.4: back after this long, the "Корабли вернулись"
-- window lists the voyages that finished meanwhile.
config.returnScreen = {
	minAwaySeconds = 600,
}

-- SPEC_SYSTEMS §9: a token bucket per player and Remote (capacity 10,
-- refill 5/s; calls over it are dropped without a strike). Strikes come
-- only from garbage or foreign arguments; strikesToBlock of them within
-- strikeWindowSeconds block that Remote for the player for blockSeconds.
-- The strike/block numbers are stage 2 choices, not from the docs.
config.remotes = {
	bucketCapacity = 10,
	refillPerSecond = 5,
	strikesToBlock = 20,
	strikeWindowSeconds = 10,
	blockSeconds = 30,
}

-- SPEC_SYSTEMS §6.3: the 7-outcome roll made at voyage departure, plus the
-- chest pity (guarantee) counter and what each chest tier's single content
-- roll can give. Chest coin rewards are `min`..`max` x V, where V is this
-- voyage's value (cargo x base price on an empty market); egg/item/boost
-- rewards stay symbolic here (tier/minRarity/multiplier) since the actual
-- item pools are stage 3 content, not stage 1 logic.
config.voyage = {
	chestGuaranteeAfter = 30,
	-- SPEC_SYSTEMS §6.3: a chest not from a voyage (a gift, a quest, a boss)
	-- counts its coins from V = this many minutes of the sea's reference
	-- income M.
	offVoyageChestMinutes = 10,
	-- SPEC_SYSTEMS §6.2: golden and rainbow units sell at x5 and x20 value.
	mutationMultiplier = { golden_mutation = 5, rainbow_mutation = 20 },
	eventChances = {
		nothing = 0.900,
		wooden_chest = 0.050,
		silver_chest = 0.020,
		gold_chest = 0.006,
		cursed_chest = 0.001,
		golden_mutation = 0.019,
		rainbow_mutation = 0.004,
	},
	chestContents = {
		wooden_chest = {
			{ chance = 0.70, kind = "coins", min = 0.5, max = 1.5 },
			{ chance = 0.25, kind = "egg", tier = "basic" },
			{ chance = 0.05, kind = "luck_boost", multiplier = 2, durationMinutes = 10 },
		},
		silver_chest = {
			{ chance = 0.55, kind = "coins", min = 2, max = 6 },
			{ chance = 0.30, kind = "egg", tier = "silver" },
			{ chance = 0.10, kind = "luck_boost", multiplier = 2, durationMinutes = 15 },
			{ chance = 0.05, kind = "item", minRarity = "rare" },
		},
		gold_chest = {
			{ chance = 0.45, kind = "coins", min = 6, max = 18 },
			{ chance = 0.35, kind = "egg", tier = "gold" },
			{ chance = 0.15, kind = "coins_boost", multiplier = 2, durationMinutes = 30 },
			{ chance = 0.05, kind = "item", minRarity = "epic" },
		},
		cursed_chest = {
			{ chance = 0.60, kind = "coins", min = 24, max = 48 },
			{ chance = 0.30, kind = "egg", tier = "gold", count = 3 },
			{ chance = 0.10, kind = "item", minRarity = "legendary" },
		},
	},
}

return config
