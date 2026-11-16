-- The forge (stage 3 plan, answers 11-16 reading 11; owner's answers 15
-- and 17; plan section «answer 17», reading 7): a rarity up at the
-- furthest sea's basic egg, a kind for free inside one sea, rarity and
-- variant; copies in the hold only; no secrets, pine or captain kinds.
local Testkit = require("./testkit")
local Catalog = require("../src/shared/logic/Catalog")
local CatalogRewards = require("../src/shared/logic/CatalogRewards")
local Forge = require("../src/shared/logic/Forge")
local Items = require("../src/shared/logic/Items")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local config = require("../src/shared/data/config")
local items = require("../src/shared/data/items")
local eggs = require("../src/shared/data/eggs")

local t = Testkit.new("Forge")

local function atSea(seaId: number, coins: number)
	local data = ProfileSchema.template()
	data.seaUnlocked = seaId
	data.coins = coins
	return data
end

t:test("rarity prices by the furthest sea's basic egg, for an item of any sea; gold x3, rainbow x15", function()
	local seven = atSea(7, 0)
	-- 2 x 1 735 937.5 / 0.35 = 9 919 642.86 -> 9 919 643.
	Testkit.expectEqual(Forge.rarityPrice("plank_s7_common", "normal", seven, config, items), 9919643)
	Testkit.expectEqual(Forge.rarityPrice("plank_s2_common", "normal", seven, config, items), 9919643)
	Testkit.expectEqual(Forge.rarityPrice("cannon_bronze", "normal", seven, config, items), 9919643)
	Testkit.expectEqual(Forge.rarityPrice("plank_s7_uncommon", "normal", seven, config, items), 31562500)
	Testkit.expectEqual(Forge.rarityPrice("plank_s7_rare", "normal", seven, config, items), 115729167)
	-- Gold and rainbow: the variant's copies inside the rounding.
	Testkit.expectEqual(Forge.rarityPrice("plank_s7_common", "gold", seven, config, items), 29758929)
	Testkit.expectEqual(Forge.rarityPrice("plank_s7_common", "rainbow", seven, config, items), 148794643)
	local five = atSea(5, 0)
	Testkit.expectEqual(Forge.rarityPrice("plank_s5_common", "normal", five, config, items), 396786)
	Testkit.expectEqual(Forge.rarityPrice("plank_s2_uncommon", "normal", five, config, items), 1262500)
	Testkit.expectEqual(Forge.rarityPrice("crew_cook_s5_rare", "normal", five, config, items), 4629167)
end)

t:test("a rarity up: the same kind, role, sea and variant one step up; coins exactly the price", function()
	local data = atSea(5, 10_000_000)
	Items.add(data, "crew_cook_s5_common", "gold", 2)
	local price = Forge.rarityPrice("crew_cook_s5_common", "gold", data, config, items) :: number
	local ok, result = Forge.upRarity(data, "crew_cook_s5_common", "gold", config, items)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectEqual(result.itemId, "crew_cook_s5_uncommon")
	Testkit.expectEqual(data.coins, 10_000_000 - price)
	Testkit.expectEqual(Items.count(data, "crew_cook_s5_common", "gold"), 1)
	Testkit.expectEqual(Items.count(data, "crew_cook_s5_uncommon", "gold"), 1)
	Testkit.expectTrue(Catalog.has(data, "crew_cook_s5_uncommon", "gold"), "the book marks the result")
	Testkit.expectTrue(data.catalogNew[Catalog.key("crew_cook_s5_uncommon", "gold")] == true, "a new row is NEW")
	-- Pets and captains go up too.
	Testkit.expectEqual(Forge.rarityTarget("pet_s5_common", config, items), "pet_s5_uncommon")
	Testkit.expectEqual(Forge.rarityTarget("captain_s5_rare", config, items), "captain_s5_epic")
end)

