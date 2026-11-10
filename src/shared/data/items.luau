-- Item definitions (SPEC_SYSTEMS §2), checked by tools/validate. Two
-- numbers that never mean the same thing (stage 3 plan, part 2):
--   power  -- fleet power (bosses), a whole number at every merge tier,
--             0 for boards;
--   effect -- optional, with its `value`: "cargo" (+value x100 % cargo,
--             SPEC_SYSTEMS §6.2), and from stage 3 part 2 "sailSpeed",
--             "sailBoost", "speed", "luck".
-- Crew carry a `role` (sailor, navigator, cook, gunner). Merge tiers
-- multiply both numbers (normal x1, gold x3, rainbow x20).

local items = {}

-- Sold at the shipyard (config.shipyard.goods) and in the crab's chest;
-- never in eggs, or cheap boards would merge into a rainbow x20 board.
-- value 0.25 (+25% cargo): the board pays for itself in about a minute of
-- voyages (owner decision, stage 2 plan); no fleet power.
items.plank_pine = {
	id = "plank_pine",
	kind = "plank",
	name = "Сосновая доска",
	rarity = "common",
	seaId = 1,
	effect = "cargo",
	value = 0.25,
	power = 0,
}

local config = require("./config")
local budget = config.budget

-- Fleet power on the budget rule (the same formula as logic/Budget.power,
-- which tools/validate checks the items against): x5 a sea from sea 1.
local function rulePower(key: string, rarity: string, seaId: number): number
	return math.floor(budget.powerBase[rarity] * budget.powerWeight[key] * budget.powerGrowth ^ (seaId - 1) + 0.5)
end

