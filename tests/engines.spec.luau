-- Engines of seas 7-10 (stage 3 plan, part 5, commit 5.1): one slot from
-- sea 7's class, speed outside the masts' formula, fleet power like a sail.
local Testkit = require("./testkit")
local Budget = require("../src/shared/logic/Budget")
local Departures = require("../src/shared/logic/Departures")
local Items = require("../src/shared/logic/Items")
local ProfileSchema = require("../src/shared/logic/ProfileSchema")
local Ships = require("../src/shared/logic/Ships")
local config = require("../src/shared/data/config")
local eggs = require("../src/shared/data/eggs")
local items = require("../src/shared/data/items")

local T0 = 1_800_000_000
local t = Testkit.new("Engines")

local function shipOfTheLine()
	local data = ProfileSchema.template()
	data.seaUnlocked = 7
	data.ships.ship_1.class = "ship_of_the_line"
	return data
end

t:test("an engine slot only on the classes from sea 7: the ship of the line, the flagship and seas 9-10", function()
	for classId, def in config.shipClasses do
		local expected = if def.seaId >= 7 then 1 else nil
		Testkit.expectEqual(def.slots.engine, expected, classId)
	end
	-- Engines drop from sea 7 on, never before.
	for seaId = 2, 10 do
		local found = false
		for _, list in eggs[`egg_s{seaId}_basic`].pool do
			for _, itemId in list do
				found = found or items[itemId].kind == "engine"
			end
		end
		Testkit.expectEqual(found, seaId >= 7, `sea {seaId}`)
	end
	Testkit.expectEqual(items.engine_s7_common.name, "Паровой котёл")
	Testkit.expectEqual(items.engine_s7_rare.name, "Расписной паровой котёл")
end)

t:test(
	"a common steam boiler: +0.81% speed, power 31 250; a ship of the line's 3 600 s voyage -> 3 600 / 1.0081",
	function()
		local def = items.engine_s7_common
		Testkit.expectEqual(def.effect, "speed")
		Testkit.expectClose(def.value, 0.0081, 1e-12)
		Testkit.expectEqual(def.power, 31250)
		local data = shipOfTheLine()
		local ship = data.ships.ship_1
		local before = Ships.duration(data, ship, 7, config, items)
		Testkit.expectEqual(before, 3600)
		ship.equipped.engine_1 = { id = "engine_s7_common", variant = "normal" }
		Testkit.expectClose(Ships.duration(data, ship, 7, config, items), 3600 / 1.0081, 1e-9)
	end
)

t:test("the masts' boost multiplies sails, not the engine", function()
	local data = shipOfTheLine()
	local ship = data.ships.ship_1
	ship.equipped.engine_1 = { id = "engine_s7_common", variant = "normal" }
	ship.equipped.mast_1 = { id = "mast_s7_mythic", variant = "normal" }
	-- No sail: the mast boosts nothing, the engine alone counts.
	Testkit.expectClose(Ships.itemSpeed(ship, items, config), 0.0081, 1e-12)
	ship.equipped.sail_1 = { id = "sail_s7_common", variant = "normal" }
	local boost = items.mast_s7_mythic.value
	Testkit.expectClose(Ships.itemSpeed(ship, items, config), 0.0081 * (1 + boost) + 0.0081, 1e-12)
end)

t:test("an engine has no slot on a galleon: wrong_slot; «Надеть» puts it on the ship of the line", function()
	local data = shipOfTheLine()
	data.ships.ship_2 = { class = "galleon", equipped = {}, crew = {} }
	data.docks = 2
	Items.add(data, "engine_s7_common", "normal", 2)
	local ok, reason, invalid = Items.equip(data, "ship_2", "engine_1", "engine_s7_common", "normal", config, items, T0)
	Testkit.expectEqual(ok, false)
	Testkit.expectEqual(reason, "wrong_slot")
	Testkit.expectEqual(invalid, true)
	local shipId, slotId = Items.slotFor(data, "engine_s7_common", "normal", config, items)
	Testkit.expectEqual(shipId, "ship_1")
	Testkit.expectEqual(slotId, "engine_1")
end)

t:test("sea 7's basic egg with engines stays within the owner's check", function()
	local ratio = Budget.checkRatio(eggs.egg_s7_basic, items, config)
	Testkit.expectTrue(ratio <= 1, `sea 7's basic egg at {ratio} of the bound`)
	-- 0.863 with engines (0.892 before them), 0.755 once boarders hold an
	-- eighth of sea 7's pool and bring no income (commit 5.2), 0.671 with
	-- the seahorses (luck, no income; commit 5.3), 0.631 with the captains
	-- (small bonuses; commit 5.4), 0.539 with the mast's weight 0.65
	-- (commit 5.5, «5.5 по ответу 19»).
	Testkit.expectClose(ratio, 0.539, 1e-3)
end)

