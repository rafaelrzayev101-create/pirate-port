local Testkit = require("./testkit")
local Ships = require("../src/shared/logic/Ships")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local config = require("../src/shared/data/config")

local t = Testkit.new("Ships")

local T0 = 1_800_000_000

-- Always rolls 0.5 -> "nothing" (the first 90% of the event table).
local calmRng = {
	NextNumber = function(_self)
		return 0.5
	end,
}

local ITEMS = {
	plank_pine = { id = "plank_pine", effect = "cargo", power = 0.25 },
	mast_spruce = { id = "mast_spruce", effect = "fleetPower", power = 5 },
}

local function fresh()
	return ProfileSchema.template()
end

local function expectedBase(seaId: number): number
	return config.economy.shipUnitsPerMinute * config.seas[seaId].voyageSeconds / 60
end

t:test("readyAt rounds a fractional voyage up to whole seconds (45 / 1.4 = 32.14 s)", function()
	local ship = { voyage = { departedAt = T0, duration = 45 / 1.4 } }
	Testkit.expectEqual(Ships.readyAt(ship.voyage), T0 + 33)
	Testkit.expectEqual(Ships.state(ship, T0 + 32), "AtSea", "the server's os.time() at +32 still says at sea")
	Testkit.expectEqual(Ships.state(ship, T0 + 33), "Ready")
	Testkit.expectEqual(Ships.readyAt({ departedAt = T0, duration = 20 }), T0 + 20, "whole durations are unchanged")
end)

t:test("a new ship is Idle; after send it is AtSea, then Ready on arrival", function()
	local data = fresh()
	Testkit.expectEqual(Ships.state(data.ships.ship_1, T0), "Idle")
	local ok, result = Ships.send(data, "ship_1", T0, calmRng, config, ITEMS)
	Testkit.expectTrue(ok, tostring(result))
	Testkit.expectEqual(result.duration, config.seas[1].voyageSeconds)
	Testkit.expectEqual(Ships.state(data.ships.ship_1, T0 + 19), "AtSea")
	Testkit.expectEqual(Ships.state(data.ships.ship_1, T0 + 20), "Ready")
	Testkit.expectEqual(data.stats.voyages, 1)
end)

t:test("the first voyage carries floor(r * 20 / 60) units of the sea's resource", function()
	local data = fresh()
	local _, result = Ships.send(data, "ship_1", T0, calmRng, config, ITEMS)
	Testkit.expectEqual(result.cargo, math.floor(expectedBase(1)))
	local ok, claimed = Ships.claim(data, "ship_1", T0 + 20, config)
	Testkit.expectTrue(ok)
	Testkit.expectEqual(claimed.resourceId, "fish")
	Testkit.expectEqual(data.warehouse.fish.units, math.floor(expectedBase(1)))
	Testkit.expectEqual(Ships.state(data.ships.ship_1, T0 + 20), "Idle")
end)

t:test("voyages go to the furthest open sea", function()
	local data = fresh()
	data.seaUnlocked = 2
	local _, result = Ships.send(data, "ship_1", T0, calmRng, config, ITEMS)
	Testkit.expectEqual(result.seaId, 2)
	Testkit.expectEqual(result.duration, config.seas[2].voyageSeconds)
	Testkit.expectEqual(result.cargo, math.floor(expectedBase(2)))
end)

t:test("sending a ship that is not Idle is a game refusal, an unknown ship is invalid", function()
	local data = fresh()
	Ships.send(data, "ship_1", T0, calmRng, config, ITEMS)
	local ok, reason, invalid = Ships.send(data, "ship_1", T0 + 1, calmRng, config, ITEMS)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "not_idle")
	Testkit.expectTrue(not invalid)
	local ok2, reason2, invalid2 = Ships.send(data, "ship_9", T0, calmRng, config, ITEMS)
	Testkit.expectEqual(ok2, false)
	Testkit.expectEqual(reason2, "no_ship")
	Testkit.expectTrue(invalid2 == true)
end)

t:test("claiming before arrival is refused and changes nothing", function()
	local data = fresh()
	Ships.send(data, "ship_1", T0, calmRng, config, ITEMS)
	local ok, reason = Ships.claim(data, "ship_1", T0 + 5, config)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "not_ready")
	Testkit.expectTrue(data.warehouse.fish == nil)
end)

t:test("claiming after a long offline gap gives exactly what an on-time claim gives", function()
	local online, offline = fresh(), fresh()
	Ships.send(online, "ship_1", T0, calmRng, config, ITEMS)
	Ships.send(offline, "ship_1", T0, calmRng, config, ITEMS)
	local _, a = Ships.claim(online, "ship_1", T0 + 20, config)
	local _, b = Ships.claim(offline, "ship_1", T0 + 20 + 3 * 3600, config)
	Testkit.expectEqual(a.moved, b.moved)
	Testkit.expectEqual(online.warehouse.fish.units, offline.warehouse.fish.units)
end)

t:test("speed level L leaves cargo unchanged and divides duration by (1 + 0.1 L)", function()
	for _, level in { 0, 1, 5, 10, 40 } do
		local data = fresh()
		data.upgrades.boat.speed = level
		local _, result = Ships.send(data, "ship_1", T0, calmRng, config, ITEMS)
		Testkit.expectEqual(result.cargo, math.floor(expectedBase(1)), `cargo at L={level}`)
		Testkit.expectClose(result.duration, config.seas[1].voyageSeconds / (1 + 0.1 * level), 1e-9)
	end
end)

