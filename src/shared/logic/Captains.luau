-- Captains (stage 3 plan, answers 11-16, readings 6-9; owner's answer 14),
-- no Roblox API. A captain is an item of kind "captain" in the one captain
-- slot of the classes from sea 4 (the brig on). Its value is a multiplier
-- of its own ship's cargo (captainMult, SPEC_SYSTEMS §6.2): a normal mythic
-- x1.5, merge tiers like every item. No fleet power. A legendary of seas
-- 4-7 has one skill (GAME_DESIGN §4), its merge tier doesn't change it:
--   fleetPowerMult  Zheng Shi: the fleet's effective power x1.05;
--   bossDamageMult  Anne Bonny: x2 against bosses;
--   emeraldCargo    Henry Morgan: +30% cargo of his ship on a voyage to a
--                   sea of emeralds (gold, sea 6's second resource, comes
--                   with stage 4);
--   pastSeaSpeed    Blackbeard: his ship x1.5 faster to a sea before the
--                   furthest open.
-- Fleet-wide skills don't stack: the strongest worn counts (reading 8).

local Captains = {}

Captains.KIND = "captain"
local TIERS = { normal = 1, gold = 2, rainbow = 3 }

-- The captain worn on `ship` (its def and variant), or nil.
function Captains.worn(ship, itemDefs): (any?, string?)
	for _, equipped in ship.equipped do
		local def = itemDefs[equipped.id]
		if def ~= nil and def.kind == Captains.KIND then
			return def, equipped.variant
		end
	end
	return nil, nil
end

-- A captain's cargo bonus at its variant's tier.
function Captains.value(def, variant: string, cfg): number
	local tier = TIERS[variant]
	assert(tier ~= nil, `unknown variant {variant}`)
	return (def.value or 0) * cfg.merge.powerMultiplier[tier]
end

-- Whether a captain's skill acts on `ship` sailing to `seaId` now.
function Captains.skillWorks(def, data, seaId: number, cfg): boolean
	local perks = def.perks
	if perks == nil then
		return false
	end
	if perks.fleetPowerMult ~= nil or perks.bossDamageMult ~= nil then
		return true
	end
	if perks.emeraldCargo ~= nil then
		return cfg.seas[seaId] ~= nil and cfg.seas[seaId].resourceId == "emerald"
	end
	if perks.pastSeaSpeed ~= nil then
		return seaId < data.seaUnlocked
	end
	return false
end

-- Whether `a` has every skill `b` has (so «Надеть» may put a in b's place).
function Captains.sameSkill(a, b): boolean
	for key in b.perks or {} do
		if a.perks == nil or a.perks[key] == nil then
			return false
		end
	end
	return true
end

-- The ship's cargo multiplier from its captain on a voyage to `seaId`.
function Captains.cargoMult(ship, seaId: number, itemDefs, cfg): number
	local def, variant = Captains.worn(ship, itemDefs)
	if def == nil then
		return 1
	end
	local mult = 1 + Captains.value(def, variant :: string, cfg)
	local perks = def.perks
	if perks ~= nil and perks.emeraldCargo ~= nil and cfg.seas[seaId].resourceId == "emerald" then
		mult *= 1 + perks.emeraldCargo
	end
	return mult
end

-- The ship's speed factor from its captain on a voyage to `seaId`
-- (Blackbeard): the voyage is this many times shorter.
function Captains.speedMult(ship, data, seaId: number, itemDefs): number
	local def = Captains.worn(ship, itemDefs)
	local perks = def and def.perks
	if perks ~= nil and perks.pastSeaSpeed ~= nil and seaId < data.seaUnlocked then
		return perks.pastSeaSpeed
	end
	return 1
end

-- The strongest fleet-wide skill `key` worn on any ship (1 with none).
function Captains.fleetMult(data, key: string, itemDefs): number
	local best = 1
	for _, ship in data.ships do
		local def = Captains.worn(ship, itemDefs)
		local mult = def and def.perks and def.perks[key]
		if type(mult) == "number" and mult > best then
			best = mult
		end
	end
	return best
end

return Captains