-- Commit 5.6: a ship with an engine leaves again once a claim unloads it.
local calm = {
	NextNumber = function(_self)
		return 0.5
	end,
}

-- Two ships of the line in sea 7, past 10:00, ship 1 with an engine.
local function autoFleet()
	local data = shipOfTheLine()
	data.stats.playSeconds = config.ftue.quietEvents.untilSeconds
	data.stats.voyages = 1
	data.docks = 2
	data.ships.ship_2 = { class = "ship_of_the_line", equipped = {}, crew = {} }
	data.upgrades.ship_of_the_line = { cargo = 0, speed = 0 }
	data.ships.ship_1.equipped.engine_1 = { id = "engine_s7_common", variant = "normal" }
	return data
end

-- Ships.claim, then what VoyageService does after it.
local function claimAsServer(data, shipId: string, now: number)
	local ok, result = Ships.claim(data, shipId, now, config)
	if ok then
		local sent, departed = Departures.afterClaim(data, shipId, now, calm, config, items)
		result.autoSent = if sent then departed else nil
	end
	return ok, result
end

t:test("after an unloading claim a ship with an engine sails again at once, as Ships.send would", function()
	local data = autoFleet()
	Testkit.expectTrue(Ships.hasEngine(data.ships.ship_1, items))
	Testkit.expectEqual(Ships.hasEngine(data.ships.ship_2, items), false)
	Ships.send(data, "ship_1", T0, calm, config, items)
	Ships.send(data, "ship_2", T0, calm, config, items)
	local backAt = math.max(Ships.readyAt(data.ships.ship_1.voyage), Ships.readyAt(data.ships.ship_2.voyage))
	local voyages = data.stats.voyages
	-- What the departure would be, on a copy.
	local copy = ProfileSchema.deepCopy(data)
	copy.ships.ship_1.voyage = nil
	local _, expected = Ships.send(copy, "ship_1", backAt, calm, config, items)
	local ok, result = claimAsServer(data, "ship_1", backAt)
	Testkit.expectTrue(ok)
	Testkit.expectTrue(result.autoSent ~= nil, "it left by itself")
	local voyage = data.ships.ship_1.voyage
	Testkit.expectEqual(voyage.departedAt, backAt)
	Testkit.expectEqual(voyage.cargo, expected.cargo)
	Testkit.expectClose(voyage.duration, expected.duration, 1e-9)
	Testkit.expectEqual(Ships.state(data.ships.ship_1, backAt), "AtSea")
	Testkit.expectEqual(data.stats.voyages, voyages + 1)
	-- Without an engine it waits at its dock for «Отправить».
	local _, plain = claimAsServer(data, "ship_2", backAt)
	Testkit.expectEqual(plain.autoSent, nil)
	Testkit.expectEqual(Ships.state(data.ships.ship_2, backAt), "Idle")
end)

t:test("with cargo left on board (a full warehouse) the ship with an engine waits", function()
	local data = autoFleet()
	Ships.send(data, "ship_1", T0, calm, config, items)
	local backAt = Ships.readyAt(data.ships.ship_1.voyage)
	data.warehouse.fur = { units = Ships.capacity(data.seaUnlocked, config) - 10, goldUnits = 0, rainbowUnits = 0 }
	local ok, result = claimAsServer(data, "ship_1", backAt)
	Testkit.expectTrue(ok)
	Testkit.expectTrue(result.remaining > 0)
	Testkit.expectEqual(result.autoSent, nil)
	Testkit.expectEqual(Ships.state(data.ships.ship_1, backAt), "Ready")
end)

