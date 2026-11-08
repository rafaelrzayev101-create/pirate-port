-- A sea's event on its first entry (SPEC_SYSTEMS §6.4; stage 3 plan, part
-- 3, decision 2), no Roblox API. Once per profile, stored like the
-- scripted rewards: rewards["first_entry_s<n>"] goes "ready" with the gate
-- purchase into sea n (Gates.unlock) and "claimed" with its grant
-- (Rewards.grant, keyed). Before cfg.ftue.quietEvents.untilSeconds of play
-- the event waits: income stays deterministic in the first ten minutes.
-- After that each trigger -- a gate purchase, a voyage's first unload --
-- grants at most one waiting event, the lowest sea first, so the events
-- of gates 2 and 3 come with two claims, not at once.

local Economy = require("./Economy")
local Voyage = require("./Voyage")

local SeaEvents = {}

function SeaEvents.keyFor(seaId: number): string
	return `first_entry_s{seaId}`
end

-- The event id of sea `seaId`, or nil (sea 1, seas without one yet).
function SeaEvents.eventOf(seaId: number, cfg): string?
	local sea = cfg.seas[seaId]
	return if sea ~= nil then sea.firstEntryEvent else nil
end

-- Gates.unlock: marks the sea's event waiting, unless it was ever set.
function SeaEvents.markReady(data, seaId: number, cfg)
	local key = SeaEvents.keyFor(seaId)
	if SeaEvents.eventOf(seaId, cfg) ~= nil and data.rewards[key] == nil then
		data.rewards[key] = "ready"
	end
end

-- The lowest sea whose event is waiting and may come now, or nil.
function SeaEvents.due(data, cfg): number?
	if data.stats.playSeconds < cfg.ftue.quietEvents.untilSeconds then
		return nil
	end
	for seaId = 1, #cfg.seas do
		if data.rewards[SeaEvents.keyFor(seaId)] == "ready" and SeaEvents.eventOf(seaId, cfg) ~= nil then
			return seaId
		end
	end
	return nil
end

-- The keyed reward of sea `seaId`'s event: coins as a share of the gate
-- into the next sea, or (offVoyageChest) V of a chest not from a voyage,
-- cfg.voyage.offVoyageChestMinutes minutes of the sea's reference income
-- (SPEC_SYSTEMS §6.3; the golden galleon, owner's answer 6); other kinds
-- as written in config.seaEvents.
function SeaEvents.reward(seaId: number, cfg): { [string]: any }
	local eventId = SeaEvents.eventOf(seaId, cfg) :: string
	local def = cfg.seaEvents[eventId].reward
	local reward = table.clone(def)
	reward.nextGateShare = nil
	reward.offVoyageChest = nil
	if def.kind == "coins" and def.offVoyageChest then
		reward.amount = cfg.voyage.offVoyageChestMinutes * Economy.incomePerMinute(seaId, cfg)
	elseif def.kind == "coins" then
		reward.amount = def.nextGateShare * Voyage.gateCost(seaId + 1, cfg)
	end
	reward.key = SeaEvents.keyFor(seaId)
	return reward
end

return SeaEvents