t:test("refusals: short of coins (no strike); epic up, no step, pine, secret, closed (strikes)", function()
	local data = atSea(5, 10)
	Items.add(data, "plank_s5_common", "normal")
	local ok, reason, invalid = Forge.upRarity(data, "plank_s5_common", "normal", config, items)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "not_enough_coins")
	Testkit.expectEqual(invalid, nil)
	data.coins = 1e12
	for _, case in
		{
			{ "plank_s5_epic", "the forge raises up to epic" },
			{ "plank_pine", "the pine: only from the shipyard" },
			{ "crew_navigator_s5_secret", "a secret" },
			{ "mast_spruce_myth", "a mythic" },
		}
	do
		Items.add(data, case[1], "normal")
		ok, reason, invalid = Forge.upRarity(data, case[1], "normal", config, items)
		Testkit.expectEqual(ok, false, case[2])
		Testkit.expectEqual(reason, "no_rarity_step", case[2])
		Testkit.expectEqual(invalid, true, case[2])
	end
	-- Sea 1 has no uncommon board: the pine has no step anyway, and the
	-- target of an uncommon sail of sea 1 is the rare one.
	Testkit.expectEqual(Forge.rarityTarget("sail_burlap_sturdy", config, items), "sail_burlap_carved")
	-- A sea without the next rarity of the kind: no step, a strike.
	local gap = table.clone(items)
	gap.plank_s5_uncommon = nil
	Testkit.expectEqual(Forge.rarityTarget("plank_s5_common", config, gap), nil)
	local stepless = atSea(5, 1e12)
	Items.add(stepless, "plank_s5_common", "normal")
	ok, reason, invalid = Forge.upRarity(stepless, "plank_s5_common", "normal", config, gap)
	Testkit.expectEqual(reason, "no_rarity_step")
	Testkit.expectEqual(invalid, true)
	Testkit.expectEqual(stepless.coins, 1e12, "no coins taken")
	-- No copy in the hold: a worn one doesn't count.
	local worn = atSea(5, 1e12)
	worn.ships.ship_1.equipped.mast_1 = { id = "mast_s5_common", variant = "normal" }
	ok, reason, invalid = Forge.upRarity(worn, "mast_s5_common", "normal", config, items)
	Testkit.expectEqual(reason, "not_owned")
	Testkit.expectEqual(invalid, true)
	-- Before gate 5.
	local early = atSea(4, 1e12)
	Items.add(early, "plank_s2_common", "normal")
	ok, reason, invalid = Forge.upRarity(early, "plank_s2_common", "normal", config, items)
	Testkit.expectEqual(reason, "forge_closed")
	Testkit.expectEqual(invalid, true)
end)

