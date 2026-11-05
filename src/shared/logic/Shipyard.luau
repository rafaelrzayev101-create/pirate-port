-- Shipyard purchases, no Roblox API: goods (boards) and cargo/speed levels.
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

local CostCurve = require("./CostCurve")
local Slots = require("./Slots")

local Shipyard = {}

local HULL = "plank"

local function shipOrder(ships): { string }
	local ids = {}
	for shipId in ships do
		table.insert(ids, shipId)
	end
	table.sort(ids, function(a, b)
		local na, nb = tonumber(string.match(a, "%d+$")), tonumber(string.match(b, "%d+$"))
		if na and nb and na ~= nb then
			return na < nb
		end
		return a < b
	end)
	return ids
end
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