-- The egg pool of sea 1 (owner decision, stage 2): masts, sails, cannons
-- and crew of every rarity, plus one secret. Each gives fleet power only,
-- for good (stage 3 plan, part 2, decision 3): the free egg at 1:30 is a
-- sea-1 egg, and an income effect on its find would make the first ten
-- minutes random. Effects by kind start with sea 2's eggs. Power lies on
-- the budget rule since the owner's answer 4 (the stage 2 pool 1...200
-- is replaced): common 2, uncommon 3, rare 5, epic 8, legendary 13, mythic
-- and secret 20, a cannon twice that (the crab's requirement 3 rests on
-- the rare find's 5). No captains, pets or engines: those are the
-- mechanics of seas 4, 3 and 7.
local function fleetItem(id: string, kind: string, name: string, rarity: string)
	items[id] = {
		id = id,
		kind = kind,
		name = name,
		rarity = rarity,
		seaId = 1,
		power = rulePower(if kind == "crew" then "sailor" else kind, rarity, 1),
		-- Sea 1's crew are sailors by their names; no effect (see above).
		role = if kind == "crew" then "sailor" else nil,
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

-- The egg pools of seas 2-7 and, for the simulations, the `future` seas
-- 8-10 (stage 3 plan, part 2, decisions 5-7): six kinds a sea -- a board
-- (from eggs of its own sea, owner's answer 3), a mast, a sail, a cannon
-- and two crew roles -- in six rarities, plus one secret crew; from sea 7
-- an engine too (stage 3 plan, part 5, commit 5.1). Effect
-- values and fleet power lie on the budget rule (config.budget; the same
-- formula as logic/Budget, which tools/validate checks them against).
local RARITIES = { "common", "uncommon", "rare", "epic", "legendary", "mythic" }
local EFFECT = {
	plank = "cargo",
	mast = "sailBoost",
	sail = "sailSpeed",
	engine = "speed",
	sailor = "cargo",
	navigator = "speed",
	cook = "luck",
	boarder = "bossDamage",
}

-- Names: the common one, and the rest after a rarity adjective of the
-- noun's gender (GAME_DESIGN §4 ladders; sails and cannons of sea 7 are
-- the Ice Sea's own step).
local ADJECTIVE = {
	f = {
		"",
		"Крепкая",
		"Резная",
		"Капитанская",
		"Легендарная",
		"Мифическая",
	},
	m = {
		"",
		"Прочный",
		"Расписной",
		"Капитанский",
		"Легендарный",
		"Мифический",
	},
	gun = {
		"",
		"Надёжная",
		"Гравированная",
		"Капитанская",
		"Легендарная",
		"Мифическая",
	},
	crew = {
		"",
		"Бывалый",
		"Опытный",
		"Старший",
		"Легендарный",
		"Мифический",
	},
}
local LADDER = {
	plank = {
		gender = "f",
		[2] = { "Дубовая доска", "дубовая доска" },
		[3] = { "Тиковая доска", "тиковая доска" },
		[4] = { "Доска из железного дерева", "доска из железного дерева" },
		[5] = { "Обсидиановая доска", "обсидиановая доска" },
		[6] = { "Доска из драконьей кости", "доска из драконьей кости" },
		[7] = { "Доска из кости кракена", "доска из кости кракена" },
	},
	mast = {
		gender = "f",
		[2] = { "Дубовая мачта", "дубовая мачта" },
		[3] = { "Бамбуковая мачта", "бамбуковая мачта" },
		[4] = { "Стальная мачта", "стальная мачта" },
		[5] = { "Коралловая мачта", "коралловая мачта" },
		[6] = { "Ледяная мачта", "ледяная мачта" },
		[7] = { "Призрачная мачта", "призрачная мачта" },
	},
	sail = {
		gender = "m",
		[2] = { "Парус из холста", "парус из холста" },
		[3] = { "Шёлковый парус", "шёлковый парус" },
		[4] = { "Парус из паучьего шёлка", "парус из паучьего шёлка" },
		[5] = { "Парус из штормовой ткани", "парус из штормовой ткани" },
		[6] = { "Солнечный парус", "солнечный парус" },
		[7] = { "Полярный парус", "полярный парус" },
	},
	-- Engines from sea 7 (stage 3 plan, part 5, commit 5.1): the last four
	-- steps of GAME_DESIGN §4's ladder for seas 7-10 -- a steam boiler,
	-- then (the updates, no names yet) a turbine, a rune crystal and the
	-- kraken's heart; oars and the paddle wheel stay off the ladder.
	engine = {
		gender = "m",
		[7] = { "Паровой котёл", "паровой котёл" },
	},
	cannon = {
		gender = "gun",
		[2] = { "Чугунная пушка", "чугунная пушка" },
		[3] = { "Кулеврина", "кулеврина" },
		[4] = { "Мортира", "мортира" },
		[5] = { "Громовая пушка", "громовая пушка" },
		[6] = { "Драконья пушка", "драконья пушка" },
		[7] = { "Ледяная пушка", "ледяная пушка" },
	},
}
local ROLE_NAME = {
	sailor = { "Матрос", "матрос" },
	navigator = { "Штурман", "штурман" },
	cook = { "Кок", "кок" },
	gunner = { "Канонир", "канонир" },
	boarder = { "Абордажник", "абордажник" },
}
-- Each sea's crew roles and the sea's word in crew names: two income or
-- power roles, and from sea 5 the boarder (boss damage, stage 3 plan,
-- part 5, commit 5.2).
local SEAS = {
	[2] = { roles = { "sailor", "gunner" }, tag = "островов" },
	[3] = { roles = { "navigator", "cook" }, tag = "рифа" },
	[4] = { roles = { "sailor", "gunner" }, tag = "пряностей" },
	[5] = { roles = { "navigator", "cook", "boarder" }, tag = "скал" },
	[6] = { roles = { "sailor", "navigator", "boarder" }, tag = "берега" },
	[7] = { roles = { "cook", "gunner", "boarder" }, tag = "льдов" },
	[8] = { roles = { "sailor", "navigator", "boarder" }, future = true },
	[9] = { roles = { "cook", "gunner", "boarder" }, future = true },
	[10] = { roles = { "sailor", "navigator", "boarder" }, future = true },
}

-- Pets (stage 3 plan, commit 5.3): the GAME_DESIGN §4 ladder from sea 3 --
-- parrot, monkey, crab, turtle, seahorse; seas 8-10 nameless (`future`;
-- the kraken's cub is the secret pet of sea 10's event, with its update).
local PET_NAME = {
	[3] = { name = "Попугай", lower = "попугай", gender = "m" },
	[4] = { name = "Обезьянка", lower = "обезьянка", gender = "f" },
	[5] = { name = "Краб", lower = "краб", gender = "m" },
	[6] = { name = "Черепаха", lower = "черепаха", gender = "f" },
	[7] = { name = "Морской конёк", lower = "морской конёк", gender = "m" },
}
local PET_ADJECTIVE = {
	m = {
		"",
		"Пёстрый",
		"Смышлёный",
		"Королевский",
		"Легендарный",
		"Мифический",
	},
	f = {
		"",
		"Пёстрая",
		"Смышлёная",
		"Королевская",
		"Легендарная",
		"Мифическая",
	},
}
local PET_EFFECT = { coins = "petCoins", luck = "luck", openSpeed = "openSpeed" }

-- Captains (stage 3 plan, commit 5.4; readings 6-8): one a rarity a sea
-- from sea 4 -- boatswain, sea wolf, a historical pirate, a creature --
-- and the legendaries' skills of GAME_DESIGN §4 (logic/Captains); seas
-- 8-10 nameless (`future`).
local CAPTAIN_RANK =
	{ "Боцман", "Бывалый боцман", "Морской волк", "Старый морской волк" }
local CAPTAIN_SEA = {
	[4] = { legend = "Чжэн Ши", myth = "Джинн муссона", perks = { fleetPowerMult = 1.05 } },
	[5] = { legend = "Энн Бонни", myth = "Морской змей", perks = { bossDamageMult = 2 } },
	[6] = {
		legend = "Генри Морган",
		myth = "Изумрудный дракон",
		perks = { emeraldCargo = 0.3 },
	},
	[7] = {
		legend = "Чёрная Борода",
		myth = "Ледяной великан",
		perks = { pastSeaSpeed = 1.5 },
	},
}

local function ruleItem(id: string, kind: string, role: string?, rarity: string, seaId: number, name: string?)
	local key = if role ~= nil then role else kind
	local weight = budget.valueWeight[key]
	local hasEffect = weight ~= nil and weight > 0
	-- A boarder's boss damage: the power ladder (the same formula as
	-- logic/Budget.value, which tools/validate checks the items against).
	if key == "boarder" then
		items[id] = {
			id = id,
			kind = kind,
			name = name,
			rarity = rarity,
			seaId = seaId,
			role = role,
			effect = EFFECT.boarder,
			value = budget.bossDamageShare * budget.powerBase[rarity] / budget.powerBase.common,
			power = rulePower(key, rarity, seaId),
			future = if SEAS[seaId].future then true else nil,
		}
		return
	end
	items[id] = {
		id = id,
		kind = kind,
		name = name,
		rarity = rarity,
		seaId = seaId,
		role = role,
		effect = if hasEffect then EFFECT[key] else nil,
		value = if hasEffect then budget.valueBase[rarity] * weight * budget.valueGrowth ^ (seaId - 2) else nil,
		power = rulePower(key, rarity, seaId),
		future = if SEAS[seaId].future then true else nil,
	}
end

-- Whether a sea's eggs hold engines: its class has an engine slot (from
-- sea 7's class on), so no engine drops where nothing can wear it.
local function hasEngines(seaId: number): boolean
	for _, def in config.shipClasses do
		if def.seaId == seaId and (def.slots.engine or 0) > 0 then
			return true
		end
	end
	return false
end

for seaId, sea in SEAS do
	local kinds = { "plank", "mast", "sail", "cannon" }
	if hasEngines(seaId) then
		table.insert(kinds, "engine")
	end
	for index, rarity in RARITIES do
		for _, kind in kinds do
			local ladder = LADDER[kind]
			local names = ladder[seaId]
			local name = if names == nil
				then nil
				elseif index == 1 then names[1]
				else ADJECTIVE[ladder.gender][index] .. " " .. names[2]
			ruleItem(`{kind}_s{seaId}_{rarity}`, kind, nil, rarity, seaId, name)
		end
		for _, role in sea.roles do
			local names = ROLE_NAME[role]
			local name = if sea.tag == nil
				then nil
				elseif index == 1 then `{names[1]} {sea.tag}`
				else `{ADJECTIVE.crew[index]} {names[2]} {sea.tag}`
			ruleItem(`crew_{role}_s{seaId}_{rarity}`, "crew", role, rarity, seaId, name)
		end
	end
	-- Pets (stage 3 plan, commit 5.3; owner's answer 13): one species a sea
	-- from sea 3, six rarities, its bonus by config.pets.bySea.
	local petRole = config.pets.bySea[seaId]
	if petRole ~= nil then
		local species = PET_NAME[seaId]
		for index, rarity in RARITIES do
			local name = if species == nil
				then nil
				elseif index == 1 then species.name
				else PET_ADJECTIVE[species.gender][index] .. " " .. species.lower
			-- The same formula as logic/Budget.value (validate checks it).
			local value = if petRole == "coins"
				then config.pets.coinCap * budget.valueBase[rarity] / budget.valueBase.mythic
				elseif petRole == "luck" then config.pets.luckCap * budget.valueBase[rarity] / budget.valueBase.mythic
				else budget.powerBase[rarity] / budget.powerBase.mythic
			items[`pet_s{seaId}_{rarity}`] = {
				id = `pet_s{seaId}_{rarity}`,
				kind = "pet",
				name = name,
				rarity = rarity,
				seaId = seaId,
				role = petRole,
				effect = PET_EFFECT[petRole],
				value = value,
				power = 0,
				future = if SEAS[seaId].future then true else nil,
			}
		end
	end
	-- Captains (commit 5.4): from sea 4, the same formula as logic/Budget.
	if seaId >= 4 then
		local named = CAPTAIN_SEA[seaId]
		for index, rarity in RARITIES do
			local name = nil
			if named ~= nil and sea.tag ~= nil then
				name = if index <= 4
					then `{CAPTAIN_RANK[index]} {sea.tag}`
					elseif rarity == "legendary" then named.legend
					else named.myth
			end
			items[`captain_s{seaId}_{rarity}`] = {
				id = `captain_s{seaId}_{rarity}`,
				kind = "captain",
				name = name,
				rarity = rarity,
				seaId = seaId,
				effect = "captainMult",
				value = config.captains.topIncome * budget.valueBase[rarity] / budget.valueBase.mythic,
				power = 0,
				perks = if rarity == "legendary" and named ~= nil then table.clone(named.perks) else nil,
				future = if SEAS[seaId].future then true else nil,
			}
		end
	end
	local secretRole = sea.roles[1]
	ruleItem(
		`crew_{secretRole}_s{seaId}_secret`,
		"crew",
		secretRole,
		"secret",
		seaId,
		if sea.tag then `Таинственный {ROLE_NAME[secretRole][2]} {sea.tag}` else nil
	)
end

return items
