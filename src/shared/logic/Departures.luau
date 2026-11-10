-- Sending boats out with the game's rules, no Roblox API. One path for
-- the player's Voyage_Send, the send on leave and the property test.
--   * Until 10:00 of play the departure rolls nothing (FtueEvents); a test
--     event set in Studio wins over that.
--   * A ship with an engine leaves again by itself once a claim has
--     unloaded it to the last unit (owner's answer 16; stage 3 plan,
--     commit 5.6): the claim stays by hand -- the return's ceremony -- and
--     a ship with cargo left on board (a full warehouse) waits.
--   * When the player leaves, every Idle boat (no voyage) goes out once
--     (owner, stage 2½), so the player comes back to finished voyages.
--     Not before the player's first own voyage (funnel step 2), and boats
--     with unclaimed cargo stay as they are.

local FtueEvents = require("./FtueEvents")
local Ships = require("./Ships")
local Slots = require("./Slots")

local Departures = {}

-- Ships.send with the departure rules. Returns what Ships.send returns.
function Departures.sendWithRules(data, shipId: string, now: number, rng, cfg, itemDefs, devForced: string?)
	local forced = devForced or FtueEvents.forcedDeparture(data, cfg)
	return Ships.send(data, shipId, now, rng, cfg, itemDefs, forced)
end

-- After a claim of `shipId`: a ship with an engine, unloaded (Idle),
-- leaves at once by the same rules as Voyage_Send. Returns what
-- Ships.send returns, or nil when the ship stays.
function Departures.afterClaim(data, shipId: string, now: number, rng, cfg, itemDefs, devForced: string?)
	local ship = data.ships[shipId]
	if ship == nil or Ships.state(ship, now) ~= "Idle" or not Ships.hasEngine(ship, itemDefs) then
		return nil
	end
	return Departures.sendWithRules(data, shipId, now, rng, cfg, itemDefs, devForced)
end

-- Sends every Idle ship out; returns the ids sent, in dock order.
function Departures.sendIdleOnLeave(data, now: number, rng, cfg, itemDefs): { string }
	local sent = {}
	if data.stats.voyages == 0 then
		return sent
	end
	for _, shipId in Slots.shipOrder(data.ships) do
		if Ships.state(data.ships[shipId], now) == "Idle" then
			if Departures.sendWithRules(data, shipId, now, rng, cfg, itemDefs) then
				table.insert(sent, shipId)
			end
		end
	end
	return sent
end

-- Everything that happens to the profile as the player leaves, before it
-- is saved: the send on leave and stats.lastLeftAt. Synchronous, no yields.
function Departures.beforeRelease(data, now: number, rng, cfg, itemDefs): { string }
	local sent = Departures.sendIdleOnLeave(data, now, rng, cfg, itemDefs)
	data.stats.lastLeftAt = now
	return sent
end

return Departures
