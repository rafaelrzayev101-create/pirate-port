-- Departure events in the first minutes, no Roblox API. Until
-- cfg.ftue.quietEvents.untilSeconds of play, income is deterministic:
-- departures roll no event, and one scripted chest with fixed coins comes
-- with the first voyage that returns after its time. Randomness in that
-- stretch is only in eggs.

local Rewards = require("./Rewards")

local FtueEvents = {}

FtueEvents.FREE_EGG_KEY = "free_egg"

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

-- Reward_Claim("ftue", "free_egg"): the free egg of the first minutes, a
-- forced find of cfg.ftue.freeEgg.rarity through Rewards.grant (keyed, so
-- the key is set only after the grant). Returns (ok, egg result | reason,
-- invalid). "Not ready" is invalid -- the server sets "ready", and an
-- honest client shows no button before that, so it is an unavailable step
-- (SPEC_SYSTEMS §9) -- while a repeat is a plain refusal.
function FtueEvents.claimFreeEgg(data, rng, cfg, eggs, itemDefs, now: number): (boolean, any, boolean?)
	local state = data.rewards[FtueEvents.FREE_EGG_KEY]
	if state == "claimed" then
		return false, "already_claimed"
	elseif state ~= "ready" then
		return false, "reward_not_ready", true
	end
	local free = cfg.ftue.freeEgg
	local ok, granted = Rewards.grant(
		data,
		{ kind = "forcedEgg", eggId = free.eggId, rarity = free.rarity, key = FtueEvents.FREE_EGG_KEY },
		{ rng = rng, cfg = cfg, eggs = eggs, items = itemDefs, now = now }
	)
	if not ok then
		return false, granted
	end
	return true, granted[1].result
end

return FtueEvents
