-- Boss fights, no Roblox API. GAME_DESIGN §6: bosses have no losing --
-- if fleet power is below the requirement the fight doesn't start and the
-- bar shows the shortfall. A fight is one request; the outcome is decided
-- at once and the client plays the battle (volleys, damage numbers).
-- Actions return (true, result) or (false, reason, invalid).
--
-- Two kinds (config.bosses): the Old Crab of the first minutes (its own
-- requirement and chest, once), and the bosses of seas 2-7 (owner's answer
-- 7, stage 3 plan): the requirement is the sea's class fully dressed in
-- the sea's weakest commons; the first win pays V = 10 M of the sea and a
-- rare find of it, then one win a UTC day pays 1 M.

local Economy = require("./Economy")
local Items = require("./Items")
local Captains = require("./Captains")
local Ships = require("./Ships")

local Boss = {}

Boss.DAY_SECONDS = 86400

function Boss.status(data, bossId: string): "locked" | "available" | "defeated"
	local state = data.bosses[bossId]
	if state == "available" or state == "defeated" then
		return state
	end
	return "locked"
end

-- The profile key of the play time at a sea's gate (stats.seaEnteredAt).
function Boss.enteredKey(seaId: number): string
	return `s{seaId}`
end

-- The UTC day of `now` (os.time()), for one repeat win a day.
function Boss.dayOf(now: number): number
	return now // Boss.DAY_SECONDS
end

-- When a sea's boss opens, in play seconds: openAfterSeaTimes x T(n)
-- after its gate, not before notBeforeSeconds; nil before the gate.
-- `floorShift` moves that floor (the reference player's clock, tools/sim).
function Boss.openAt(data, def, cfg, floorShift: number?): number?
	local entered = data.stats.seaEnteredAt and data.stats.seaEnteredAt[Boss.enteredKey(def.seaId)]
	if entered == nil then
		return nil
	end
	local seaMinutes = cfg.seas[def.seaId + 1].gateTimeMinutesRef
	local floor = if def.notBeforeSeconds ~= nil then def.notBeforeSeconds + (floorShift or 0) else 0
	return math.max(entered + cfg.bossRules.openAfterSeaTimes * seaMinutes * 60, floor)
end

-- Whether a locked boss should open now.
function Boss.shouldOpen(data, def, cfg): boolean
	if def.seaId ~= nil then
		local at = Boss.openAt(data, def, cfg)
		return at ~= nil and data.seaUnlocked >= def.seaId and data.stats.playSeconds >= at
	end
	if data.stats.playSeconds < def.availableAtSeconds then
		return false
	end
	if def.afterSecondDock and data.docks < 2 then
		return false
	end
	return true
end

-- The boarders' boss damage (stage 3 plan, part 5, commit 5.2): the sum of
-- the bossDamage effects worn on every ship, at their merge tiers.
function Boss.damageShare(data, cfg, itemDefs): number
	local total = 0
	for _, ship in data.ships do
		for _, equipped in ship.equipped do
			local def = itemDefs[equipped.id]
			if def ~= nil and def.effect == "bossDamage" then
				total += Ships.variantValue(def, equipped.variant, cfg)
			end
		end
	end
	return total
end

-- The captains' multiplier against bosses (perk bossDamageMult: Anne
-- Bonny x2; commit 5.4): it multiplies, never adds to the boarders' share;
-- the strongest worn counts.
function Boss.damageMultiplier(data, itemDefs): number
	-- The strongest worn, not their product (stage 3 plan, reading 8): two
	-- Anne Bonnys on two ships are x2, not x4.
	return Captains.fleetMult(data, "bossDamageMult", itemDefs)
end

-- The fleet's power in a boss's check (owner's answer 7): the power of
-- everything worn on every ship (Items.fleetPower) x (1 + the boarders'
-- damage) x the captains' multipliers. Not rounded: the check compares it
-- as it is; the bar shows it rounded down, the requirement up.
function Boss.effectivePower(data, cfg, itemDefs): number
	-- Zheng Shi (commit 5.4): the fleet's power x1.05, the strongest worn.
	return Items.fleetPower(data, itemDefs, cfg)
		* (1 + Boss.damageShare(data, cfg, itemDefs))
		* Boss.damageMultiplier(data, itemDefs)
		* Captains.fleetMult(data, "fleetPowerMult", itemDefs)
end

-- The fleet power a fight needs. A sea's boss: every slot of the sea's
-- class holding the weakest common of that sea that fits it (any set of
-- the sea's commons filling the slots passes).
function Boss.requiredPower(def, cfg, itemDefs): number
	if def.requiredPower ~= nil then
		return def.requiredPower
	end
	local weakest: { [string]: number } = {}
	for _, item in itemDefs do
		if item.seaId == def.seaId and item.rarity == "common" and not item.future then
			local current = weakest[item.kind]
			if current == nil or item.power < current then
				weakest[item.kind] = item.power
			end
		end
	end
	local class = cfg.shipClasses[Ships.classForSea(def.seaId, cfg)]
	local total = 0
	for kind, count in class.slots do
		total += count * (weakest[kind] or 0)
	end
	return total
end

-- The first win's chest as a keyed reward bundle (granted once).
function Boss.reward(bossId: string, def, cfg)
	local chest = def.chest
	if chest == nil then
		local income = Economy.incomePerMinute(def.seaId, cfg)
		return {
			kind = "bundle",
			key = `boss_{bossId}`,
			rewards = {
				{ kind = "coins", amount = cfg.voyage.offVoyageChestMinutes * income },
				{ kind = "poolItem", rarity = cfg.bossRules.firstWinRarity },
			},
		}
	end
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

-- A repeat win's small chest: repeatIncomeMinutes M of the boss's sea.
function Boss.repeatReward(def, cfg)
	return { kind = "coins", amount = cfg.bossRules.repeatIncomeMinutes * Economy.incomePerMinute(def.seaId, cfg) }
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

-- Boss_Fight. A sea's boss, once beaten, can be fought once a UTC day
-- (`now` = os.time()); a second fight that day rests (no strike). The
-- caller grants the returned reward in the same profile update.
function Boss.fight(data, bossId: string, cfg, itemDefs, now: number): (boolean, any, boolean?)
	local def = cfg.bosses[bossId]
	if def == nil then
		return false, "unknown_boss", true
	end
	local status = Boss.status(data, bossId)
	if status == "locked" then
		return false, "boss_not_available", true
	end
	local repeatWin = status == "defeated"
	if repeatWin then
		if def.seaId == nil then
			return false, "already_defeated"
		end
		if (data.bossDays[bossId] or -1) >= Boss.dayOf(now) then
			return false, "boss_rested"
		end
	end
	local power = Boss.effectivePower(data, cfg, itemDefs)
	if power < Boss.requiredPower(def, cfg, itemDefs) then
		return false, "not_enough_power"
	end
	data.bosses[bossId] = "defeated"
	if def.seaId ~= nil then
		data.bossDays[bossId] = Boss.dayOf(now)
	end
	return true,
		{
			bossId = bossId,
			power = power,
			battle = Boss.battle(def),
			repeatWin = repeatWin,
			reward = if repeatWin then Boss.repeatReward(def, cfg) else Boss.reward(bossId, def, cfg),
		}
end

return Boss
