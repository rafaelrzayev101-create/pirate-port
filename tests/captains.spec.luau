-- Captains (stage 3 plan, answers 11-16, readings 6-9; commit 5.4): one
-- slot from the brig, a multiplier of its own ship's cargo, the
-- legendaries' skills, «Надеть» keeps a working skill.
local Testkit = require("./testkit")
local Boss = require("../src/shared/logic/Boss")
local Captains = require("../src/shared/logic/Captains")
local Items = require("../src/shared/logic/Items")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local Ships = require("../src/shared/logic/Ships")
local config = require("../src/shared/data/config")
local items = require("../src/shared/data/items")
local Strings = require("../src/shared/data/strings")

local t = Testkit.new("Captains")

local T0 = 1_800_000_000

local function fleet(seaUnlocked: number, class: string)
	local data = ProfileSchema.template()
	data.seaUnlocked = seaUnlocked
	data.stats.playSeconds = config.ftue.quietEvents.untilSeconds
	data.docks = 2
	data.ships.ship_1.class = class
	data.ships.ship_2 = { class = class, equipped = {}, crew = {} }
	return data
end

t:test("the data: a boatswain to a creature, the four pirates' skills, a normal mythic x1.5, no power", function()
	Testkit.expectEqual(items.captain_s4_common.name, "Боцман пряностей")
	Testkit.expectEqual(items.captain_s5_rare.name, "Морской волк скал")
	Testkit.expectEqual(items.captain_s4_legendary.name, "Чжэн Ши")
	Testkit.expectEqual(items.captain_s5_legendary.perks.bossDamageMult, 2)
	Testkit.expectEqual(items.captain_s6_legendary.perks.emeraldCargo, 0.3)
	Testkit.expectEqual(items.captain_s7_legendary.perks.pastSeaSpeed, 1.5)
	Testkit.expectEqual(items.captain_s4_legendary.perks.fleetPowerMult, 1.05)
	Testkit.expectEqual(items.captain_s6_mythic.perks, nil, "creatures have no skill")
	Testkit.expectClose(items.captain_s4_mythic.value, 0.5, 1e-12)
	Testkit.expectClose(items.captain_s4_common.value, 0.5 / 2.75 ^ 5, 1e-12)
	for _, def in items do
		if def.kind == "captain" then
			Testkit.expectEqual(def.power, 0, def.id)
		end
	end
end)

t:test("the slot: the brig and on; a sloop has none (wrong_slot)", function()
	Testkit.expectEqual(config.shipClasses.sloop.slots.captain, nil)
	Testkit.expectEqual(config.shipClasses.brig.slots.captain, 1)
	local data = fleet(4, "sloop")
	Items.add(data, "captain_s4_common", "normal")
	local ok, reason, invalid =
		Items.equip(data, "ship_1", "captain_1", "captain_s4_common", "normal", config, items, T0)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "wrong_slot")
	Testkit.expectEqual(invalid, true)
	data.ships.ship_1.class = "brig"
	Testkit.expectTrue(Items.equip(data, "ship_1", "captain_1", "captain_s4_common", "normal", config, items, T0))
end)

t:test(
	"it multiplies its own ship's cargo: a board +25% and a mythic captain x1.875, not x1.75; a coin pet on top",
	function()
		local data = fleet(4, "brig")
		local ship = data.ships.ship_1
		ship.equipped.plank_1 = { id = "plank_pine", variant = "normal" }
		ship.equipped.captain_1 = { id = "captain_s4_mythic", variant = "normal" }
		local raw = Ships.baseCargo("brig", 4, config)
		Testkit.expectEqual(Ships.cargoUnits(data, ship, 4, config, items), math.floor(raw * 1.25 * 1.5 + 1e-9))
		-- The other ship carries no captain's bonus.
		Testkit.expectEqual(Ships.cargoUnits(data, data.ships.ship_2, 4, config, items), math.floor(raw + 1e-9))
		-- A gold mythic: x(1 + 0.5 x 3).
		ship.equipped.captain_1 = { id = "captain_s4_mythic", variant = "gold" }
		Testkit.expectEqual(Ships.cargoUnits(data, ship, 4, config, items), math.floor(raw * 1.25 * 2.5 + 1e-9))
		-- A mythic coin pet (x1.5 on every ship): one more multiplier.
		data.pets.equipped.pet_1 = { id = "pet_s4_mythic", variant = "normal" }
		Testkit.expectEqual(Ships.cargoUnits(data, ship, 4, config, items), math.floor(raw * 1.25 * 2.5 * 1.5 + 1e-9))
	end
)

t:test(
	"Morgan: +30% on top in the sea of emeralds, nothing in sea 7; Blackbeard x1.5 faster only to a past sea",
	function()
		local data = fleet(7, "galleon")
		local ship = data.ships.ship_1
		ship.equipped.captain_1 = { id = "captain_s6_legendary", variant = "normal" }
		local value = items.captain_s6_legendary.value
		Testkit.expectClose(Captains.cargoMult(ship, 6, items, config), (1 + value) * 1.3, 1e-12)
		Testkit.expectClose(Captains.cargoMult(ship, 7, items, config), 1 + value, 1e-12)
		-- Blackbeard on the galleon sails to sea 6 while sea 7 is open: a past sea.
		ship.equipped.captain_1 = { id = "captain_s7_legendary", variant = "normal" }
		local bare = table.clone(ship)
		bare.equipped = {}
		Testkit.expectClose(
			Ships.duration(data, ship, 6, config, items),
			Ships.duration(data, bare, 6, config, items) / 1.5,
			1e-9
		)
		data.seaUnlocked = 6
		Testkit.expectClose(
			Ships.duration(data, ship, 6, config, items),
			Ships.duration(data, bare, 6, config, items),
			1e-9
		)
	end
)

