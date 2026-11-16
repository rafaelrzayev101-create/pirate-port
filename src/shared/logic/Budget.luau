-- The budget of egg items (GAME_DESIGN §14; stage 3 plan, part 2,
-- decision 6), no Roblox API. Shared by the item data, tools/validate and
-- the reference player:
--   * the rule: an item's effect value and fleet power from its kind (or
--     crew role), rarity and sea (config.budget);
--   * the owner's check (answers 3 and 4): an egg's expected income gain a
--     coin is no more than the best first level's of the sea's class,
--     cargo or speed ("levels by CostCurve").

local CostCurve = require("./CostCurve")
local Economy = require("./Economy")
local Ships = require("./Ships")

local Budget = {}

export type ItemDef = {
	kind: string,
	role: string?,
	rarity: string,
	effect: string?,
	value: number?,
}

-- A pet's budget key by its bonus (stage 3 plan, commit 5.3).
local PET_KEY = { coins = "petCoins", luck = "petLuck", openSpeed = "petOpen" }

-- The budget key of an item: its crew role, a pet's bonus, else its kind.
function Budget.keyOf(kind: string, role: string?): string
	if kind == "pet" and role ~= nil then
		return PET_KEY[role] or kind
	end
	if kind == "captain" then
		return "captain"
	end
	return if kind == "crew" and role ~= nil then role else kind
end

-- The effect value on the rule, or nil when the kind has no effect. A
-- boarder's boss damage is a share of the effective power on the power
-- ladder (budget.bossDamageShare), not an income percent.
function Budget.value(key: string, rarity: string, seaId: number, cfg): number?
	local budget = cfg.budget
	if key == "boarder" then
		return budget.bossDamageShare * budget.powerBase[rarity] / budget.powerBase.common
	end
	-- Pets (commit 5.3): a normal mythic reaches its bonus's cap, down by
	-- the egg budget's step; open speed on the power ladder / 20.
	if key == "petCoins" then
		return cfg.pets.coinCap * budget.valueBase[rarity] / budget.valueBase.mythic
	elseif key == "petLuck" then
		return cfg.pets.luckCap * budget.valueBase[rarity] / budget.valueBase.mythic
	elseif key == "petOpen" then
		return budget.powerBase[rarity] / budget.powerBase.mythic
	elseif key == "captain" then
		-- Captains (commit 5.4): a normal mythic x1.5, down the egg step.
		return cfg.captains.topIncome * budget.valueBase[rarity] / budget.valueBase.mythic
	end
	local weight = budget.valueWeight[key]
	if weight == nil or weight == 0 then
		return nil
	end
	return budget.valueBase[rarity] * weight * budget.valueGrowth ^ (seaId - 2)
end

-- Fleet power on the rule, from sea 1 (x powerGrowth a sea): a whole
-- number.
function Budget.power(key: string, rarity: string, seaId: number, cfg): number
	local budget = cfg.budget
	return math.floor(budget.powerBase[rarity] * budget.powerWeight[key] * budget.powerGrowth ^ (seaId - 1) + 0.5)
end

-- An item's share of a ship's income, as a fraction of its cargo a minute:
-- cargo, sail speed and speed count their value (a voyage 1 + v times
-- shorter is cargo x (1 + v)); a mast counts its boost over `sailUpper`,
-- the sails' speed on the ship; a coin pet multiplies every ship's cargo,
-- so its share of one ship's income is value x checkShips (commit 5.3);
-- luck, open speed and fleet power bring no cargo.
function Budget.contribution(def: ItemDef, sailUpper: number, cfg: any?, seaId: number?): number
	local effect = def.effect
	local value = def.value or 0
	if effect == "cargo" or effect == "sailSpeed" or effect == "speed" then
		return value
	elseif effect == "sailBoost" then
		return value * sailUpper
	elseif effect == "petCoins" then
		assert(cfg ~= nil, "a coin pet's share needs cfg (checkShips)")
		return value * cfg.budget.checkShips
	elseif effect == "captainMult" then
		-- A captain multiplies its ship's cargo (commit 5.4); Morgan's +30%
		-- on top in a sea of emeralds (the egg's sea: his own ship's class
		-- sails there).
		local perks = (def :: any).perks
		local skill = if perks ~= nil
				and perks.emeraldCargo ~= nil
				and cfg ~= nil
				and seaId ~= nil
				and cfg.seas[seaId].resourceId == "emerald"
			then perks.emeraldCargo
			else 0
		return (1 + value) * (1 + skill) - 1
	end
	return 0
