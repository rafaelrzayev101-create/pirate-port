-- Boss fights, no Roblox API. GAME_DESIGN §6: bosses have no losing --
-- if fleet power is below the requirement the fight doesn't start and the
-- bar shows the shortfall. A fight is one request; the outcome is decided
-- at once and the client plays the battle (volleys, damage numbers).
-- Actions return (true, result) or (false, reason, invalid).

local Economy = require("./Economy")
local Items = require("./Items")

local Boss = {}

function Boss.status(data, bossId: string): "locked" | "available" | "defeated"
	local state = data.bosses[bossId]
	if state == "available" or state == "defeated" then
		return state
	end
	return "locked"
end

-- Whether a locked boss should open now.
function Boss.shouldOpen(data, def): boolean
	if data.stats.playSeconds < def.availableAtSeconds then
		return false
	end
	if def.afterSecondDock and data.docks < 2 then
		return false
	end
	return true
end

-- The boss's scripted chest as a keyed reward bundle (granted once).
function Boss.reward(bossId: string, def, cfg)
	local chest = def.chest
	local rewards = {
		{ kind = "coins", amount = chest.coinsSeaMinutes * Economy.incomePerMinute(chest.coinsSea, cfg) },
	}
	local itemIds = {}
	for itemId in chest.items do
		table.insert(itemIds, itemId)
	end
	table.sort(itemIds)
	for _, itemId in itemIds do
		table.insert(rewards, { kind = "item", itemId = itemId, count = chest.items[itemId] })
	end
	return { kind = "bundle", key = `boss_{bossId}`, rewards = rewards }
end

-- What the client animates: per-volley damage adding up to the boss's hp.
function Boss.battle(def): { seconds: number, hp: number, volleys: { number } }
	local volleys = {}
	local left = def.hp
	for index = 1, def.volleys do
		local hit = if index == def.volleys then left else math.floor(def.hp / def.volleys)
		table.insert(volleys, hit)
		left -= hit
	end
	return { seconds = def.battleSeconds, hp = def.hp, volleys = volleys }
end

function Boss.fight(data, bossId: string, cfg, itemDefs): (boolean, any, boolean?)
	local def = cfg.bosses[bossId]
	if def == nil then
		return false, "unknown_boss", true
	end
	local status = Boss.status(data, bossId)
	if status == "defeated" then
		return false, "already_defeated"
	elseif status ~= "available" then
		return false, "boss_not_available", true
	end
	local power = Items.fleetPower(data, itemDefs, cfg)
	if power < def.requiredPower then
		return false, "not_enough_power"
	end
	data.bosses[bossId] = "defeated"
	return true, { bossId = bossId, power = power, battle = Boss.battle(def), reward = Boss.reward(bossId, def, cfg) }
end

return Boss
