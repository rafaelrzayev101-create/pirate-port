-- The budget of egg items and the owner's check (src/shared/logic/Budget;
-- stage 3 plan, part 2, decision 6).
local Testkit = require("./testkit")
local Budget = require("../src/shared/logic/Budget")
local config = require("../src/shared/data/config")
local eggs = require("../src/shared/data/eggs")
local items = require("../src/shared/data/items")

local t = Testkit.new("Budget")

-- Owner's answer 4: the best first level, cargo (+2.8%) or speed (+10%).
t:test("the bound of sea 2's basic egg by the speed level: 2 x 0.1 x 556 / 100 = 1.112", function()
	local egg = eggs.egg_s2_basic
	Testkit.expectEqual(Budget.eggPrice(egg, config), 556)
	local bound = Budget.levelGainPerCoin(2, config) * Budget.eggPrice(egg, config)
	Testkit.expectClose(bound, 2 * 0.1 * 556 / 100, 1e-12)
	-- By the cargo level alone it was 0.3126.
	Testkit.expectTrue(bound > 2 * (2 ^ (1 / 25) - 1) * 556 / 100 * 3.5)
end)

t:test("with slow speed levels the cargo level is the best one: the bound falls back to 0.3126", function()
	local cfg = table.clone(config)
	cfg.costCurve = table.clone(config.costCurve)
	cfg.costCurve.timeDecay = 0.02 -- +2% a speed level, below cargo's +2.8%
	local egg = eggs.egg_s2_basic
	local bound = Budget.levelGainPerCoin(2, cfg) * Budget.eggPrice(egg, cfg)
	Testkit.expectClose(bound, 2 * (2 ^ (1 / 25) - 1) * 556 / 100, 1e-12)
	-- 1.92 with the mast's weight 0.65 («5.5 по ответу 19»; 2.39 before it,
	-- 3.1 before boarders diluted the pool with no income, commit 5.2; 2.68
	-- before the seahorses, luck only, commit 5.3).
	Testkit.expectTrue(Budget.checkRatio(eggs.egg_s7_basic, items, cfg) > 1.8, "sea 7's egg over that bound")
end)

t:test("the bound of sea 7's basic egg: 2 x 0.1 x 1 735 938 / 10^7 = 0.0347", function()
	local egg = eggs.egg_s7_basic
	Testkit.expectEqual(Budget.eggPrice(egg, config), 1735938)
	local bound = Budget.levelGainPerCoin(7, config) * Budget.eggPrice(egg, config)
	Testkit.expectClose(bound, 2 * 0.1 * 1735938 / 1e7, 1e-12)
	Testkit.expectClose(bound, 0.0347, 5e-5)
end)

t:test("a pool of one cargo 0.1 item gives 0.1 x 1.04 (the golden drop's bonus)", function()
	local defs = { cargo_t = { kind = "crew", role = "sailor", rarity = "common", effect = "cargo", value = 0.1 } }
	local pool = {}
	for _, rarity in config.eggs.rarityOrder do
		pool[rarity] = { "cargo_t" }
	end
	local egg = { id = "egg_t", seaId = 3, tier = "basic", pool = pool }
	Testkit.expectClose(Budget.eggGain(egg, defs, config), 0.1 * 1.04, 1e-12)
end)

t:test("a mast counts its boost over the pool's best mythic sail in every sail slot", function()
	local defs = {
		mast_t = { kind = "mast", rarity = "common", effect = "sailBoost", value = 0.5 },
		sail_t = { kind = "sail", rarity = "mythic", effect = "sailSpeed", value = 0.2 },
	}
	-- Sea 4's class (the brig) has two sail slots: 0.5 x (2 x 0.2) = 0.2.
	local egg = { id = "egg_t", seaId = 4, tier = "basic", pool = { mythic = { "sail_t" } } }
	local upper = Budget.sailUpper(egg, defs, config)
	Testkit.expectClose(upper, 2 * 0.2, 1e-12)
	Testkit.expectClose(Budget.contribution(defs.mast_t, upper), 0.2, 1e-12)
	-- Without sails in the pool a mast brings nothing.
	local bare = { id = "egg_u", seaId = 4, tier = "basic", pool = { mythic = {} } }
	Testkit.expectEqual(Budget.contribution(defs.mast_t, Budget.sailUpper(bare, defs, config)), 0)
end)

t:test("luck and fleet power bring no cargo", function()
	Testkit.expectEqual(
		Budget.contribution({ kind = "crew", role = "cook", rarity = "rare", effect = "luck", value = 1 }, 1),
		0
	)
	Testkit.expectEqual(Budget.contribution({ kind = "cannon", rarity = "rare" }, 1), 0)
end)

