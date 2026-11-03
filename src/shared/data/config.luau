-- Stage 1 economy balance numbers. See docs/GAME_DESIGN.md section 13 and
-- the eggs/seas tables for where each value comes from.

local config = {}

-- Section 13: price(S) = base / (1 + S/K); example base=10, K=500 gives
-- revenue(1000 on empty market) ~= 5500, the only base/K pair the design
-- doc spells out explicitly.
config.market = {
	base = 10,
	K = 500,
	decayPerMinute = 0.95, -- 5% decay per minute, half-life ~13.5 min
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
	pity = {
		-- Eggs.open() resets the pity counter on legendary OR RARER (mythic,
		-- secret) results, not just legendary -- getting something better than
		-- legendary obviously also satisfies "haven't gone too long without a
		-- legendary". The design doc's N = ln(10)/p formula only plugs in the
		-- legendary chance (575/144/42), which assumes legendary is the only
		-- thing that resets pity; under our "legendary-or-rarer" reset rule
		-- that assumption undercounts resets and only ~5.1-5.5% of simulated
		-- players would actually reach the doc's N (see reports/stage1.md).
		-- So guaranteeAfter here is floor(ln(10)/(legendary+mythic+secret
		-- chance)) instead, which tools/sim/OpenEggs.luau confirms lands
		-- almost exactly on the ~10% target from CLAUDE.md's stage 1 criteria.
		basic = { legendaryChance = 0.004, guaranteeAfter = 458 },
		silver = { legendaryChance = 0.016, guaranteeAfter = 115 },
		gold = { legendaryChance = 0.055, guaranteeAfter = 32 },
	},
}

-- Section 5: 3 normal -> 1 gold (x3 power), 5 gold -> 1 rainbow (x20 power,
-- an explicit bonus above the "fair" x15 for the 15 copies invested).
config.merge = {
	tiers = { "normal", "gold", "rainbow" },
	requirements = { 3, 5 },
	powerMultiplier = { 1, 3, 20 },
}

-- Section 13: cost(L) = 100 * 1.15^L; milestone x2 every 25 levels;
-- time(L) = base / (1 + 0.1*L).
config.costCurve = {
	baseCost = 100,
	growth = 1.15,
	milestoneInterval = 25,
	milestoneFactor = 2,
	timeDecay = 0.1,
}

-- Section 6: gate costs x10 and resource value x5 from sea to sea, which
-- makes time-to-gate double every sea for any base income rate. Sea 1 has
-- no entry gate (starting sea). gateTimeMinutesRef is the doc's own
-- reference numbers, used only to sanity-check the simulation, not as an
-- input to Voyage.timeToGateSeconds.
config.seas = {
	{ name = "QuietBay", gateCostToEnter = nil, gateTimeMinutesRef = nil },
	{ name = "BananaIsles", gateCostToEnter = 1e3, gateTimeMinutesRef = 3 },
	{ name = "CoralReef", gateCostToEnter = 1e4, gateTimeMinutesRef = 6 },
	{ name = "SpiceIslands", gateCostToEnter = 1e5, gateTimeMinutesRef = 12 },
	{ name = "IronCliffs", gateCostToEnter = 1e6, gateTimeMinutesRef = 24 },
	{ name = "EmeraldShore", gateCostToEnter = 1e7, gateTimeMinutesRef = 48 },
	{ name = "FrozenSea", gateCostToEnter = 1e8, gateTimeMinutesRef = 96 },
	{ name = "VolcanicArchipelago", gateCostToEnter = 1e9, gateTimeMinutesRef = 192 },
	{ name = "GhostWaters", gateCostToEnter = 1e10, gateTimeMinutesRef = 384 },
	{ name = "KrakensDen", gateCostToEnter = 1e11, gateTimeMinutesRef = 768 },
}

return config
