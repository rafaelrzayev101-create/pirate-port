-- Boarders deal boss damage (stage 3 plan, part 5, commit 5.2): the
-- effective power = fleet power x (1 + their damage) x captains' multipliers.
local Testkit = require("./testkit")
local Boss = require("../src/shared/logic/Boss")
local Items = require("../src/shared/logic/Items")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local config = require("../src/shared/data/config")
local items = require("../src/shared/data/items")

local t = Testkit.new("Boarders")

-- The real items and a few stubs (rare, so the bosses' weakest commons stay).
local function withStubs(stubs: { [string]: any })
	local defs = table.clone(items)
	for id, def in stubs do
		def.id = id
		defs[id] = def
	end
	return defs
end

t:test("the rule: +1% for a common, the power ladder up to +10% mythic, power like a sailor's", function()
	Testkit.expectClose(items.crew_boarder_s5_common.value, 0.01, 1e-12)
	Testkit.expectClose(items.crew_boarder_s5_rare.value, 0.025, 1e-12)
	Testkit.expectClose(items.crew_boarder_s7_mythic.value, 0.1, 1e-12)
	Testkit.expectEqual(items.crew_boarder_s5_common.effect, "bossDamage")
	Testkit.expectEqual(items.crew_boarder_s5_common.power, 2 * 1 * 5 ^ 4)
	-- Not before sea 5.
	Testkit.expectEqual(items.crew_boarder_s4_common, nil)
end)

t:test("the effective power: (fleet power) x (1 + the boarders' damage at their tiers)", function()
	local data = ProfileSchema.template()
	data.seaUnlocked = 5
	data.ships.ship_1.class = "frigate"
	data.ships.ship_1.equipped.cannon_1 = { id = "cannon_s5_common", variant = "normal" } -- 2 x 2 x 625 = 2 500
	data.ships.ship_1.equipped.crew_1 = { id = "crew_boarder_s5_common", variant = "normal" } -- 1 250, +1%
	data.ships.ship_1.equipped.crew_2 = { id = "crew_boarder_s5_common", variant = "gold" } -- 3 750, +3%
	Testkit.expectEqual(Items.fleetPower(data, items, config), 7500)
	Testkit.expectClose(Boss.damageShare(data, config, items), 0.04, 1e-12)
	Testkit.expectClose(Boss.effectivePower(data, config, items), 7500 * 1.04, 1e-9)
end)

t:test("a captain's x2 against bosses multiplies; it is never added to the boarders' share", function()
	local defs = withStubs({
		captain_stub = { kind = "captain", rarity = "legendary", seaId = 4, power = 0, perks = { bossDamageMult = 2 } },
	})
	local data = ProfileSchema.template()
	data.seaUnlocked = 5
	data.ships.ship_1.class = "frigate"
	data.ships.ship_1.equipped.cannon_1 = { id = "cannon_s5_common", variant = "normal" }
	data.ships.ship_1.equipped.crew_1 = { id = "crew_boarder_s5_common", variant = "normal" }
	data.ships.ship_1.equipped.captain_1 = { id = "captain_stub", variant = "normal" }
	Testkit.expectClose(Boss.effectivePower(data, config, defs), 3750 * 1.01 * 2, 1e-9)
end)

t:test("on the edge: 64 power x 1.25 = 80 beats the monkey king's 80; x1.2 falls short", function()
	local defs = withStubs({
		boarder_stub = {
			kind = "crew",
			role = "boarder",
			rarity = "rare",
			seaId = 2,
			power = 4,
			effect = "bossDamage",
			value = 0.25,
		},
		boarder_weak = {
			kind = "crew",
			role = "boarder",
			rarity = "rare",
			seaId = 2,
			power = 4,
			effect = "bossDamage",
			value = 0.2,
		},
	})
	local function ready(boarderId: string)
		local data = ProfileSchema.template()
		data.seaUnlocked = 3
		data.bosses.monkey_king = "available"
		local equipped = data.ships.ship_1.equipped
		equipped.cannon_1 = { id = "cannon_s2_common", variant = "normal" } -- 20
		equipped.cannon_2 = { id = "cannon_s2_common", variant = "normal" } -- 20
		equipped.mast_1 = { id = "mast_s2_common", variant = "normal" } -- 10
		equipped.sail_1 = { id = "sail_s2_common", variant = "normal" } -- 10
		equipped.crew_1 = { id = boarderId, variant = "normal" } -- 4
		return data
	end
	Testkit.expectEqual(Boss.requiredPower(config.bosses.monkey_king, config, defs), 80)
	local data = ready("boarder_stub")
	Testkit.expectEqual(Items.fleetPower(data, defs, config), 64)
	Testkit.expectEqual(Boss.effectivePower(data, config, defs), 80)
	Testkit.expectTrue((Boss.fight(data, "monkey_king", config, defs, 1_800_000_000)))
	local short = ready("boarder_weak")
	local ok, reason = Boss.fight(short, "monkey_king", config, defs, 1_800_000_000)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "not_enough_power")
end)

t:test("«Надеть» never puts a boarder over a cook: crew of another role is joined, not replaced", function()
	local data = ProfileSchema.template()
	data.seaUnlocked = 5
	data.ships.ship_1.class = "frigate"
	for n = 1, config.shipClasses.frigate.slots.crew do
		data.ships.ship_1.equipped[`crew_{n}`] = { id = "crew_cook_s3_common", variant = "normal" }
	end
	Items.add(data, "crew_boarder_s5_mythic", "normal")
	local shipId, slotId = Items.slotFor(data, "crew_boarder_s5_mythic", "normal", config, items)
	Testkit.expectEqual(shipId, nil)
	Testkit.expectEqual(slotId, nil)
end)

return t