t:test("every egg on sale keeps within the owner's check at every furthest sea, the tightest near 90%", function()
	-- (the bound: the best first level, owner's answer 4; an egg of a sea
	-- past at the furthest sea's price, answer 2)
	local worst = 0
	for _, egg in eggs do
		if egg.seaId >= 2 and not egg.future then
			for furthest = egg.seaId, config.launchLastSea do
				local ratio = Budget.checkRatio(egg, items, config, eggs[`egg_s{furthest}_{egg.tier}`])
				Testkit.expectTrue(ratio <= 1, `{egg.id} at sea {furthest}: {ratio}`)
				worst = math.max(worst, ratio)
			end
		end
	end
	-- Sea 2's basic egg at sea 7's price, 0.854 with the mast's weight 0.65
	-- (1.006 before it; «5.5 по ответу 19»). Its own sea's eggs were the
	-- tightest before: sea 7's, about 90% until boarders (no income) took a
	-- share of seas 5-7's pools (commit 5.2), 75% then, 67% with the
	-- seahorses (commit 5.3).
	Testkit.expectTrue(worst > 0.8 and worst <= 0.92, `the tightest pair at {worst} of the bound`)
end)

t:test("the rule: a sea-3 rare sail and a sea-4 gunner", function()
	local b = config.budget
	Testkit.expectClose(items.sail_s3_rare.value, b.valueBase.rare * b.valueWeight.sail, 1e-15)
	-- Fleet power x5 a sea from sea 1 (owner's answer 4): 5 x 1 x 5^2.
	Testkit.expectEqual(
		items.sail_s3_rare.power,
		math.floor(b.powerBase.rare * b.powerWeight.sail * b.powerGrowth ^ 2 + 0.5)
	)
	Testkit.expectEqual(items.sail_s3_rare.power, 125)
	Testkit.expectEqual(items.crew_gunner_s4_common.effect, nil)
	Testkit.expectEqual(items.crew_gunner_s4_common.power, 2 * 2 * 5 ^ 3)
end)

-- Commit 5.4: a captain multiplies its own ship's cargo; Morgan's +30% on
-- top in the sea of emeralds, the egg's sea.
t:test("a captain's share: a mythic +50%; Morgan (1 + 0.5/2.75) x 1.3 - 1 in sea 6, 0.18 in sea 7", function()
	Testkit.expectClose(Budget.contribution(items.captain_s4_mythic, 0, config, 4), 0.5, 1e-12)
	Testkit.expectClose(
		Budget.contribution(items.captain_s6_legendary, 0, config, 6),
		(1 + 0.5 / 2.75) * 1.3 - 1,
		1e-12
	)
	Testkit.expectClose(Budget.contribution(items.captain_s6_legendary, 0, config, 6), 0.5364, 1e-4)
	Testkit.expectClose(Budget.contribution(items.captain_s6_legendary, 0, config, 7), 0.5 / 2.75, 1e-12)
	-- Without the sea, no skill counted.
	Testkit.expectClose(Budget.contribution(items.captain_s6_legendary, 0, config), 0.5 / 2.75, 1e-12)
end)

-- Stage 3 plan, «5.5 по ответу 19»: an egg of a sea past at the furthest
-- sea's price, worn on that sea's ships.
t:test("a pair: sea 2's egg with sea 7 the furthest -- sea 7's price, level, ships and sails", function()
	local old, at = eggs.egg_s2_basic, eggs.egg_s7_basic
	-- `at` the egg itself is the plain check.
	Testkit.expectClose(Budget.checkRatio(at, items, config, at), Budget.checkRatio(at, items, config), 1e-15)
	Testkit.expectClose(Budget.eggGain(old, items, config, old), Budget.eggGain(old, items, config), 1e-15)
	-- Sea 2's mast boosts the ship of the line's three sails, not the
	-- sloop's one.
	local sails = Budget.sailUpper(at, items, config)
	Testkit.expectClose(sails, 3 * items.sail_s7_mythic.value, 1e-12)
	Testkit.expectClose(sails, 3 * Budget.sailUpper(old, items, config), 1e-12)
	local gain = 0
	for rarity, chance in config.eggs.chances.basic do
		local list = old.pool[rarity] or {}
		local sum = 0
		for _, itemId in list do
			sum += Budget.contribution(items[itemId], sails, config, 7)
		end
		gain += if #list > 0 then chance * sum / #list else 0
	end
	gain *= 1 + config.eggs.goldenItemChance * (config.merge.powerMultiplier[2] - 1)
	Testkit.expectClose(Budget.eggGain(old, items, config, at), gain, 1e-15)
	Testkit.expectClose(
		Budget.checkRatio(old, items, config, at),
		gain / Budget.eggPrice(at, config) / Budget.levelGainPerCoin(7, config),
		1e-12
	)
	-- The hardest pair, sea 2's denser pool, above sea 7's own egg.
	Testkit.expectTrue(Budget.checkRatio(old, items, config, at) > Budget.checkRatio(at, items, config))
end)

return t
