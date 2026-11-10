-- Pets (stage 3 plan, answers 11-16, readings 1-5; commit 5.3): slots by
-- the gates, the owner's caps, a multiplier on the cargo fixed at
-- departure, «Надеть» by bonus, the strikes of Pet_Equip / Pet_Unequip.
local Testkit = require("./testkit")
local EggShop = require("../src/shared/logic/EggShop")
local Items = require("../src/shared/logic/Items")
local Pets = require("../src/shared/logic/Pets")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local Ships = require("../src/shared/logic/Ships")
local config = require("../src/shared/data/config")
local items = require("../src/shared/data/items")

local t = Testkit.new("Pets")

local T0 = 1_800_000_000
local calm = {
	NextNumber = function(_self)
		return 0.5
	end,
}

local function atSea(seaUnlocked: number)
	local data = ProfileSchema.template()
	data.seaUnlocked = seaUnlocked
	data.stats.playSeconds = config.ftue.quietEvents.untilSeconds
	data.stats.voyages = 1
	return data
end

-- A test pet of a bonus at a value (the data's pets are on the rule).
local function testPets()
	local defs = table.clone(items)
	defs.coin_test = {
		id = "coin_test",
		kind = "pet",
		rarity = "mythic",
		seaId = 4,
		role = "coins",
		effect = "petCoins",
		value = 0.5,
		power = 0,
	}
	defs.luck_test = {
		id = "luck_test",
		kind = "pet",
		rarity = "mythic",
		seaId = 3,
		role = "luck",
		effect = "luck",
		value = 1,
		power = 0,
	}
	defs.open_test = {
		id = "open_test",
		kind = "pet",
		rarity = "mythic",
		seaId = 5,
		role = "openSpeed",
		effect = "openSpeed",
		value = 1,
		power = 0,
	}
	return defs
end

t:test("slots: 0 / 1 / 2 / 3 open with seas 2 / 3 / 6 / 9", function()
	for _, case in { { 2, 0 }, { 3, 1 }, { 5, 1 }, { 6, 2 }, { 8, 2 }, { 9, 3 }, { 10, 3 } } do
		Testkit.expectEqual(Pets.slotCount(case[1], config), case[2], `sea {case[1]}`)
	end
end)

t:test("the data: a parrot of sea 3 (luck), a monkey of sea 4 (coins); a normal mythic at its bonus's cap", function()
	Testkit.expectEqual(items.pet_s3_common.name, "Попугай")
	Testkit.expectEqual(items.pet_s4_rare.name, "Смышлёная обезьянка")
	Testkit.expectEqual(items.pet_s3_mythic.role, "luck")
	Testkit.expectEqual(items.pet_s4_mythic.role, "coins")
	Testkit.expectEqual(items.pet_s5_mythic.role, "openSpeed")
	Testkit.expectClose(items.pet_s4_mythic.value, 0.5, 1e-12)
	Testkit.expectClose(items.pet_s3_mythic.value, 1, 1e-12)
	Testkit.expectClose(items.pet_s5_common.value, 0.1, 1e-12)
	-- Down the egg budget's step: +0.32% for a common coin pet.
	Testkit.expectClose(items.pet_s4_common.value, 0.5 * 0.0081 / (0.0081 * 2.75 ^ 5), 1e-12)
	for _, def in items do
		if def.kind == "pet" then
			Testkit.expectEqual(def.power, 0, def.id)
		end
	end
end)

t:test("the owner's caps: three rainbow mythic coin pets give x1.5, three luck pets x2; open speed has none", function()
	local defs = testPets()
	local data = atSea(9)
	for n = 1, 3 do
		data.pets.equipped[`pet_{n}`] = { id = "coin_test", variant = "rainbow" }
	end
	Testkit.expectEqual(Pets.coinMult(data, defs, config), 1.5)
	for n = 1, 3 do
		data.pets.equipped[`pet_{n}`] = { id = "luck_test", variant = "rainbow" }
	end
	Testkit.expectEqual(Pets.luckMult(data, defs, config), 2)
	for n = 1, 3 do
		data.pets.equipped[`pet_{n}`] = { id = "open_test", variant = "gold" }
	end
	Testkit.expectClose(Pets.openSpeed(data, defs, config), 9, 1e-12)
end)

t:test("a coin pet multiplies the cargo: a pine board +25% and the pets' x1.5 give x1.875, not x1.75", function()
	local defs = testPets()
	local data = atSea(4)
	local ship = data.ships.ship_1
	local base = Ships.cargoUnits(data, ship, 1, config, defs)
	ship.equipped.plank_1 = { id = "plank_pine", variant = "normal" }
	data.pets.equipped.pet_1 = { id = "coin_test", variant = "normal" }
	local raw = Ships.baseCargo("boat", 1, config)
	Testkit.expectEqual(Ships.cargoUnits(data, ship, 1, config, defs), math.floor(raw * 1.25 * 1.5 + 1e-9))
	Testkit.expectTrue(Ships.cargoUnits(data, ship, 1, config, defs) > base)
end)

t:test("the cargo is fixed at departure: a coin pet taken off afterwards changes nothing of that voyage", function()
	local defs = testPets()
	local data = atSea(4)
	Items.add(data, "coin_test", "normal")
	Testkit.expectTrue(Pets.equip(data, "pet_1", "coin_test", "normal", config, defs))
	Ships.send(data, "ship_1", T0, calm, config, defs)
	local cargo = data.ships.ship_1.voyage.cargo
	Testkit.expectTrue(Pets.unequip(data, "pet_1", config))
	Testkit.expectEqual(data.ships.ship_1.voyage.cargo, cargo)
	Testkit.expectEqual(Items.count(data, "coin_test", "normal"), 1, "back in the hold")
end)

t:test(
	"luck: a cook +50% and a luck pet +100% give x3 (they multiply), a boost x2 x6, a boost x8 the cap x10",
	function()
		local defs = testPets()
		defs.cook_test = {
			id = "cook_test",
			kind = "crew",
			role = "cook",
			rarity = "rare",
			seaId = 3,
			effect = "luck",
			value = 0.5,
			power = 1,
		}
		local data = atSea(3)
		data.ships.ship_1.equipped.crew_1 = { id = "cook_test", variant = "normal" }
		data.pets.equipped.pet_1 = { id = "luck_test", variant = "normal" }
		Testkit.expectEqual(EggShop.luck(data, T0, config, defs), 3)
		data.boosts.luck = { mult = 2, expiresAt = T0 + 600 }
		Testkit.expectEqual(EggShop.luck(data, T0, config, defs), 6)
		data.boosts.luck = { mult = 8, expiresAt = T0 + 600 }
		Testkit.expectEqual(EggShop.luck(data, T0, config, defs), 10)
	end
)

t:test(
	"Pet_Equip: a closed or forged slot, a non-pet, a copy not owned -- strikes; an empty slot off -- none",
	function()
		local data = atSea(3)
		Items.add(data, "pet_s3_rare", "normal")
		Items.add(data, "crew_sailor", "normal")
		for _, case in
			{
				{ "pet_2", "pet_s3_rare", "normal", "wrong_slot" },
				{ "pet_01", "pet_s3_rare", "normal", "wrong_slot" },
				{ "pet_1", "crew_sailor", "normal", "not_a_pet" },
				{ "pet_1", "pet_s3_rare", "gold", "not_owned" },
			}
		do
			local ok, reason, invalid = Pets.equip(data, case[1], case[2], case[3], config, items)
			Testkit.expectEqual(ok, false)
			Testkit.expectEqual(reason, case[4], case[1] .. " " .. case[2])
			Testkit.expectEqual(invalid, true)
		end
		local ok, reason, invalid = Pets.unequip(data, "pet_1", config)
		Testkit.expectEqual(ok, false)
		Testkit.expectEqual(reason, "slot_empty")
		Testkit.expectEqual(invalid, nil)
		-- A closed or forged slot off: a strike.
		for _, slotId in { "pet_2", "pet_01", "pet_x" } do
			local off, why, bad = Pets.unequip(data, slotId, config)
			Testkit.expectEqual(off, false)
			Testkit.expectEqual(why, "wrong_slot", slotId)
			Testkit.expectEqual(bad, true)
		end
		Testkit.expectTrue(Pets.equip(data, "pet_1", "pet_s3_rare", "normal", config, items))
		Testkit.expectEqual(Items.count(data, "pet_s3_rare", "normal"), 0)
	end
)

t:test("«Надеть»: never a pet of another bonus over one; nothing at the cap", function()
	local defs = testPets()
	local data = atSea(4)
	data.pets.equipped.pet_1 = { id = "luck_test", variant = "normal" }
	Items.add(data, "coin_test", "normal")
	Testkit.expectEqual(Pets.bestSlot(data, "coin_test", "normal", config, defs), nil, "the one slot holds luck")
	-- Sea 6: a second slot -- the coin pet goes there.
	data.seaUnlocked = 6
	Testkit.expectEqual(Pets.bestSlot(data, "coin_test", "normal", config, defs), "pet_2")
	-- A coin pet at the cap already: another adds nothing.
	data.pets.equipped.pet_2 = { id = "coin_test", variant = "normal" }
	data.seaUnlocked = 9
	Testkit.expectEqual(Pets.bestSlot(data, "coin_test", "normal", config, defs), nil, "coins at x1.5")
	-- A stronger luck pet replaces the weaker one of its bonus.
	Items.add(data, "pet_s3_common", "normal")
	data.pets.equipped.pet_3 = { id = "pet_s3_common", variant = "normal" }
	Items.add(data, "pet_s3_rare", "normal")
	Testkit.expectEqual(Pets.bestSlot(data, "pet_s3_rare", "normal", config, defs), nil, "luck at x2 with luck_test")
	data.pets.equipped.pet_1 = nil
	Testkit.expectEqual(Pets.bestSlot(data, "pet_s3_rare", "normal", config, defs), "pet_1", "an empty slot first")
end)

t:test("a merge takes the worn pet as its one worn copy: the gold pet stays worn", function()
	local data = atSea(3)
	Items.add(data, "pet_s3_rare", "normal", 3)
	Testkit.expectTrue(Pets.equip(data, "pet_1", "pet_s3_rare", "normal", config, items))
	Testkit.expectEqual(Items.count(data, "pet_s3_rare", "normal"), 2)
	local ok, result = Items.merge(data, "pet_s3_rare", "normal", config, items)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectEqual(result.shipId, Items.PETS)
	Testkit.expectEqual(data.pets.equipped.pet_1.variant, "gold")
	Testkit.expectEqual(Items.count(data, "pet_s3_rare", "normal"), 0)
end)

t:test("auto-sell keeps a pet «Надеть» has a slot for", function()
	local data = atSea(3)
	data.settings.autoSell.common = true
	Items.add(data, "pet_s3_common", "normal", 4)
	Testkit.expectEqual(
		Items.autoSellDue(data, "pet_s3_common", "normal", false, config, items),
		false,
		"a slot is open"
	)
	data.pets.equipped.pet_1 = { id = "pet_s3_rare", variant = "normal" }
	Testkit.expectEqual(
		Items.autoSellDue(data, "pet_s3_common", "normal", false, config, items),
		true,
		"a stronger one is worn"
	)
end)

return t
