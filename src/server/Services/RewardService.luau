-- Reward_Claim (SPEC_SYSTEMS §9): the client asks for a reward by
-- (kind, id); whoever owns that reward registers a handler here. An
-- unknown (kind, id) is invalid.

local Remotes = require(script.Parent.Remotes)

local RewardService = {}

type Handler = (player: Player) -> (boolean, string?, boolean?)

local handlers: { [string]: Handler } = {}

function RewardService.register(kind: string, id: string, handler: Handler)
	local key = `{kind}:{id}`
	assert(handlers[key] == nil, `reward {key} registered twice`)
	handlers[key] = handler
end

function RewardService.init()
	Remotes.handle("Reward_Claim", function(player, kind, id)
		local handler = handlers[`{kind}:{id}`]
		if handler == nil then
			return false, "unknown_reward", true
		end
		return handler(player)
	end)
end

return RewardService
