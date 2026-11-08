-- One way to give rewards (SPEC_SYSTEMS §10): RewardService.grant wraps
-- the pure Rewards.grant (duplicate protection by key) and turns eggs in
-- the reward into egg ceremonies for the client. Analytics for rewards
-- will hook in here too (stage 7).
--
-- Also routes Reward_Claim(kind, id) (SPEC_SYSTEMS §9) to the handler that
-- owns that reward; an unknown (kind, id) is invalid.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rewards = require(Shared.logic.Rewards)
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local eggs = require(Shared.data.eggs)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)

local RewardService = {}

type Handler = (player: Player) -> (boolean, string?, boolean?)

local handlers: { [string]: Handler } = {}
local rng = Random.new()

function RewardService.register(kind: string, id: string, handler: Handler)
	local key = `{kind}:{id}`
	assert(handlers[key] == nil, `reward {key} registered twice`)
	handlers[key] = handler
end

-- The client event for one opened egg (the ceremony plays it).
function RewardService.eggEvent(result: { [string]: any }, source: string): { [string]: any }
	return {
		kind = "egg",
		source = source,
		eggId = result.eggId,
		itemId = result.itemId,
		rarity = result.rarity,
		variant = result.variant,
		isNew = result.isNew,
		-- Auto-sell (stage 3 plan, part 4, decision 2): the find went for
		-- these coins at once.
		autoSold = result.autoSold,
		soldCoins = result.soldCoins,
	}
end

-- Grants `reward` to the player. Returns (ok, granted parts | reason).
function RewardService.grant(player: Player, reward: { [string]: any }, source: string, seaId: number?): (boolean, any)
	local ok, granted = PlayerData.update(player, function(data)
		return Rewards.grant(data, reward, {
			rng = rng,
			cfg = config,
			eggs = eggs,
			items = items,
			now = os.time(),
			seaId = seaId or data.seaUnlocked,
		})
	end)
	if ok == nil then
		return false, "not_loaded"
	end
	if ok then
		for _, part in granted do
			if part.kind == "egg" then
				PlayerData.pushEvent(player, RewardService.eggEvent(part.result, source))
			end
		end
	end
	return ok, granted
end

-- What the client needs to show a granted reward (no egg rolls inside).
function RewardService.summary(granted: { any }): { any }
	local parts = {}
	for _, part in granted do
		if part.kind == "egg" then
			table.insert(parts, { kind = "egg", itemId = part.result.itemId, rarity = part.result.rarity })
		else
			table.insert(parts, part)
		end
	end
	return parts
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
