local Testkit = require("./testkit")
local Ships = require("../src/shared/logic/Ships")
local VoyageEvents = require("../src/shared/logic/VoyageEvents")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local Warehouse = require("../src/shared/logic/Warehouse")
local Gates = require("../src/shared/logic/Gates")
local Shipyard = require("../src/shared/logic/Shipyard")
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
	plank_pine = { id = "plank_pine", effect = "cargo", value = 0.25, power = 0 },
	mast_spruce = { id = "mast_spruce", power = 5 },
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
	local capacity = Ships.capacity(data.seaUnlocked, config)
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
	-- 100 units of room left in sea 2's warehouse.
	local capacity = Ships.capacity(2, config)
	data.warehouse.banana = { units = capacity - 100, goldUnits = 0, rainbowUnits = 0 }
	local ok, result = Ships.claim(data, "ship_1", Ships.readyAt(data.ships.ship_1.voyage), config)
	Testkit.expectTrue(ok)
	Testkit.expectEqual(result.moved, 100)
	Testkit.expectEqual(result.remaining, 120, "the rest waits on board")
end)

local AWAY = config.returnScreen.minAwaySeconds

-- Two boats back from sea 2 with 150 bananas each, the player away since T0.
local function backFromAway()
	local data = fresh()
	data.docks = 2
	data.ships.ship_2 = { class = "boat", equipped = {}, crew = {} }
	data.ships.ship_1.voyage = { seaId = 2, departedAt = T0, duration = 45, cargo = 150, event = "wooden_chest" }
	data.ships.ship_2.voyage = { seaId = 2, departedAt = T0, duration = 45, cargo = 150, event = "nothing" }
	data.stats.lastLeftAt = T0
	return data
end

t:test("awaySummary: nothing without a ready voyage, after a short absence, or with no leave time", function()
	local data = backFromAway()
	Testkit.expectEqual(Ships.awaySummary(data, T0 + AWAY - 1, config), nil, "away less than the threshold")
	data.stats.lastLeftAt = 0
	Testkit.expectEqual(Ships.awaySummary(data, T0 + AWAY * 10, config), nil, "lastLeftAt 0: never left")
	local idle = fresh()
	idle.stats.lastLeftAt = T0
	Testkit.expectEqual(Ships.awaySummary(idle, T0 + AWAY * 10, config), nil, "no ready voyage")
end)

