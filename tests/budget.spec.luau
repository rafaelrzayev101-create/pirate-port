-- The budget of egg items and the owner's check (src/shared/logic/Budget;
-- stage 3 plan, part 2, decision 6).
local Testkit = require("./testkit")
local Budget = require("../src/shared/logic/Budget")
local config = require("../src/shared/data/config")
local eggs = require("../src/shared/data/eggs")
local items = require("../src/shared/data/items")

local t = Testkit.new("Budget")

t:test("the bound of sea 2's basic egg: 2 x (2^(1/25) - 1) x 556 / 100 = 0.3126", function()
	local egg = eggs.egg_s2_basic
	Testkit.expectEqual(Budget.eggPrice(egg, config), 556)
	local bound = Budget.levelGainPerCoin(2, config) * Budget.eggPrice(egg, config)
	Testkit.expectClose(bound, 2 * (2 ^ (1 / 25) - 1) * 556 / 100, 1e-12)
	Testkit.expectClose(bound, 0.3126, 5e-4)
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

t:test("the temporary numbers keep every egg on sale within the owner's check, the tightest near 90%", function()
	local worst = 0
	for _, egg in eggs do
		if egg.seaId >= 2 and not egg.future then
			local ratio = Budget.checkRatio(egg, items, config)
			Testkit.expectTrue(ratio <= 1, `{egg.id}: {ratio}`)
			worst = math.max(worst, ratio)
		end
	end
	Testkit.expectTrue(worst > 0.85 and worst <= 0.92, `the tightest egg at {worst} of the bound`)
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

return t
