-- Item definitions (SPEC_SYSTEMS §2), checked by tools/validate.
-- Every item has an explicit effect, so a number never means two things:
--   "cargo"      -- boards only: +power x100 % cargo (SPEC_SYSTEMS §6.2);
--   "fleetPower" -- masts, sails, cannons, crew: +power to fleet power
--                   (bosses), whole numbers at every merge tier.
-- Merge tiers multiply power (normal x1, gold x3, rainbow x20). Stage 3
-- replaces this stage 2 set with the real content.

local items = {}

-- Sold at the shipyard (config.shipyard.goods) and in the crab's chest;
-- never in eggs, or cheap boards would merge into a rainbow x20 board.
-- power 0.25: the board pays for itself in about a minute of voyages
-- (owner decision, stage 2 plan).
items.plank_pine = {
	id = "plank_pine",
	kind = "plank",
	name = "Сосновая доска",
	rarity = "common",
	seaId = 1,
	effect = "cargo",
	power = 0.25,
}

-- Stage 2 egg pool for sea 1 (owner decision): masts, sails, cannons and
-- crew of every rarity, plus one secret. Each gives fleet power only --
-- sails' speed and crew roles come in stage 3 -- so the card says exactly
-- what the item does now. Power by rarity (common 1, uncommon 2, rare 5,
-- epic 12, legendary 30, mythic 80, secret 200) is a stage 2 placeholder;
-- the real power budget is open (GAME_DESIGN §14). No captains, pets or
-- engines: those are the mechanics of seas 4, 3 and 7.
local POWER = { common = 1, uncommon = 2, rare = 5, epic = 12, legendary = 30, mythic = 80, secret = 200 }

local function fleetItem(id: string, kind: string, name: string, rarity: string)
	items[id] = {
		id = id,
		kind = kind,
		name = name,
		rarity = rarity,
		seaId = 1,
		effect = "fleetPower",
		power = POWER[rarity],
	}
end

fleetItem("mast_spruce", "mast", "Еловая мачта", "common")
fleetItem("mast_spruce_sturdy", "mast", "Крепкая еловая мачта", "uncommon")
fleetItem("mast_spruce_carved", "mast", "Резная еловая мачта", "rare")
fleetItem("mast_spruce_captain", "mast", "Капитанская еловая мачта", "epic")
fleetItem("mast_spruce_legend", "mast", "Легендарная еловая мачта", "legendary")
fleetItem("mast_spruce_myth", "mast", "Мифическая еловая мачта", "mythic")

fleetItem("sail_burlap", "sail", "Парус из мешковины", "common")
fleetItem("sail_burlap_sturdy", "sail", "Прочный парус из мешковины", "uncommon")
fleetItem("sail_burlap_carved", "sail", "Расписной парус из мешковины", "rare")
fleetItem("sail_burlap_captain", "sail", "Капитанский парус из мешковины", "epic")
fleetItem("sail_burlap_legend", "sail", "Легендарный парус из мешковины", "legendary")
fleetItem("sail_burlap_myth", "sail", "Мифический парус из мешковины", "mythic")

fleetItem("cannon_bronze", "cannon", "Бронзовая пушка", "common")
fleetItem("cannon_bronze_sturdy", "cannon", "Надёжная бронзовая пушка", "uncommon")
fleetItem("cannon_bronze_carved", "cannon", "Гравированная бронзовая пушка", "rare")
fleetItem("cannon_bronze_captain", "cannon", "Капитанская бронзовая пушка", "epic")
fleetItem("cannon_bronze_legend", "cannon", "Легендарная бронзовая пушка", "legendary")
fleetItem("cannon_bronze_myth", "cannon", "Мифическая бронзовая пушка", "mythic")

fleetItem("crew_sailor", "crew", "Матрос", "common")
fleetItem("crew_sailor_sturdy", "crew", "Бывалый матрос", "uncommon")
fleetItem("crew_sailor_carved", "crew", "Боцманский матрос", "rare")
fleetItem("crew_sailor_captain", "crew", "Старпом", "epic")
fleetItem("crew_sailor_legend", "crew", "Легендарный морской волк", "legendary")
fleetItem("crew_sailor_myth", "crew", "Мифический морской волк", "mythic")

fleetItem("crew_ghost_cabin_boy", "crew", "Призрак-юнга", "secret")

return items