t:test(
	"fleet skills: Zheng Shi x1.05, two of him still x1.05; Anne Bonny x2, the strongest, not the product",
	function()
		local data = fleet(5, "frigate")
		local power = Items.fleetPower(data, items, config)
		data.ships.ship_1.equipped.cannon_1 = { id = "cannon_s5_common", variant = "normal" }
		power = Items.fleetPower(data, items, config)
		data.ships.ship_1.equipped.captain_1 = { id = "captain_s4_legendary", variant = "normal" }
		Testkit.expectClose(Boss.effectivePower(data, config, items), power * 1.05, 1e-9)
		data.ships.ship_2.equipped.captain_1 = { id = "captain_s4_legendary", variant = "normal" }
		Testkit.expectClose(Boss.effectivePower(data, config, items), power * 1.05, 1e-9)
		data.ships.ship_1.equipped.captain_1 = { id = "captain_s5_legendary", variant = "normal" }
		data.ships.ship_2.equipped.captain_1 = { id = "captain_s5_legendary", variant = "gold" }
		Testkit.expectClose(Boss.effectivePower(data, config, items), power * 2, 1e-9)
	end
)

t:test("Zheng Shi and Anne Bonny together: x2 x 1.05 = x2.1, each the strongest of its skill", function()
	local data = fleet(5, "frigate")
	data.ships.ship_1.equipped.cannon_1 = { id = "cannon_s5_common", variant = "normal" }
	local power = Items.fleetPower(data, items, config)
	data.ships.ship_1.equipped.captain_1 = { id = "captain_s4_legendary", variant = "normal" }
	data.ships.ship_2.equipped.captain_1 = { id = "captain_s5_legendary", variant = "normal" }
	Testkit.expectClose(Boss.effectivePower(data, config, items), power * 2.1, 1e-9)
end)

t:test("each skill's card text carries its number", function()
	local shown = {
		fleetPowerMult = function(value)
			return "×" .. string.gsub(tostring(value), "%.", ",")
		end,
		bossDamageMult = function(value)
			return "×" .. tostring(value)
		end,
		emeraldCargo = function(value)
			return `+{math.floor(value * 100 + 0.5)}%`
		end,
		pastSeaSpeed = function(value)
			return "×" .. string.gsub(tostring(value), "%.", ",")
		end,
	}
	local seen = 0
	for _, def in items do
		for key, value in def.perks or {} do
			seen += 1
			local text = Strings.items.skills[key]
			Testkit.expectTrue(text ~= nil, key)
			local number = shown[key](value)
			Testkit.expectTrue(string.find(text, number, 1, true) ~= nil, `{key}: «{text}» lacks {number}`)
		end
	end
	Testkit.expectEqual(seen, 4)
end)

t:test(
	"«Надеть» keeps Blackbeard while his ship sails to a past sea, not on a ship of the furthest sea's class",
	function()
		local data = fleet(7, "galleon")
		data.ships.ship_1.equipped.captain_1 = { id = "captain_s7_legendary", variant = "normal" }
		data.ships.ship_2.equipped.captain_1 = { id = "captain_s7_legendary", variant = "normal" }
		Items.add(data, "captain_s7_mythic", "normal")
		Testkit.expectEqual(
			Items.slotFor(data, "captain_s7_mythic", "normal", config, items),
			nil,
			"galleons sail to sea 6"
		)
		local late = fleet(7, "ship_of_the_line")
		late.ships.ship_1.equipped.captain_1 = { id = "captain_s7_legendary", variant = "normal" }
		late.ships.ship_2.equipped.captain_1 = { id = "captain_s7_legendary", variant = "normal" }
		Items.add(late, "captain_s7_mythic", "normal")
		local shipId, slotId = Items.slotFor(late, "captain_s7_mythic", "normal", config, items)
		Testkit.expectEqual(shipId, "ship_1")
		Testkit.expectEqual(slotId, "captain_1")
	end
)

t:test("«Надеть» keeps a captain whose skill works: Anne Bonny stays, Morgan on a sea-7 ship goes", function()
	local data = fleet(5, "frigate")
	data.ships.ship_1.equipped.captain_1 = { id = "captain_s5_legendary", variant = "normal" }
	data.ships.ship_2.equipped.captain_1 = { id = "captain_s5_legendary", variant = "normal" }
	Items.add(data, "captain_s5_mythic", "normal")
	Testkit.expectEqual(Items.slotFor(data, "captain_s5_mythic", "normal", config, items), nil, "the skill works")
	-- Morgan on ships of the line in sea 7 (no emeralds): his skill doesn't.
	local late = fleet(7, "ship_of_the_line")
	late.ships.ship_1.equipped.captain_1 = { id = "captain_s6_legendary", variant = "normal" }
	late.ships.ship_2.equipped.captain_1 = { id = "captain_s6_legendary", variant = "normal" }
	Items.add(late, "captain_s7_mythic", "normal")
	local shipId, slotId = Items.slotFor(late, "captain_s7_mythic", "normal", config, items)
	Testkit.expectEqual(shipId, "ship_1")
	Testkit.expectEqual(slotId, "captain_1")
end)

return t