t:test("a kind: three copies of one sea, rarity and variant into one chosen, free; pets with ship items", function()
	local data = atSea(5, 123)
	Items.add(data, "cannon_s5_rare", "gold")
	Items.add(data, "pet_s5_rare", "gold")
	Items.add(data, "mast_s5_rare", "gold")
	local ok, result =
		Forge.reforge(data, { "cannon_s5_rare", "pet_s5_rare", "mast_s5_rare" }, "gold", "plank_s5_rare", config, items)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectEqual(data.coins, 123, "free")
	Testkit.expectEqual(Items.count(data, "plank_s5_rare", "gold"), 1)
	Testkit.expectEqual(Items.count(data, "cannon_s5_rare", "gold"), 0)
	Testkit.expectEqual(Items.count(data, "pet_s5_rare", "gold"), 0)
	-- Three copies of one item, into a pet.
	Items.add(data, "sail_s2_common", "normal", 3)
	ok, result = Forge.reforge(
		data,
		{ "sail_s2_common", "sail_s2_common", "sail_s2_common" },
		"normal",
		"plank_s2_common",
		config,
		items
	)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectEqual(Items.count(data, "sail_s2_common", "normal"), 0)
	Testkit.expectEqual(Items.count(data, "plank_s2_common", "normal"), 1)
	-- The targets: every item of the sea and rarity but captains.
	local targets = Forge.kindTargets("cannon_s5_rare", config, items)
	Testkit.expectTrue(table.find(targets, "pet_s5_rare") ~= nil, "a pet")
	Testkit.expectTrue(table.find(targets, "captain_s5_rare") == nil, "no captain")
	Testkit.expectEqual(#Forge.kindTargets("captain_s5_rare", config, items), 0)
end)

t:test("a kind refused: another sea, rarity or variant, a captain, pine or secret (strikes); short copies", function()
	local data = atSea(7, 0)
	Items.add(data, "plank_s5_common", "normal", 3)
	Items.add(data, "plank_s7_common", "normal", 3)
	Items.add(data, "captain_s5_common", "normal", 3)
	Items.add(data, "plank_pine", "normal", 3)
	local function refuse(inputs, variant, target, reason, label)
		local ok, why, invalid = Forge.reforge(data, inputs, variant, target, config, items)
		Testkit.expectEqual(ok, false, label)
		Testkit.expectEqual(why, reason, label)
		Testkit.expectEqual(invalid, true, label)
	end
	local three5 = { "plank_s5_common", "plank_s5_common", "plank_s5_common" }
	refuse(three5, "normal", "plank_s7_common", "bad_inputs", "the target of another sea")
	refuse(three5, "normal", "mast_s5_uncommon", "bad_inputs", "the target of another rarity")
	refuse(
		{ "plank_s5_common", "plank_s5_common", "plank_s7_common" },
		"normal",
		"mast_s5_common",
		"bad_inputs",
		"mixed seas"
	)
	refuse(three5, "normal", "captain_s5_common", "bad_target", "a captain out")
	refuse(
		{ "captain_s5_common", "captain_s5_common", "captain_s5_common" },
		"normal",
		"plank_s5_common",
		"bad_inputs",
		"captains in"
	)
	refuse({ "plank_pine", "plank_pine", "plank_pine" }, "normal", "mast_spruce", "bad_inputs", "the pine in")
	refuse({ "mast_spruce", "mast_spruce", "mast_spruce" }, "normal", "plank_pine", "bad_target", "the pine out")
	refuse(
		{ "crew_cook_s7_common", "crew_cook_s7_common", "crew_cook_s7_common" },
		"normal",
		"crew_cook_s7_secret",
		"bad_target",
		"a secret out"
	)
	refuse({ "plank_s5_common", "plank_s5_common" }, "normal", "mast_s5_common", "bad_inputs", "two copies")
	refuse(three5, "gold", "mast_s5_common", "not_owned", "no gold copies")
	Testkit.expectEqual(Items.count(data, "plank_s5_common", "normal"), 3, "nothing taken")
end)

t:test("a forge result brings a section to its threshold: the next check pays it once", function()
	local data = atSea(5, 1e12)
	Catalog.startMarks(data, config)
	local _, total = Catalog.progress(data, 2, items, config)
	local need = math.ceil(config.catalog.rewards.thresholds[1] * total / 100)
	-- Mark sea 2's rows up to one short of the first threshold.
	local marked = 0
	for _, row in Catalog.rows(2, items, config) do
		local def = items[row.itemId]
		if
			marked < need - 1
			and Catalog.counted(def, row.variant, config)
			and row.itemId ~= "plank_s2_uncommon"
			and not Catalog.has(data, row.itemId, row.variant)
		then
			Catalog.mark(data, row.itemId, row.variant)
			marked += 1
		end
	end
	local ctx = {
		rng = {
			NextNumber = function()
				return 0.5
			end,
		},
		cfg = config,
		eggs = eggs,
		items = items,
		now = 0,
	}
	Testkit.expectEqual(#CatalogRewards.grantDue(data, config, items, ctx), 0, "one short")
	Items.add(data, "plank_s2_common", "normal")
	local ok, result = Forge.upRarity(data, "plank_s2_common", "normal", config, items)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectTrue(result.isNew, "a new row")
	local granted = CatalogRewards.grantDue(data, config, items, ctx)
	Testkit.expectEqual(#granted, 1)
	Testkit.expectEqual(granted[1].seaId, 2)
	Testkit.expectEqual(#CatalogRewards.grantDue(data, config, items, ctx), 0, "once")
end)

return t
