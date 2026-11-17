-- Sending boats out with the game's rules, no Roblox API. One path for
-- the player's Voyage_Send, the send on leave and the property test.
--   * Until 10:00 of play the departure rolls nothing (FtueEvents); a test
--     event set in Studio wins over that. So a storm's `eventMult` (the
--     server's, Storms.eventMult) reaches a player from 10:00 only.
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
local VoyageEvents = require("./VoyageEvents")

local Departures = {}

-- The outcome a departure gets without a roll: a Studio test event, or
-- "nothing" in the quiet first minutes; nil when it rolls.
local function forcedOutcome(data, cfg, devForced: string?): string?
	return devForced or FtueEvents.forcedDeparture(data, cfg)
end

-- What a departure of this profile would get now (stage 4 plan, S1; the
-- Studio check prints it): (outcome, nil) when the outcome is set without
-- a roll, else (nil, the chances it rolls) -- the aurora's x on mutations
-- while it lasts and `eventMult` (a storm) on every event, as Ships.send.
function Departures.chancesNow(data, cfg, eventMult: number?, devForced: string?): (string?, { [string]: number }?)
	local forced = forcedOutcome(data, cfg, devForced)
	if forced ~= nil then
		return forced, nil
	end
	local aurora = data.boosts and data.boosts.aurora
	local mutationMult = if aurora ~= nil and (aurora.departuresLeft or 0) > 0 then aurora.mult else 1
	return nil, VoyageEvents.chances(cfg, mutationMult, eventMult)
end

-- Ships.send with the departure rules. Returns what Ships.send returns.
function Departures.sendWithRules(
	data,
	shipId: string,
	now: number,
	rng,
	cfg,
	itemDefs,
	devForced: string?,
	eventMult: number?
)
	return Ships.send(data, shipId, now, rng, cfg, itemDefs, forcedOutcome(data, cfg, devForced), eventMult)
end

-- After a claim of `shipId`: a ship with an engine, unloaded (Idle),
-- leaves at once by the same rules as Voyage_Send. Returns what
-- Ships.send returns, or nil when the ship stays.
function Departures.afterClaim(
	data,
	shipId: string,
	now: number,
	rng,
	cfg,
	itemDefs,
	devForced: string?,
	eventMult: number?
)
	local ship = data.ships[shipId]
	if ship == nil or Ships.state(ship, now) ~= "Idle" or not Ships.hasEngine(ship, itemDefs) then
		return nil
	end
	return Departures.sendWithRules(data, shipId, now, rng, cfg, itemDefs, devForced, eventMult)
end

-- Sends every Idle ship out; returns the ids sent, in dock order.
function Departures.sendIdleOnLeave(data, now: number, rng, cfg, itemDefs, eventMult: number?): { string }
	local sent = {}
	if data.stats.voyages == 0 then
		return sent
	end
	for _, shipId in Slots.shipOrder(data.ships) do
		if Ships.state(data.ships[shipId], now) == "Idle" then
			if Departures.sendWithRules(data, shipId, now, rng, cfg, itemDefs, nil, eventMult) then
				table.insert(sent, shipId)
			end
		end
	end
	return sent
end

-- Everything that happens to the profile as the player leaves, before it
-- is saved: the send on leave and stats.lastLeftAt. Synchronous, no yields.
function Departures.beforeRelease(data, now: number, rng, cfg, itemDefs, eventMult: number?): { string }
	local sent = Departures.sendIdleOnLeave(data, now, rng, cfg, itemDefs, eventMult)
	data.stats.lastLeftAt = now
	return sent
end

return Departures
