-- Rewards that come with a voyage's first unload, in the order the client
-- shows them: the scripted chest of the first minutes (once its time has
-- come), the voyage's own chest (SPEC_SYSTEMS §6.3), then a waiting
-- first-entry event of a sea, last (SeaEvents; SPEC_ENGAGEMENT §6.4). No
-- Roblox API; VoyageService and the property test grant exactly this list.

local FtueEvents = require("./FtueEvents")
local Rewards = require("./Rewards")
local SeaEvents = require("./SeaEvents")

local VoyageRewards = {}

-- `source` tells them apart: the scripted chest is a silver chest too.
-- `seaId` is the sea the reward belongs to (a first-entry event's item
-- comes from its own sea's pool); nil means the voyage's sea.
export type Chest = {
	chestId: string,
	source: "scripted" | "voyage" | "first_entry",
	reward: { [string]: any },
	seaId: number?,
}

-- `result` is Ships.claim's result. Empty unless this was the first unload.
function VoyageRewards.afterClaim(data, result, rng, cfg): { Chest }
	local chests: { Chest } = {}
	if not result.firstUnload then
		return chests
	end
	-- V: the voyage's value, its cargo at the sea's base price.
	local V = (result.moved + result.remaining) * cfg.seas[result.seaId].baseValue
	local scriptedId, scripted = FtueEvents.scriptedChest(data, V, cfg)
	if scriptedId ~= nil and scripted ~= nil then
		table.insert(chests, { chestId = scriptedId, source = "scripted", reward = scripted })
	end
	if cfg.voyage.chestContents[result.event] ~= nil then
		table.insert(
			chests,
			{ chestId = result.event, source = "voyage", reward = Rewards.fromChest(result.event, V, rng, cfg) }
		)
	end
	local seaId = SeaEvents.due(data, cfg)
	if seaId ~= nil then
		table.insert(chests, {
			chestId = SeaEvents.eventOf(seaId, cfg) :: string,
			source = "first_entry",
			reward = SeaEvents.reward(seaId, cfg),
			seaId = seaId,
		})
	end
	return chests
end

return VoyageRewards
