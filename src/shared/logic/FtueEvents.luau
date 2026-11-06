-- Departure events in the first minutes, no Roblox API. Until
-- cfg.ftue.quietEvents.untilSeconds of play, income is deterministic:
-- departures roll no event, and one scripted chest with fixed coins comes
-- with the first voyage that returns after its time. Randomness in that
-- stretch is only in eggs.

local FtueEvents = {}

-- The outcome a departure is forced to now, or nil to roll as usual.
function FtueEvents.forcedDeparture(data, cfg): string?
	if data.stats.playSeconds < cfg.ftue.quietEvents.untilSeconds then
		return "nothing"
	end
	return nil
end

-- On a voyage's first unload: the scripted chest (chestId, keyed coins
-- reward) if its time has come and it wasn't given yet; nil otherwise.
-- V is this voyage's value (cargo x the sea's base price).
function FtueEvents.scriptedChest(data, V: number, cfg): (string?, { [string]: any }?)
	local chest = cfg.ftue.quietEvents.scriptedChest
	if data.stats.playSeconds < chest.afterSeconds or data.rewards[chest.key] == "claimed" then
		return nil, nil
	end
	return chest.chestId, { kind = "coins", amount = chest.vMultiple * V, key = chest.key }
end

return FtueEvents