t:test("awaySummary: chests last; 150 + 150 bananas split over a 200 warehouse exactly as claiming does", function()
	local data = backFromAway()
	local now = T0 + AWAY
	local summary = Ships.awaySummary(data, now, config)
	assert(summary ~= nil, "a summary")
	Testkit.expectEqual(#summary.voyages, 2)
	Testkit.expectEqual(summary.total, 300)
	Testkit.expectEqual(summary.voyages[1].shipId, "ship_2", "the plain voyage first")
	Testkit.expectEqual(summary.voyages[1].toWarehouse, 150)
	Testkit.expectEqual(summary.voyages[2].shipId, "ship_1", "the chest last")
	Testkit.expectEqual(summary.voyages[2].event, "wooden_chest")
	Testkit.expectEqual(summary.voyages[2].toWarehouse, 50)
	Testkit.expectEqual(summary.voyages[2].onBoard, 100)
	Testkit.expectEqual(summary.voyages[2].resourceId, "banana")
	Testkit.expectEqual(data.ships.ship_1.voyage.cargo, 150, "the profile itself is untouched")
	local _, first = Ships.claim(data, "ship_2", now, config)
	local _, second = Ships.claim(data, "ship_1", now, config)
	Testkit.expectEqual(first.moved, summary.voyages[1].toWarehouse)
	Testkit.expectEqual(second.moved, summary.voyages[2].toWarehouse)
	Testkit.expectEqual(second.remaining, summary.voyages[2].onBoard)
end)

t:test("awaySummary promises no chest for a voyage that already started unloading", function()
	local data = backFromAway()
	data.ships.ship_2.voyage = nil
	data.ships.ship_1.voyage.unloadStarted = true
	local summary = Ships.awaySummary(data, T0 + AWAY, config)
	assert(summary ~= nil, "a summary")
	Testkit.expectEqual(VoyageEvents.hintFor(summary.voyages[1].event), nil, "its chest came with the first unload")
end)

t:test("awaySummary orders plain voyages, then batches, then chests", function()
	local data = backFromAway()
	data.docks = 3
	data.ships.ship_3 = { class = "boat", equipped = {}, crew = {} }
	data.ships.ship_3.voyage = { seaId = 2, departedAt = T0, duration = 45, cargo = 20, event = "golden_mutation" }
	local summary = Ships.awaySummary(data, T0 + AWAY, config)
	assert(summary ~= nil, "a summary")
	Testkit.expectEqual(summary.voyages[1].event, "nothing")
	Testkit.expectEqual(summary.voyages[2].event, "golden_mutation")
	Testkit.expectEqual(summary.voyages[3].event, "wooden_chest")
end)

-- Ship classes (stage 3 plan, part 1). Expectations go through the
-- config's k, so calibrating k does not break them.
local R = config.economy.shipUnitsPerMinute
local OLDER = config.economy.olderClassFactor

local function k(classId: string): number
	return config.shipClasses[classId].cargoFactor
end

local function sendAs(classId: string, seaId: number, cfg: any?)
	local data = fresh()
	data.seaUnlocked = seaId
	data.ships.ship_1.class = classId
	local _, result = Ships.send(data, "ship_1", T0, calmRng, cfg or config, ITEMS)
	return result
end

-- Cargo of a class sent to `seaId` even past its own sea: no voyage does
-- that in stage 3 (a ship sails to its class's sea), but stage 4's sea
-- choice will, and the rule is set now (owner, stage 3 plan).
local function cargoAs(classId: string, seaId: number, cfg: any?): number
	local data = fresh()
	data.seaUnlocked = seaId
	data.ships.ship_1.class = classId
	return Ships.cargoUnits(data, data.ships.ship_1, seaId, cfg or config, ITEMS)
end

t:test("classForSea: the boat for seas 1-2, then one class per sea", function()
	local expected = {
		"boat",
		"boat",
		"sloop",
		"brig",
		"frigate",
		"galleon",
		"ship_of_the_line",
		"flagship",
		"future_9",
		"future_10",
	}
	for seaId, classId in expected do
		Testkit.expectEqual(Ships.classForSea(seaId, config), classId, `sea {seaId}`)
	end
end)

t:test("the boat carries what it did before classes in seas 1 and 2 (28 and 63)", function()
	Testkit.expectEqual(sendAs("boat", 1).cargo, 28)
	Testkit.expectEqual(sendAs("boat", 2).cargo, 63)
	Testkit.expectEqual(k("boat"), 1)
end)

t:test("a class gives r x k per minute in its own sea", function()
	local sloop = sendAs("sloop", 3)
	Testkit.expectEqual(sloop.cargo, math.floor(R * k("sloop") * 2 + 1e-9))
	Testkit.expectEqual(sloop.duration, 120)
	local flagship = sendAs("flagship", 8)
	Testkit.expectEqual(flagship.cargo, math.floor(R * k("flagship") * 60 + 1e-9))
end)

t:test("beyond its own sea a class carries olderClassFactor as much per minute for each sea", function()
	Testkit.expectEqual(cargoAs("boat", 3), math.floor(R * 2 * OLDER + 1e-9), "boat in sea 3")
	Testkit.expectEqual(cargoAs("brig", 5), math.floor(R * k("brig") * 12 * OLDER + 1e-9), "brig in sea 5")
	Testkit.expectEqual(cargoAs("sloop", 5), math.floor(R * k("sloop") * 12 * OLDER ^ 2 + 1e-9), "two seas")
	-- Past the 60-minute voyage ceiling the rule is the same.
	Testkit.expectEqual(
		cargoAs("ship_of_the_line", 8),
		math.floor(R * k("ship_of_the_line") * 60 * OLDER + 1e-9),
		"line in sea 8"
	)
end)

t:test("k multiplies a class's cargo", function()
	local cfg = table.clone(config)
	cfg.shipClasses = table.clone(config.shipClasses)
	cfg.shipClasses.sloop = table.clone(config.shipClasses.sloop)
	cfg.shipClasses.sloop.cargoFactor = 1.5
	Testkit.expectEqual(sendAs("sloop", 3, cfg).cargo, math.floor(R * 1.5 * 2 + 1e-9))
	Testkit.expectEqual(cargoAs("sloop", 4, cfg), math.floor(R * 1.5 * 5 * OLDER + 1e-9))
end)

t:test("olderClassFactor is 0.2 (owner): it shrinks only the seas past a class's own", function()
	Testkit.expectEqual(OLDER, 0.2)
	Testkit.expectEqual(cargoAs("boat", 2), 63, "the boat's own seas keep the first ten minutes")
	Testkit.expectEqual(cargoAs("boat", 3), 33, "floor(84 x 2 x 0.2)")
	Testkit.expectEqual(cargoAs("boat", 4), 16, "two seas past its own: floor(84 x 5 x 0.2^2)")
	Testkit.expectEqual(cargoAs("sloop", 3), math.floor(R * k("sloop") * 2 + 1e-9))
end)

-- Route (owner, stage 3 plan, part 1, decision 2): a ship sails to its
-- class's sea, or the furthest open sea if that is nearer.
t:test("the boat sails to sea 1 before gate 2 and to sea 2 after gates 2, 3 and 4", function()
	local expected = { [1] = { 1, 28 }, [2] = { 2, 63 }, [3] = { 2, 63 }, [4] = { 2, 63 } }
	for seaUnlocked, want in expected do
		local sent = sendAs("boat", seaUnlocked)
		Testkit.expectEqual(sent.seaId, want[1], `route with sea {seaUnlocked} open`)
		Testkit.expectEqual(sent.cargo, want[2], `cargo with sea {seaUnlocked} open`)
	end
end)

t:test("a sloop sails to sea 3, and stays there after gate 4", function()
	for _, seaUnlocked in { 3, 4 } do
		local sent = sendAs("sloop", seaUnlocked)
		Testkit.expectEqual(sent.seaId, 3)
		Testkit.expectEqual(sent.cargo, math.floor(R * k("sloop") * 2 + 1e-9))
	end
end)

t:test("through the game's calls: gate 3, a rebuild into a sloop, then the sloop sails to 3 and boat 2 to 2", function()
	local data = fresh()
	data.seaUnlocked = 2
	data.docks = 2
	data.ships.ship_2 = { class = ProfileSchema.FIRST_SHIP_CLASS, equipped = {}, crew = {} }
	data.coins = config.seas[3].gateCostToEnter + config.shipClasses.sloop.price
	Testkit.expectTrue((Gates.unlock(data, 3, config)), "gate 3")
	Testkit.expectTrue((Shipyard.rebuild(data, "sloop", config, T0)), "rebuild")
	Testkit.expectEqual(data.ships.ship_1.class, "sloop")
	local _, sloop = Ships.send(data, "ship_1", T0, calmRng, config, ITEMS)
	local _, boat = Ships.send(data, "ship_2", T0, calmRng, config, ITEMS)
	Testkit.expectEqual(sloop.seaId, 3)
	Testkit.expectEqual(sloop.cargo, math.floor(R * k("sloop") * 2 + 1e-9))
	Testkit.expectEqual(boat.seaId, 2)
	Testkit.expectEqual(boat.cargo, 63)
end)

t:test("a ship at sea when a gate opens comes back from the sea it left for", function()
	local data = fresh()
	data.seaUnlocked = 1
	Ships.send(data, "ship_1", T0, calmRng, config, ITEMS)
	data.seaUnlocked = 2
	Testkit.expectEqual(data.ships.ship_1.voyage.seaId, 1)
	Ships.claim(data, "ship_1", Ships.readyAt(data.ships.ship_1.voyage), config)
	Testkit.expectEqual(data.warehouse.fish.units, 28)
end)

t:test("incomePerMinute: a boat in sea 2 at price 5 makes 63 / 45 x 60 x 5 = 420", function()
	local data = fresh()
	data.seaUnlocked = 2
	local income = Ships.incomePerMinute(data, data.ships.ship_1, config, ITEMS, function(seaId)
		return if seaId == 2 then 5 else 0
	end)
	Testkit.expectClose(income, 420, 1e-9)
end)

t:test("gate 2 ends the fish boost's income without a drop: 84 x 4.17 -> 420 (owner's invariant)", function()
	local data = fresh()
	-- Empty markets: fish 1, bananas 5, times the sale multiplier.
	local function price(seaId: number): number
		return config.seas[seaId].baseValue * Warehouse.saleMultiplier(data, seaId, T0, config)
	end
	local fish = Ships.fleetIncomePerMinute(data, config, ITEMS, price)
	Testkit.expectClose(fish, 84 * config.ftue.boost, 1e-9)
	Testkit.expectClose(fish, 350.28, 1e-9)
	data.seaUnlocked = 2
	local bananas = Ships.fleetIncomePerMinute(data, config, ITEMS, price)
	Testkit.expectClose(bananas, 420, 1e-9)
	Testkit.expectTrue(bananas >= fish, "income after gate 2 is not below the boosted fish")
	data.flags.ftueBoostEnded = true
	Testkit.expectClose(Ships.fleetIncomePerMinute(data, config, ITEMS, price), 420, 1e-9)
end)

t:test("the fleet's income does not change when gate 3 opens (owner's invariant)", function()
	local data = fresh()
	data.seaUnlocked = 2
	data.ships.ship_2 = { class = ProfileSchema.FIRST_SHIP_CLASS, equipped = {}, crew = {} }
	local function price(seaId: number): number
		return config.seas[seaId].baseValue
	end
	local before = Ships.fleetIncomePerMinute(data, config, ITEMS, price)
	data.seaUnlocked = 3
	Testkit.expectClose(Ships.fleetIncomePerMinute(data, config, ITEMS, price), before, 1e-9)
	Testkit.expectClose(before, 2 * 420, 1e-9)
end)

t:test(
	"warehouse capacity by the furthest sea (owner's answer 8): the table, never shrinking, sea 10 as sea 9",
	function()
		local bySea = config.warehouse.capacityBySea
		Testkit.expectEqual(#bySea, #config.seas)
		Testkit.expectEqual(Ships.capacity(1, config), 200)
		-- Re-derived with the market event in the reference (stage 4 plan, M2).
		Testkit.expectEqual(Ships.capacity(2, config), 480)
		Testkit.expectEqual(Ships.capacity(3, config), 1500)
		Testkit.expectEqual(Ships.capacity(7, config), 110000)
		for seaId = 2, #bySea do
			Testkit.expectTrue(
				Ships.capacity(seaId, config) >= Ships.capacity(seaId - 1, config),
				`sea {seaId} shrinks`
			)
		end
		Testkit.expectEqual(Ships.capacity(10, config), Ships.capacity(9, config))
		-- Out of the table: its ends.
		Testkit.expectEqual(Ships.capacity(0, config), 200)
		Testkit.expectEqual(Ships.capacity(99, config), bySea[#bySea])
	end
)

t:test("the warehouse grows at the gate: a full one takes the cargo once gate 3 is bought", function()
	local data = fresh()
	data.coins = 1e7
	data.seaUnlocked = 2
	Ships.send(data, "ship_1", T0, calmRng, config, ITEMS)
	local voyage = data.ships.ship_1.voyage
	local resourceId = config.seas[voyage.seaId].resourceId
	data.warehouse[resourceId] = { units = Ships.capacity(2, config), goldUnits = 0, rainbowUnits = 0 }
	local at = Ships.readyAt(voyage)
	local cargo = voyage.cargo
	local full, reason, invalid = Ships.claim(data, "ship_1", at, config)
	Testkit.expectEqual(full, false)
	Testkit.expectEqual(reason, "warehouse_full")
	Testkit.expectEqual(invalid, nil, "a full warehouse is no strike")
	Testkit.expectTrue((Gates.unlock(data, 3, config)))
	local ok, result = Ships.claim(data, "ship_1", at + 1, config)
	Testkit.expectTrue(ok)
	Testkit.expectEqual(result.moved, cargo)
	Testkit.expectEqual(result.remaining, 0)
	Testkit.expectEqual(Ships.warehouseTotal(data.warehouse[resourceId]), Ships.capacity(2, config) + cargo)
end)

t:test("cargo of sea 3 fills a sea-3 warehouse up to its own capacity", function()
	local data = fresh()
	data.seaUnlocked = 3
	data.ships.ship_1.class = "sloop"
	data.upgrades.sloop = { cargo = 75, speed = 0 }
	local _, sent = Ships.send(data, "ship_1", T0, calmRng, config, ITEMS)
	local capacity = Ships.capacity(3, config)
	-- 200 units of room left: the rest of a level-75 voyage waits.
	data.warehouse.pearl = { units = capacity - 200, goldUnits = 0, rainbowUnits = 0 }
	Testkit.expectTrue(sent.cargo > 200, "level 75 (x8) carries more than the room")
	local _, result = Ships.claim(data, "ship_1", Ships.readyAt(data.ships.ship_1.voyage), config)
	Testkit.expectEqual(result.moved, 200)
	Testkit.expectEqual(result.remaining, sent.cargo - 200)
end)

-- Two numbers per item (stage 3 plan, part 2, decision 1).
local TWO = {
	plank_pine = { id = "plank_pine", kind = "plank", effect = "cargo", value = 0.25, power = 0 },
	crew_test = { id = "crew_test", kind = "crew", role = "sailor", effect = "cargo", value = 0.1, power = 5 },
}

t:test("a gold board in sea 2 carries floor(63 x 1.75) = 110", function()
	local data = fresh()
	data.seaUnlocked = 2
	data.ships.ship_1.equipped.plank_1 = { id = "plank_pine", variant = "gold" }
	local _, sent = Ships.send(data, "ship_1", T0, calmRng, config, TWO)
	Testkit.expectEqual(sent.cargo, 110)
end)

t:test("an item with power and a cargo effect: fleet power +5 and +10% cargo; a board's power is 0", function()
	local Items = require("../src/shared/logic/Items")
	local data = fresh()
	data.ships.ship_1.equipped.crew_1 = { id = "crew_test", variant = "normal" }
	Testkit.expectEqual(Items.fleetPower(data, TWO, config), 5)
	Testkit.expectClose(Ships.cargoBonus(data.ships.ship_1, TWO, config), 0.1, 1e-12)
	data.ships.ship_1.equipped.plank_1 = { id = "plank_pine", variant = "normal" }
	Testkit.expectEqual(Items.fleetPower(data, TWO, config), 5, "the board adds no fleet power")
	Testkit.expectClose(Ships.cargoBonus(data.ships.ship_1, TWO, config), 0.35, 1e-12, "1 + 0.25 + 0.1")
	data.ships.ship_1.equipped.crew_1 = { id = "crew_test", variant = "gold" }
	Testkit.expectEqual(Items.fleetPower(data, TWO, config), 15, "tiers multiply power")
	Testkit.expectClose(Ships.cargoBonus(data.ships.ship_1, TWO, config), 0.55, 1e-12, "and value")
	local _, sent = Ships.send(data, "ship_1", T0, calmRng, config, TWO)
	Testkit.expectEqual(sent.cargo, math.floor(28 * 1.55 + 1e-9))
end)

-- Speed from items (stage 3 plan, part 2, commit 2a).
local FAST = {
	sail_test = { id = "sail_test", kind = "sail", effect = "sailSpeed", value = 0.5, power = 1 },
	mast_test = { id = "mast_test", kind = "mast", effect = "sailBoost", value = 0.2, power = 1 },
	crew_nav = { id = "crew_nav", kind = "crew", role = "navigator", effect = "speed", value = 0.1, power = 1 },
	-- The game's own sea-1 sail, which has no effect.
	sail_burlap = require("../src/shared/data/items").sail_burlap,
	plank_pine = { id = "plank_pine", kind = "plank", effect = "cargo", value = 0.25, power = 0 },
}

local function boatInSea2(equipped)
	local data = fresh()
	data.seaUnlocked = 2
	data.upgrades.boat = { cargo = 0, speed = 10 }
	data.ships.ship_1.equipped = equipped
	return data
end

t:test("sail, mast and navigator: 45 s at L 10 with 0.5 / 0.2 / 0.1 takes 45 / 2 / 1.7 s", function()
	local data = boatInSea2({
		sail_1 = { id = "sail_test", variant = "normal" },
		mast_1 = { id = "mast_test", variant = "normal" },
		crew_1 = { id = "crew_nav", variant = "normal" },
	})
	Testkit.expectClose(Ships.duration(data, data.ships.ship_1, 2, config, FAST), 45 / 2 / 1.7, 1e-9)
	local _, sent = Ships.send(data, "ship_1", T0, calmRng, config, FAST)
	Testkit.expectClose(sent.duration, 45 / 2 / 1.7, 1e-9, "the voyage keeps it")
	Testkit.expectEqual(sent.cargo, 63, "speed items leave cargo alone")
end)

t:test("a board and a sail: +25% cargo and +50% speed, neither touches the other", function()
	local data = boatInSea2({
		plank_1 = { id = "plank_pine", variant = "normal" },
		sail_1 = { id = "sail_test", variant = "normal" },
	})
	Testkit.expectClose(Ships.duration(data, data.ships.ship_1, 2, config, FAST), 45 / 2 / 1.5, 1e-9)
	Testkit.expectEqual(Ships.cargoUnits(data, data.ships.ship_1, 2, config, FAST), 78, "floor(63 x 1.25)")
end)

t:test("a mast does nothing without sail speed: no sail, or sea 1's sail without an effect", function()
	local alone = boatInSea2({ mast_1 = { id = "mast_test", variant = "normal" } })
	Testkit.expectClose(Ships.duration(alone, alone.ships.ship_1, 2, config, FAST), 45 / 2, 1e-9)
	local burlap = boatInSea2({
		mast_1 = { id = "mast_test", variant = "normal" },
		sail_1 = { id = "sail_burlap", variant = "normal" },
	})
	Testkit.expectClose(Ships.duration(burlap, burlap.ships.ship_1, 2, config, FAST), 45 / 2, 1e-9)
end)

t:test("merge tiers multiply speed values: a gold sail is +150%", function()
	local data = boatInSea2({ sail_1 = { id = "sail_test", variant = "gold" } })
	Testkit.expectClose(Ships.duration(data, data.ships.ship_1, 2, config, FAST), 45 / 2 / 2.5, 1e-9)
end)

t:test("random item sets and levels: a voyage is never 0 and never longer than without items", function()
	math.randomseed(20261108)
	local variants = { "normal", "gold", "rainbow" }
	for _ = 1, 500 do
		local defs = {
			sail_r = {
				id = "sail_r",
				kind = "sail",
				effect = "sailSpeed",
				value = math.random() * 2 + 1e-6,
				power = 1,
			},
			mast_r = {
				id = "mast_r",
				kind = "mast",
				effect = "sailBoost",
				value = math.random() * 2 + 1e-6,
				power = 1,
			},
			crew_r = {
				id = "crew_r",
				kind = "crew",
				role = "navigator",
				effect = "speed",
				value = math.random() + 1e-6,
				power = 1,
			},
		}
		local data = fresh()
		data.seaUnlocked = math.random(1, 10)
		data.upgrades.boat = { cargo = 0, speed = math.random(0, 200) }
		local equipped = {}
		for slot, id in { sail_1 = "sail_r", mast_1 = "mast_r", crew_1 = "crew_r" } do
			if math.random() < 0.7 then
				equipped[slot] = { id = id, variant = variants[math.random(1, 3)] }
			end
		end
		data.ships.ship_1.equipped = equipped
		local ship = data.ships.ship_1
		local with = Ships.duration(data, ship, data.seaUnlocked, config, defs)
		local without = Ships.duration(data, ship, data.seaUnlocked, config, {})
		Testkit.expectTrue(with > 0 and with <= without + 1e-9, `duration {with} vs {without}`)
	end
end)

return t
