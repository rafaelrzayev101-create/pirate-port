-- Sea gates and the second dock, no Roblox API. Actions return
-- (true, result) or (false, reason, invalid).

local ProfileSchema = require("./ProfileSchema")
local SeaEvents = require("./SeaEvents")
local Voyage = require("./Voyage")

local Gates = {}

-- Gate_Unlock (SPEC_SYSTEMS §9): only the next sea in order, for its price.
-- Seas past cfg.launchLastSea are closed until their update; an honest
-- client never offers that gate. The sea's first-entry event goes waiting
-- with the purchase (SeaEvents).
function Gates.unlock(data, seaId: number, cfg): (boolean, any, boolean?)
	if type(seaId) ~= "number" or seaId ~= data.seaUnlocked + 1 then
		return false, "not_next_sea", true
	end
	if seaId > cfg.launchLastSea then
		return false, "gate_closed", true
	end
	local sea = cfg.seas[seaId]
	if sea == nil or sea.gateCostToEnter == nil then
		return false, "no_such_gate", true
	end
	local price = Voyage.gateCost(seaId, cfg)
	if data.coins < price then
		return false, "not_enough_coins"
	end
	data.coins -= price
	data.seaUnlocked = seaId
	-- The sea's boss opens from here (Boss.openAt).
	data.stats.seaEnteredAt[`s{seaId}`] = data.stats.playSeconds
	SeaEvents.markReady(data, seaId, cfg)
	return true, { seaId = seaId, price = price }
end

-- The second dock: "locked" before its gate, "building" until enough play
-- time, "ready" to complete, "built" afterwards.
function Gates.dock2Status(data, cfg): "locked" | "building" | "ready" | "built"
	if data.docks >= 2 then
		return "built"
	end
	local rule = cfg.ftue.dock2
	if data.seaUnlocked < rule.sea then
		return "locked"
	end
	if data.stats.playSeconds < rule.notBeforeSeconds then
		return "building"
	end
	return "ready"
end

-- Seconds of play left until the dock is done (0 when ready or built).
function Gates.dock2SecondsLeft(data, cfg): number
	if Gates.dock2Status(data, cfg) ~= "building" then
		return 0
	end
	return cfg.ftue.dock2.notBeforeSeconds - data.stats.playSeconds
end

-- Completes the dock: a second dock and a boat -- always the first class,
-- so a ship 1 rebuilt before the dock is ready gives no second ship of
-- its class for free.
function Gates.completeDock2(data, cfg): (boolean, any)
	local status = Gates.dock2Status(data, cfg)
	if status ~= "ready" then
		return false, status
	end
	data.docks = 2
	data.ships.ship_2 = { class = ProfileSchema.FIRST_SHIP_CLASS, equipped = {}, crew = {} }
	return true, { shipId = "ship_2" }
end

return Gates