t:test(
	"a ship with an engine standing with no voyage sails by «Отправить»; afterClaim alone sends nothing at sea",
	function()
		local data = autoFleet()
		Testkit.expectTrue(Departures.sendWithRules(data, "ship_1", T0, calm, config, items))
		Testkit.expectEqual(Ships.state(data.ships.ship_1, T0), "AtSea")
		Testkit.expectEqual(Departures.afterClaim(data, "ship_1", T0, calm, config, items), nil)
		-- The send on leave as before: Idle ships only.
		local sent = Departures.beforeRelease(data, T0, calm, config, items)
		Testkit.expectEqual(#sent, 1)
		Testkit.expectEqual(sent[1], "ship_2")
	end
)

t:test("«Забрать всё»: of the ships back, only the unloaded ones with an engine leave again", function()
	local data = autoFleet()
	data.ships.ship_2.equipped.engine_1 = { id = "engine_s7_common", variant = "gold" }
	data.docks = 3
	data.ships.ship_3 = { class = "ship_of_the_line", equipped = {}, crew = {} }
	for _, shipId in { "ship_1", "ship_2", "ship_3" } do
		Ships.send(data, shipId, T0, calm, config, items)
	end
	local backAt = T0 + 3 * 3600
	-- Room for two cargoes: the third claim leaves some on board.
	local cargo = data.ships.ship_1.voyage.cargo
	data.warehouse.fur =
		{ units = Ships.capacity(data.seaUnlocked, config) - 2 * cargo - 5, goldUnits = 0, rainbowUnits = 0 }
	for _, shipId in { "ship_3", "ship_1", "ship_2" } do
		claimAsServer(data, shipId, backAt)
	end
	Testkit.expectEqual(Ships.state(data.ships.ship_3, backAt), "Idle", "no engine")
	Testkit.expectEqual(Ships.state(data.ships.ship_1, backAt), "AtSea", "engine, unloaded")
	Testkit.expectEqual(Ships.state(data.ships.ship_2, backAt), "Ready", "engine, cargo left on board")
end)

t:test(
	"autosend: a Studio test event goes on; an engine taken off at the dock; the second claim of a partial one",
	function()
		-- The Studio-only forced event reaches the engine's departure too.
		local data = autoFleet()
		Ships.send(data, "ship_1", T0, calm, config, items)
		local backAt = Ships.readyAt(data.ships.ship_1.voyage)
		Ships.claim(data, "ship_1", backAt, config)
		Testkit.expectTrue(Departures.afterClaim(data, "ship_1", backAt, calm, config, items, "silver_chest"))
		Testkit.expectEqual(data.ships.ship_1.voyage.event, "silver_chest")
		-- The engine taken off while the ship is back with its cargo (commit
		-- 5.6a): after the claim it waits for «Отправить».
		local off = autoFleet()
		Ships.send(off, "ship_1", T0, calm, config, items)
		local offBack = Ships.readyAt(off.ships.ship_1.voyage)
		Testkit.expectTrue(Items.unequip(off, "ship_1", "engine_1", config, offBack))
		local _, claimed = claimAsServer(off, "ship_1", offBack)
		Testkit.expectEqual(claimed.autoSent, nil)
		Testkit.expectEqual(Ships.state(off.ships.ship_1, offBack), "Idle")
		-- A partial claim, a sale, the second claim unloads the rest -- then
		-- the ship leaves by itself.
		local partial = autoFleet()
		Ships.send(partial, "ship_1", T0, calm, config, items)
		local partialBack = Ships.readyAt(partial.ships.ship_1.voyage)
		partial.warehouse.fur =
			{ units = Ships.capacity(partial.seaUnlocked, config) - 10, goldUnits = 0, rainbowUnits = 0 }
		local _, first = claimAsServer(partial, "ship_1", partialBack)
		Testkit.expectTrue(first.remaining > 0 and first.autoSent == nil)
		partial.warehouse.fur.units = 0
		local _, second = claimAsServer(partial, "ship_1", partialBack + 5)
		Testkit.expectEqual(second.firstUnload, false)
		Testkit.expectEqual(second.remaining, 0)
		Testkit.expectTrue(second.autoSent ~= nil)
		Testkit.expectEqual(partial.ships.ship_1.voyage.departedAt, partialBack + 5)
	end
)

t:test("random claims and sends with engines keep the cargo (the full play: property.spec, sim 10)", function()
	math.randomseed(56)
	for _ = 1, 40 do
		local data = autoFleet()
		if math.random() < 0.5 then
			data.ships.ship_2.equipped.engine_1 = { id = "engine_s7_common", variant = "normal" }
		end
		local now = T0
		local carried, unloaded = 0, 0
		for _ = 1, 120 do
			now += math.random(0, 1200)
			local shipId = if math.random() < 0.5 then "ship_1" else "ship_2"
			local roll = math.random()
			if roll < 0.4 then
				local before = data.ships[shipId].voyage
				if Departures.sendWithRules(data, shipId, now, calm, config, items) then
					carried += data.ships[shipId].voyage.cargo
				end
				Testkit.expectTrue(
					before == nil or data.ships[shipId].voyage == before,
					"a send never replaces a voyage"
				)
			elseif roll < 0.8 then
				local ok, result = claimAsServer(data, shipId, now)
				if ok then
					unloaded += result.moved
					if result.autoSent ~= nil then
						carried += result.autoSent.cargo
						Testkit.expectTrue(Ships.hasEngine(data.ships[shipId], items), "only an engine sends itself")
					elseif Ships.hasEngine(data.ships[shipId], items) then
						Testkit.expectTrue(result.remaining > 0, "an unloaded engine ship never stays")
					end
				end
			else
				local entry = data.warehouse.fur
				if entry ~= nil then
					entry.units, entry.goldUnits, entry.rainbowUnits = 0, 0, 0
				end
			end
		end
		local onBoard = 0
		for _, ship in data.ships do
			onBoard += if ship.voyage then ship.voyage.cargo else 0
		end
		Testkit.expectEqual(carried, unloaded + onBoard, "every unit carried is unloaded or still on board")
		Testkit.expectTrue(data.coins >= 0 and data.coins % 1 == 0, "whole, non-negative coins")
	end
end)

return t