t:test("cargo level L multiplies cargo by 2^(L/25), exactly x2 at 25", function()
	for _, level in { 1, 10, 25, 50 } do
		local data = fresh()
		data.upgrades.boat.cargo = level
		local _, result = Ships.send(data, "ship_1", T0, calmRng, config, ITEMS)
		Testkit.expectEqual(result.cargo, math.floor(expectedBase(1) * 2 ^ (level / 25) + 1e-9), `L={level}`)
	end
end)

t:test("levels belong to the class: every boat gets them", function()
	local data = fresh()
	data.ships.ship_2 = { class = "boat", equipped = {}, crew = {} }
	data.upgrades.boat.cargo = 25
	local _, a = Ships.send(data, "ship_1", T0, calmRng, config, ITEMS)
	local _, b = Ships.send(data, "ship_2", T0, calmRng, config, ITEMS)
	Testkit.expectEqual(a.cargo, b.cargo)
	Testkit.expectEqual(a.cargo, math.floor(expectedBase(1) * 2))
end)

t:test("a board adds its cargo bonus by variant; a fleet-power item adds no cargo", function()
	local base = expectedBase(1)
	local cases = {
		{ equipped = { plank_1 = { id = "plank_pine", variant = "normal" } }, factor = 1.25 },
		{ equipped = { plank_1 = { id = "plank_pine", variant = "gold" } }, factor = 1.75 },
		{ equipped = { mast_1 = { id = "mast_spruce", variant = "rainbow" } }, factor = 1 },
	}
	for _, case in cases do
		local data = fresh()
		data.ships.ship_1.equipped = case.equipped
		local _, result = Ships.send(data, "ship_1", T0, calmRng, config, ITEMS)
		Testkit.expectEqual(result.cargo, math.floor(base * case.factor + 1e-9))
	end
end)

t:test("cargo over warehouse capacity waits on the ship until there is room", function()
	local data = fresh()
	local capacity = config.warehouse.capacityPerResource
	data.warehouse.fish = { units = capacity - 10, goldUnits = 0, rainbowUnits = 0 }
	Ships.send(data, "ship_1", T0, calmRng, config, ITEMS)
	local cargo = data.ships.ship_1.voyage.cargo
	local ok, first = Ships.claim(data, "ship_1", T0 + 20, config)
	Testkit.expectTrue(ok)
	Testkit.expectEqual(first.moved, 10)
	Testkit.expectEqual(first.remaining, cargo - 10)
	Testkit.expectEqual(Ships.state(data.ships.ship_1, T0 + 21), "Ready")
	local full, reason = Ships.claim(data, "ship_1", T0 + 21, config)
	Testkit.expectEqual(full, false)
	Testkit.expectEqual(reason, "warehouse_full")
	data.warehouse.fish.units = 0
	local ok2, second = Ships.claim(data, "ship_1", T0 + 22, config)
	Testkit.expectTrue(ok2)
	Testkit.expectEqual(second.moved, cargo - 10)
	Testkit.expectTrue(not second.firstUnload, "the event is applied on the first unload only")
	Testkit.expectEqual(Ships.state(data.ships.ship_1, T0 + 22), "Idle")
end)

t:test("golden and rainbow batches go to their own counters", function()
	for event, field in { golden_mutation = "goldUnits", rainbow_mutation = "rainbowUnits" } do
		local data = fresh()
		Ships.send(data, "ship_1", T0, calmRng, config, ITEMS, event)
		Ships.claim(data, "ship_1", T0 + 20, config)
		Testkit.expectEqual(data.warehouse.fish[field], math.floor(expectedBase(1)))
		Testkit.expectEqual(data.warehouse.fish.units, 0)
	end
end)

t:test("the departure roll advances chest pity; a forced test event does not", function()
	local data = fresh()
	Ships.send(data, "ship_1", T0, calmRng, config, ITEMS)
	Testkit.expectEqual(data.chestPity, 1)
	Ships.claim(data, "ship_1", T0 + 20, config)
	Ships.send(data, "ship_1", T0 + 20, calmRng, config, ITEMS, "silver_chest")
	Testkit.expectEqual(data.chestPity, 1)
	Testkit.expectEqual(data.ships.ship_1.voyage.event, "silver_chest")
end)

t:test("a gold board and cargo level 25 stack, and the warehouse still caps the unload", function()
	local data = fresh()
	data.seaUnlocked = 2
	data.upgrades.boat.cargo = 25
	data.ships.ship_1.equipped.plank_1 = { id = "plank_pine", variant = "gold" }
	local _, sent = Ships.send(data, "ship_1", T0, calmRng, config, ITEMS)
	Testkit.expectEqual(expectedBase(2), 63, "sea 2: r x 45 / 60")
	Testkit.expectEqual(sent.cargo, math.floor(63 * 1.75 * 2 + 1e-9), "x1.75 board times x2 level")
	Testkit.expectEqual(sent.cargo, 220)
	local ok, result = Ships.claim(data, "ship_1", Ships.readyAt(data.ships.ship_1.voyage), config)
	Testkit.expectTrue(ok)
	Testkit.expectEqual(result.moved, config.warehouse.capacityPerResource)
	Testkit.expectEqual(result.remaining, 220 - config.warehouse.capacityPerResource, "the rest waits on board")
end)

return t
