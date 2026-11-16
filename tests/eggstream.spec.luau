-- The owner's egg check with the forge and the slot limit
-- (tools/sim/EggStream; stage 3 plan, section «5.5 по ответу 19»): a
-- stream of eggs of sea s at the furthest sea f into an empty fleet, with
-- merges, the free kind change and the slot limit.
local Testkit = require("./testkit")
local Budget = require("../src/shared/logic/Budget")
local EggStream = require("../tools/sim/EggStream")
local config = require("../src/shared/data/config")
local eggs = require("../src/shared/data/eggs")
local items = require("../src/shared/data/items")

local t = Testkit.new("EggStream")

t:test("one egg into an empty fleet is the owner's check, in its own sea and at the furthest", function()
	for _, pair in { { 7, 7 }, { 2, 7 }, { 5, 6 } } do
		local egg, at = eggs[`egg_s{pair[1]}_basic`], eggs[`egg_s{pair[2]}_basic`]
		local result = EggStream.measure(egg, at, items, config, { trials = 200, maxEggs = 1, window = 1 })
		Testkit.expectClose(result.curve[0], Budget.checkRatio(egg, items, config, at), 1e-9)
	end
end)

t:test("without the forge no stream beats one egg (the owner's check)", function()
	local egg = eggs.egg_s7_basic
	local result = EggStream.measure(egg, egg, items, config, { trials = 200, maxEggs = 60, window = 1, forge = false })
	Testkit.expectClose(result.ratio, Budget.checkRatio(egg, items, config), 1e-9)
end)

t:test("the kind change raises the stream, the slot limit holds it at 1 or less", function()
	local egg = eggs.egg_s7_basic
	local with = EggStream.measure(egg, egg, items, config, { trials = 200 })
	local without = EggStream.measure(egg, egg, items, config, { trials = 200, forge = false })
	Testkit.expectTrue(with.ratio > without.ratio, `{with.ratio} > {without.ratio}`)
	Testkit.expectTrue(with.ratio <= 1, `{with.ratio} <= 1`)
	-- Sea 2's pool (four of six items with income) at sea 7's price beats
	-- sea 7's own egg: the hardest pair.
	local old = EggStream.measure(eggs.egg_s2_basic, egg, items, config, { trials = 200 })
	Testkit.expectTrue(old.ratio > with.ratio, `{old.ratio} > {with.ratio}`)
end)

t:test("the slot limit and the merge, by numbers: 3 / 6 / 9 dummies make c / c / 3c", function()
	local cfg = table.clone(config)
	cfg.eggs = table.clone(config.eggs)
	cfg.eggs.chances = table.clone(config.eggs.chances)
	cfg.eggs.chances.test = { common = 1 }
	cfg.eggs.tierPriceMultiplier = table.clone(config.eggs.tierPriceMultiplier)
	cfg.eggs.tierPriceMultiplier.test = 1
	cfg.eggs.goldenItemChance = 0
	local c = 0.1
	local defs = {
		dummy = { id = "dummy", kind = "cannon", rarity = "common", seaId = 7, effect = "power", value = 0 },
		spar = { id = "spar", kind = "mast", rarity = "common", seaId = 7, effect = "cargo", value = c },
	}
	local egg = { seaId = 7, tier = "test", pool = { common = { "dummy" } } }
	local result = EggStream.measure(egg, egg, defs, cfg, { trials = 1, maxEggs = 9, window = 1, slots = { mast = 1 } })
	Testkit.expectClose(result.value[3], c, 1e-12)
	-- The second mast has no slot; the free kind change still makes it.
	Testkit.expectClose(result.value[6], c, 1e-12)
	Testkit.expectClose(result.value[9], 3 * c, 1e-12)
end)

t:test("a kind change of one copy breaks the check: the section fails", function()
	local saved = config.forge.kindInputs
	config.forge.kindInputs = 1
	local ok, section = pcall(EggStream.run, { seas = { 7 }, tiers = { "basic" }, trials = 50 })
	config.forge.kindInputs = saved
	Testkit.expectTrue(ok, tostring(section))
	Testkit.expectTrue(ok and not section.passed and section.worst.ratio > 1, "the section passed")
end)

return t