end

-- The sails a mast of `egg` boosts at most (an upper bound): the pool's
-- best mythic sail of the normal tier in every sail slot of the class of
-- the egg's sea.
function Budget.sailUpper(egg, itemDefs: { [string]: ItemDef }, cfg): number
	local best = 0
	for _, itemId in egg.pool.mythic or {} do
		local def = itemDefs[itemId]
		if def ~= nil and def.effect == "sailSpeed" then
			best = math.max(best, def.value or 0)
		end
	end
	local class = cfg.shipClasses[Ships.classForSea(egg.seaId, cfg)]
	return best * (class.slots.sail or 0)
end

-- The expected share of one ship's income an egg adds: rarity shares of
-- its tier at luck 1, uniform over the pool's items of each rarity, each
-- in an empty slot (the upper bound), with the golden drop's bonus
-- (2% x (3 - 1)). The secret roll (1 in 50 000) and the pity are left out.
-- `at` (default the egg itself): the same tier's egg of the furthest sea,
-- whose ships wear the find -- an egg of a sea past sells at the furthest
-- sea's price (owner's answer 2), its mast boosts sails on the furthest
-- sea's class, its captain sails there (stage 3 plan, «5.5 по ответу 19»).
function Budget.eggGain(egg, itemDefs: { [string]: ItemDef }, cfg, at: any?): number
	local where = at or egg
	local sailUpper = Budget.sailUpper(where, itemDefs, cfg)
	local total = 0
	for rarity, chance in cfg.eggs.chances[egg.tier] do
		local list = egg.pool[rarity] or {}
		if #list > 0 then
			local sum = 0
			for _, itemId in list do
				sum += Budget.contribution(itemDefs[itemId], sailUpper, cfg, where.seaId)
			end
			total += chance * sum / #list
		end
	end
	local golden = cfg.eggs.goldenItemChance * (cfg.merge.powerMultiplier[2] - 1)
	return total * (1 + golden)
end

-- The egg's price in the shop when its sea is the furthest open one.
function Budget.eggPrice(egg, cfg): number
	return math.floor(Economy.eggPrice(egg.seaId, egg.tier, cfg) + 0.5)
end

-- The best first level's gain a coin in sea n (owner's answer 4: "levels
-- by CostCurve"): a cargo level, x2^(1/25), or a speed level, a voyage
-- 1 + timeDecay times shorter (+timeDecay income) -- the speed level, +10%
-- against +2.8%. The class's level acts on all its ships
-- (budget.checkShips); priced at level 0 with sea n the furthest.
function Budget.levelGainPerCoin(seaId: number, cfg): number
	local curve = cfg.costCurve
	local cargoStep = CostCurve.smoothMilestoneMultiplier(1, curve.milestoneInterval, curve.milestoneFactor) - 1
	local speedStep = CostCurve.time(1, 0, curve.timeDecay) / CostCurve.time(1, 1, curve.timeDecay) - 1
	return cfg.budget.checkShips * math.max(cargoStep, speedStep) / CostCurve.upgradePrice(0, seaId, curve)
end

-- The owner's check for one egg: its gain a coin over the best level's (<= 1),
-- with `at` the furthest sea's egg of the same tier (its price, its sea's
-- level and ships; default the egg's own sea).
function Budget.checkRatio(egg, itemDefs: { [string]: ItemDef }, cfg, at: any?): number
	local where = at or egg
	local perCoin = Budget.eggGain(egg, itemDefs, cfg, where) / Budget.eggPrice(where, cfg)
	return perCoin / Budget.levelGainPerCoin(where.seaId, cfg)
end

return Budget
