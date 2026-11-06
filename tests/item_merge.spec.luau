local Testkit = require("./testkit")
local Items = require("../src/shared/logic/Items")
local Ships = require("../src/shared/logic/Ships")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local config = require("../src/shared/data/config")
local items = require("../src/shared/data/items")

local t = Testkit.new("ItemMerge")

local calmRng = {
	NextNumber = function(_self)
		return 0.5
	end,
}

local function withBoats()
	local data = ProfileSchema.template()
	data.ships.ship_2 = { class = "boat", equipped = {}, crew = {} }
	return data
end

t:test("3 normal copies in the hold become 1 gold in the hold", function()
	local data = withBoats()
	Items.add(data, "mast_spruce", "normal", 3)
	local ok, result = Items.merge(data, "mast_spruce", "normal", config, items)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectEqual(result.to, "gold")
	Testkit.expectEqual(Items.count(data, "mast_spruce", "normal"), 0)
	Testkit.expectEqual(Items.count(data, "mast_spruce", "gold"), 1)
	Testkit.expectTrue(result.isNew)
	Testkit.expectEqual(data.stats.merges, 1)
end)

t:test("2 in the hold + the board on boat 1 -> a gold board in boat 1's slot", function()
	local data = withBoats()
	data.ships.ship_1.equipped.plank_1 = { id = "plank_pine", variant = "normal" }
	data.ships.ship_2.equipped.plank_1 = { id = "plank_pine", variant = "normal" }
	Items.add(data, "plank_pine", "normal", 2)
	local ok, result = Items.merge(data, "plank_pine", "normal", config, items)
	Testkit.expectTrue(ok)
	Testkit.expectEqual(result.shipId, "ship_1")
	Testkit.expectEqual(data.ships.ship_1.equipped.plank_1.variant, "gold")
	Testkit.expectEqual(data.ships.ship_2.equipped.plank_1.variant, "normal", "boat 2 keeps its board")
	Testkit.expectEqual(Items.count(data, "plank_pine", "normal"), 0)
	Testkit.expectEqual(Items.count(data, "plank_pine", "gold"), 0, "the gold board is on the boat")
	Testkit.expectTrue(data.catalog.plank_pine.gold)
end)

t:test("the gold board's next voyage carries x1.75", function()
	local data = withBoats()
	data.ships.ship_1.equipped.plank_1 = { id = "plank_pine", variant = "normal" }
	Items.add(data, "plank_pine", "normal", 2)
	Items.merge(data, "plank_pine", "normal", config, items)
	local _, sent = Ships.send(data, "ship_1", 0, calmRng, config, items)
	local base = config.economy.shipUnitsPerMinute * config.seas[1].voyageSeconds / 60
	Testkit.expectEqual(sent.cargo, math.floor(base * 1.75 + 1e-9))
end)

t:test("at most one equipped copy counts: 1 in the hold + 2 equipped is not enough", function()
	local data = withBoats()
	data.ships.ship_1.equipped.plank_1 = { id = "plank_pine", variant = "normal" }
	data.ships.ship_2.equipped.plank_1 = { id = "plank_pine", variant = "normal" }
	Items.add(data, "plank_pine", "normal", 1)
	local ok, reason, invalid = Items.merge(data, "plank_pine", "normal", config, items)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "not_enough_copies")
	Testkit.expectTrue(not invalid)
	Testkit.expectEqual(Items.count(data, "plank_pine", "normal"), 1)
end)

t:test("hold copies are used first; the equipped one stays when the hold has enough", function()
	local data = withBoats()
	data.ships.ship_1.equipped.plank_1 = { id = "plank_pine", variant = "normal" }
	Items.add(data, "plank_pine", "normal", 4)
	local _, result = Items.merge(data, "plank_pine", "normal", config, items)
	Testkit.expectEqual(result.shipId, nil)
	Testkit.expectEqual(Items.count(data, "plank_pine", "normal"), 1)
	Testkit.expectEqual(Items.count(data, "plank_pine", "gold"), 1)
	Testkit.expectEqual(data.ships.ship_1.equipped.plank_1.variant, "normal")
end)

t:test("5 gold -> 1 rainbow; rainbow and unknown items can't merge", function()
	local data = withBoats()
	Items.add(data, "cannon_bronze", "gold", 5)
	local ok, result = Items.merge(data, "cannon_bronze", "gold", config, items)
	Testkit.expectTrue(ok)
	Testkit.expectEqual(result.to, "rainbow")
	Items.add(data, "cannon_bronze", "rainbow", 4)
	Testkit.expectEqual(select(3, Items.merge(data, "cannon_bronze", "rainbow", config, items)), true)
	Testkit.expectEqual(select(3, Items.merge(data, "cannon_nope", "normal", config, items)), true)
end)

t:test("merging never creates copies: normal-equivalents stay the same", function()
	local data = withBoats()
	Items.add(data, "sail_burlap", "normal", 17)
	local function equivalents()
		return Items.count(data, "sail_burlap", "normal")
			+ 3 * Items.count(data, "sail_burlap", "gold")
			+ 15 * Items.count(data, "sail_burlap", "rainbow")
	end
	local before = equivalents()
	local merges = 0
	for _, variant in { "normal", "gold" } do
		while Items.merge(data, "sail_burlap", variant, config, items) do
			merges += 1
		end
	end
	Testkit.expectEqual(merges, 6, "17 normal -> 5 gold (2 left) -> 1 rainbow")
	Testkit.expectEqual(equivalents(), before)
	Testkit.expectEqual(Items.count(data, "sail_burlap", "rainbow"), 1)
end)

return t
