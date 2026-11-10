-- Shipyard purchases, no Roblox API: goods (boards), cargo/speed levels and
-- rebuilding a ship into a new class.
-- Returns (true, result) or (false, reason, invalid); `invalid` marks a
-- foreign or unavailable request (strike), a plain refusal does not.
--
-- Boards (SPEC_SYSTEMS §9): need an empty hull slot AND
-- shipyard.boardsBought below the fleet's hull slot count. The second
-- check doesn't depend on slot state, so no future "unequip" or "sell"
-- can reopen a buy -> remove -> buy loop toward a rainbow x20 board.
-- A bought board goes straight into the first empty hull slot.
--
-- Levels (GAME_DESIGN §13): belong to the ship's class and apply to all
-- its ships; price CostCurve.upgradePrice at the furthest open sea. Locked
-- until cfg.ftue.upgradesUnlockSea is open.
--
-- Classes (stage 3 plan, part 1, decision 4): only the class of the
-- furthest open sea is sold (Shipyard_Buy(classId)); the server rebuilds
-- the first ship in dock order whose class is below it and that stands
-- at its dock (not at sea: Idle, or back with its cargo; commit 5.6a). Items stay in their slots (a class has every slot of the
-- classes before it); the new class has its own levels.

local CostCurve = require("./CostCurve")
local Ships = require("./Ships")
local Slots = require("./Slots")

local Shipyard = {}

local HULL = "plank"

local shipOrder = Slots.shipOrder
Shipyard.shipOrder = shipOrder

-- First (shipId, slotId) with an empty hull slot, in dock order.
function Shipyard.emptyHull(data, cfg): (string?, string?)
	for _, shipId in shipOrder(data.ships) do
		local ship = data.ships[shipId]
		for _, slotId in Slots.ids(ship.class, cfg) do
			if Slots.kindOf(ship.class, slotId, cfg) == HULL and ship.equipped[slotId] == nil then
				return shipId, slotId
			end
		end
	end
	return nil, nil
end

-- Why a board can't be bought right now, or nil if it can.
function Shipyard.boardBlocker(data, cfg): string?
	if data.shipyard.boardsBought >= Slots.fleetCount(data, HULL, cfg) then
		return "board_limit"
	end
	if Shipyard.emptyHull(data, cfg) == nil then
		return "no_empty_hull"
	end
	return nil
end

local function markCatalog(data, itemId: string, variant: string)
	local entry = data.catalog[itemId]
	if entry == nil then
		entry = { normal = false, gold = false, rainbow = false }
		data.catalog[itemId] = entry
	end
	entry[variant] = true
end
Shipyard.markCatalog = markCatalog

function Shipyard.buyGoods(data, goodsId: string, cfg, itemDefs): (boolean, any, boolean?)
	local goods = cfg.shipyard.goods[goodsId]
	if goods == nil then
		return false, "unknown_goods", true
	end
	local def = itemDefs[goods.itemId]
	assert(def ~= nil, `shipyard goods {goodsId} points at unknown item {goods.itemId}`)
	assert(def.kind == HULL, "only boards are sold at the shipyard in stage 2")
	local blocker = Shipyard.boardBlocker(data, cfg)
	if blocker ~= nil then
		return false, blocker
	end
	if data.coins < goods.price then
		return false, "not_enough_coins"
	end
	local shipId, slotId = Shipyard.emptyHull(data, cfg)
	data.coins -= goods.price
	data.shipyard.boardsBought += 1
	data.ships[shipId :: string].equipped[slotId :: string] = { id = goods.itemId, variant = "normal" }
	markCatalog(data, goods.itemId, "normal")
	return true, { shipId = shipId, slotId = slotId, itemId = goods.itemId, price = goods.price }
end

export type RebuildOffer = {
	classId: string,
	price: number,
	shipId: string,
	-- "ship_at_sea": every ship that could be rebuilt is at sea (a ship back
	-- with cargo on board stands at its dock, commit 5.6a);
	-- "not_enough_coins"; nil: it can be bought now.
	blocker: string?,
}

-- What the shipyard offers to rebuild now, or nil when nothing is on sale
-- (seas 1-2, a `future` class, or every ship is of that class already).
-- Shared by the server (Shipyard.rebuild) and the "Верфь" window. A ship
-- stands at its dock when it is not at sea (Ships.atDock: Idle, or back
-- with its cargo -- the claim takes the voyage's own sea and cargo, the
-- next departure goes with the new class; commit 5.6a).
function Shipyard.rebuildOffer(data, cfg, now: number): RebuildOffer?
	assert(type(now) == "number", "Shipyard.rebuildOffer needs now")
	local classId = Ships.classForSea(data.seaUnlocked, cfg)
	local def = cfg.shipClasses[classId]
	if def.price == nil or def.future then
		return nil
	end
	local away = nil
	for _, shipId in shipOrder(data.ships) do
		local ship = data.ships[shipId]
		if cfg.shipClasses[ship.class].seaId < def.seaId then
			if Ships.atDock(ship, now) then
				local blocker = if data.coins < def.price then "not_enough_coins" else nil
				return { classId = classId, price = def.price, shipId = shipId, blocker = blocker }
			end
			away = away or shipId
		end
	end
	if away == nil then
		return nil
	end
	return { classId = classId, price = def.price, shipId = away, blocker = "ship_at_sea" }
end

-- Coins a minute of the offered ship now and after the rebuild, at the
-- empty-market price of each sea's resource (stage 3 plan, part 1,
-- decision 4): the client does not know the server's shared markets, and
-- the old sea's market is the saturated one, so "was" is the generous side.
-- The rebuilt ship sails to its new class's sea with that class's levels.
function Shipyard.rebuildIncome(data, offer: RebuildOffer, cfg, itemDefs): (number, number)
	local ship = data.ships[offer.shipId]
	local function emptyMarket(seaId: number): number
		return cfg.seas[seaId].baseValue
	end
	local before = Ships.incomePerMinute(data, ship, cfg, itemDefs, emptyMarket)
	local rebuilt = { class = offer.classId, equipped = ship.equipped, crew = ship.crew }
	local after = Ships.incomePerMinute(data, rebuilt, cfg, itemDefs, emptyMarket)
	return before, after
end

-- Shipyard_Buy(classId). A class no honest client offers (unknown, the
-- boat, `future`, beyond the furthest sea, any class in seas 1-2) is a
-- strike; a class of an earlier sea is a stale window after a gate.
function Shipyard.rebuild(data, classId: string, cfg, now: number): (boolean, any, boolean?)
	assert(type(now) == "number", "Shipyard.rebuild needs now")
	local def = cfg.shipClasses[classId]
	local current = Ships.classForSea(data.seaUnlocked, cfg)
	local currentDef = cfg.shipClasses[current]
	if def == nil or def.price == nil or def.future or def.seaId > currentDef.seaId or currentDef.price == nil then
		return false, "no_class_for_sea", true
	end
	if classId ~= current then
		return false, "class_outdated"
	end
	local offer = Shipyard.rebuildOffer(data, cfg, now)
	if offer == nil then
		return false, "already_class"
	end
	if offer.blocker ~= nil then
		return false, offer.blocker
	end
	local ship = data.ships[offer.shipId]
	local from = ship.class
	data.coins -= offer.price
	ship.class = classId
	return true, { shipId = offer.shipId, from = from, classId = classId, price = offer.price }
end

function Shipyard.upgradesUnlocked(data, cfg): boolean
	return data.seaUnlocked >= cfg.ftue.upgradesUnlockSea
end

function Shipyard.upgradePrice(data, class: string, track: string, cfg): number
	local level = (data.upgrades[class] or { cargo = 0, speed = 0 })[track]
	return CostCurve.upgradePrice(level, data.seaUnlocked, cfg.costCurve)
end

function Shipyard.upgrade(data, shipId: string, track: string, cfg): (boolean, any, boolean?)
	local ship = data.ships[shipId]
	if ship == nil then
		return false, "no_ship", true
	end
	if track ~= "cargo" and track ~= "speed" then
		return false, "bad_track", true
	end
	if not Shipyard.upgradesUnlocked(data, cfg) then
		return false, "upgrades_locked", true
	end
	local levels = data.upgrades[ship.class]
	if levels == nil then
		levels = { cargo = 0, speed = 0 }
		data.upgrades[ship.class] = levels
	end
	local price = Shipyard.upgradePrice(data, ship.class, track, cfg)
	if data.coins < price then
		return false, "not_enough_coins"
	end
	data.coins -= price
	levels[track] += 1
	return true, { class = ship.class, track = track, level = levels[track], price = price }
end

return Shipyard
