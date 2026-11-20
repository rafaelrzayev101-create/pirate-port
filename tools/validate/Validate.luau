-- Content validator (CLAUDE.md rule 6): checks the data tables in
-- src/shared/data against each other. Returns a list of problems; empty
-- means valid. Run directly with `lune run tools/validate/run.luau`; the
-- test suite (tests/content.spec.luau) also requires it to be empty.

local config = require("../../src/shared/data/config")
local items = require("../../src/shared/data/items")
local eggs = require("../../src/shared/data/eggs")
local strings = require("../../src/shared/data/strings")
local icons = require("../../src/shared/data/icons")
local ProfileSchema = require("../../src/shared/logic/ProfileSchema")
local Voyage = require("../../src/shared/logic/Voyage")
local Budget = require("../../src/shared/logic/Budget")
local Items = require("../../src/shared/logic/Items")
local Tavern = require("../../src/shared/logic/Tavern")
local Boss = require("../../src/shared/logic/Boss")

local Validate = {}

local RARITIES = { "common", "uncommon", "rare", "epic", "legendary", "mythic", "secret" }
local KINDS = {
	plank = true,
	mast = true,
	sail = true,
	engine = true,
	cannon = true,
	crew = true,
	captain = true,
	pet = true,
}
-- The effect each kind (and crew role) may have, stage 3 plan, part 2,
-- decision 2. Cannons and gunners have none: fleet power only.
local EFFECT_OF_KIND =
	{ plank = "cargo", sail = "sailSpeed", mast = "sailBoost", engine = "speed", captain = "captainMult" }
-- The skills a legendary captain may have (stage 3 plan, commit 5.4).
local CAPTAIN_PERKS = { fleetPowerMult = true, bossDamageMult = true, emeraldCargo = true, pastSeaSpeed = true }
local EFFECT_OF_ROLE = { sailor = "cargo", navigator = "speed", cook = "luck", gunner = false, boarder = "bossDamage" }
-- A pet's bonus (its role) and its effect (stage 3 plan, commit 5.3).
local EFFECT_OF_PET = { coins = "petCoins", luck = "luck", openSpeed = "openSpeed" }

local function isRarity(value: any): boolean
	return table.find(RARITIES, value) ~= nil
end

local function isSnakeCase(value: any): boolean
	return type(value) == "string" and string.match(value, "^[a-z][a-z0-9_]*$") ~= nil
end

function Validate.run(): { string }
	local problems = {}
	local function problem(message: string)
		table.insert(problems, message)
	end

	-- Items.
	for key, def in items do
		local where = `items.{key}`
		if def.id ~= key then
			problem(`{where}: id "{tostring(def.id)}" differs from its key`)
		end
		if not isSnakeCase(key) then
			problem(`{where}: id is not snake_case`)
		end
		if not KINDS[def.kind] then
			problem(`{where}: unknown kind {tostring(def.kind)}`)
		end
		-- No item nothing can wear: an engine of a sea whose class has no
		-- engine slot would be a dead find (stage 3 plan, part 5, commit 5.1).
		if def.kind == "engine" then
			local wearable = false
			for _, class in config.shipClasses do
				if class.seaId <= (def.seaId or 0) and (class.slots.engine or 0) > 0 then
					wearable = true
				end
			end
			if not wearable then
				problem(`{where}: an engine of sea {tostring(def.seaId)}, but no class up to it has an engine slot`)
			end
		end
		if not isRarity(def.rarity) then
			problem(`{where}: unknown rarity {tostring(def.rarity)}`)
		end
		if def.future then
			-- Items of the update seas 8-10: numbers only, no name yet.
			if def.name ~= nil then
				problem(`{where}: a future item has no name until its update`)
			end
		elseif type(def.name) ~= "string" or #def.name == 0 then
			problem(`{where}: missing name`)
		end
		if type(def.seaId) ~= "number" or config.seas[def.seaId] == nil then
			problem(`{where}: seaId {tostring(def.seaId)} is not a sea`)
		end
		-- Two numbers (stage 3 plan, part 2, decision 1): power is fleet
		-- power, whole and >= 0 at every merge tier (a fraction would show
		-- up on the card after a merge); the effect comes with a value.
		if type(def.power) ~= "number" or not (def.power >= 0) or def.power == math.huge then
			problem(`{where}: power must be a finite number >= 0`)
		else
			for tier, multiplier in config.merge.powerMultiplier do
				local power = def.power * multiplier
				if power % 1 ~= 0 then
					problem(`{where}: fleet power {power} at merge tier {tier} is not a whole number`)
				end
			end
		end
		local hasValue = type(def.value) == "number" and def.value > 0 and def.value < math.huge
		if (def.effect ~= nil) ~= hasValue then
			problem(`{where}: an effect needs a finite value > 0, and a value needs an effect`)
		end
		if def.effect == nil and def.perks == nil and not (type(def.power) == "number" and def.power > 0) then
			problem(`{where}: does nothing (no fleet power, no effect, no perks)`)
		end
		local allowed
		if def.kind == "crew" then
			if EFFECT_OF_ROLE[def.role] == nil then
				problem(`{where}: crew role {tostring(def.role)} is not sailor, navigator, cook, gunner or boarder`)
			end
			allowed = EFFECT_OF_ROLE[def.role] or nil
		elseif def.kind == "pet" then
			-- Pets (commit 5.3): a bonus of the three, no fleet power, from
			-- sea 3 on; a normal mythic reaches its bonus's cap (reading 3).
			if EFFECT_OF_PET[def.role] == nil then
				problem(`{where}: pet bonus {tostring(def.role)} is not coins, luck or openSpeed`)
			end
			allowed = EFFECT_OF_PET[def.role]
			if def.power ~= 0 then
				problem(`{where}: a pet has no fleet power`)
			end
			if type(def.seaId) == "number" and def.seaId < config.pets.slotsFromSea[1] then
				problem(`{where}: a pet before sea {config.pets.slotsFromSea[1]}, where the first pet slot opens`)
			end
			if def.rarity == "mythic" and type(def.value) == "number" then
				local cap = if def.role == "coins"
					then config.pets.coinCap
					elseif def.role == "luck" then config.pets.luckCap
					else nil
				if cap ~= nil and math.abs(def.value - cap) > 1e-12 then
					problem(`{where}: a normal mythic pet gives {def.value}, not its bonus's cap {cap}`)
				end
			end
		else
			if def.role ~= nil then
				problem(`{where}: only crew have a role`)
			end
			allowed = EFFECT_OF_KIND[def.kind]
		end
		-- Captains (commit 5.4): no fleet power, from sea 4, a normal mythic
		-- x1.5, skills only on the legendaries of seas 4-7, known keys, and
		-- no single find makes the effective power x5.
		if def.kind == "captain" then
			if def.power ~= 0 then
				problem(`{where}: a captain has no fleet power`)
			end
			if type(def.seaId) == "number" and def.seaId < config.tavern.opensAtSea then
				problem(`{where}: a captain before sea {config.tavern.opensAtSea}`)
			end
			if def.rarity == "mythic" and type(def.value) == "number" then
				if math.abs(def.value - config.captains.topIncome) > 1e-12 then
					problem(`{where}: a normal mythic captain gives {def.value}, not {config.captains.topIncome}`)
				end
			end
			if def.perks ~= nil then
				if def.rarity ~= "legendary" or (type(def.seaId) == "number" and def.seaId > config.launchLastSea) then
					problem(`{where}: only the legendaries of seas 4-{config.launchLastSea} have a skill`)
				end
				local strongest = 1
				for skill, value in def.perks do
					if not CAPTAIN_PERKS[skill] then
						problem(`{where}: unknown skill {tostring(skill)}`)
					elseif type(value) ~= "number" or value <= 0 then
						problem(`{where}: skill {skill} must be above 0`)
					elseif skill == "bossDamageMult" or skill == "fleetPowerMult" then
						strongest *= value
					end
				end
				if strongest >= 5 then
					problem(`{where}: its skills make the effective power x{strongest}, a sea's x5 or more`)
				end
			end
		elseif def.perks ~= nil then
			problem(`{where}: only captains have skills`)
		end
		if def.effect ~= nil and def.effect ~= allowed then
			problem(`{where}: a {def.kind} cannot have the {tostring(def.effect)} effect`)
		end
		-- Boss damage (stage 3 plan, part 5, commit 5.2): no single find of
		-- any tier makes the effective power x5 -- a sea's step (owner's
		-- answer 4: one lucky find doesn't replace a sea).
		if def.effect == "bossDamage" and type(def.value) == "number" then
			local strongest = def.value * config.merge.powerMultiplier[#config.merge.powerMultiplier]
			if 1 + strongest >= 5 then
				problem(`{where}: its rainbow copy makes the effective power x{1 + strongest}, a sea's x5 or more`)
			end
		end
	end

	-- Eggs.
	-- Goods only from the shipyard (no `inEggs`: the pine board) are in no
	-- pool and off the budget rule; the engine of sea 7 is in both (5.6b).
	local shopItems = {}
	for _, goods in config.shipyard.goods do
		if not goods.inEggs then
			shopItems[goods.itemId] = true
		end
	end
	for key, egg in eggs do
		local where = `eggs.{key}`
		-- Every egg a player can get has a display name; future eggs none.
		local name = strings.eggs.names[key]
		if egg.future then
			if name ~= nil or egg.inShop then
				problem(`{where}: a future egg has no name and is not in the shop`)
			end
		elseif type(name) ~= "string" or name == "" then
			problem(`{where}: no display name in strings.eggs.names`)
		end
		if egg.id ~= key or not isSnakeCase(key) then
			problem(`{where}: id must equal its key and be snake_case`)
		end
		if config.seas[egg.seaId] == nil then
			problem(`{where}: seaId {tostring(egg.seaId)} is not a sea`)
		end
		local chances = config.eggs.chances[egg.tier]
		if chances == nil then
			problem(`{where}: unknown tier {tostring(egg.tier)}`)
		else
			local sum = 0
			for _, chance in chances do
				sum += chance
			end
			if math.abs(sum - 1) > 1e-9 then
				problem(`{where}: tier {egg.tier} chances sum to {sum}, not 1`)
			end
		end
		if config.eggs.pity[egg.tier] == nil then
			problem(`{where}: no pity settings for tier {tostring(egg.tier)}`)
		end
		for _, rarity in RARITIES do
			local list = egg.pool[rarity]
			if list == nil or #list == 0 then
				problem(`{where}: pool has no {rarity} items`)
			else
				for _, itemId in list do
					local def = items[itemId]
					if def == nil then
						problem(`{where}: pool item {itemId} does not exist`)
					elseif def.rarity ~= rarity then
						problem(`{where}: {itemId} is {def.rarity}, listed as {rarity}`)
					elseif def.kind == "plank" and egg.seaId == 1 then
						-- Owner, stage 2: no boards in sea 1's eggs; boards of
						-- seas 2+ come from their sea's eggs (answer 3).
						problem(`{where}: {itemId} is a board; sea 1's eggs have none`)
					elseif shopItems[itemId] then
						problem(`{where}: {itemId} is sold at the shipyard, never from an egg`)
					elseif def.seaId ~= egg.seaId then
						problem(`{where}: {itemId} is from sea {tostring(def.seaId)}, not this egg's sea`)
					elseif egg.seaId == 1 and def.effect ~= nil then
						-- Stage 3 plan, part 2, decision 3: the free egg at 1:30 is a
						-- sea-1 egg; an income effect would make the first ten
						-- minutes random.
						problem(`{where}: {itemId} has an effect; sea 1's egg items give fleet power only`)
					end
				end
			end
		end
	end

	-- The budget of egg items (GAME_DESIGN §14; stage 3 plan, part 2,
	-- decision 6; owner's answer 4): every egg item lies on the rule --
	-- fleet power in every sea from sea 1 (x5 a sea), the effect's value
	-- from sea 2 (sea 1's egg items have none) -- values and power never
	-- fall with rarity or with the sea, a rainbow copy stays below a plain
	-- copy three rarities up, and the owner's check holds for every egg on
	-- sale.
	local budget = config.budget
	-- The ladder of fleet power (owner's answer 4): x5 a sea, and inside a
	-- sea no rarity above x10 the common one ("one lucky find doesn't
	-- replace a sea"), never falling with rarity.
	if budget.powerGrowth ~= 5 then
		problem(`budget.powerGrowth must be 5 (fleet power x5 a sea), got {tostring(budget.powerGrowth)}`)
	end
	-- Income effects are percents, they don't grow x5 a sea (the same answer).
	if budget.valueGrowth ~= 1 then
		problem(`budget.valueGrowth must be 1 (percents don't grow with the sea), got {tostring(budget.valueGrowth)}`)
	end
	local lowest = budget.powerBase.common
	local stepBelow = nil
	for _, rarity in RARITIES do
		local base = budget.powerBase[rarity]
		if type(base) ~= "number" or type(lowest) ~= "number" or base > 10 * lowest then
			problem(`budget.powerBase.{rarity}: above x10 the common one`)
		elseif stepBelow ~= nil and base < stepBelow then
			problem(`budget.powerBase.{rarity}: below the rarity before it`)
		end
		stepBelow = base
	end
	local byKey: { [string]: { [number]: { [string]: any } } } = {}
	for key, def in items do
		local where = `items.{key}`
		if type(def.seaId) == "number" and KINDS[def.kind] and isRarity(def.rarity) and not shopItems[def.id] then
			local budgetKey = Budget.keyOf(def.kind, def.role)
			if budget.valueWeight[budgetKey] == nil or budget.powerWeight[budgetKey] == nil then
				problem(`{where}: no budget weight for {budgetKey}`)
			else
				if def.seaId >= 2 then
					local value = Budget.value(budgetKey, def.rarity, def.seaId, config)
					local same = if value == nil
						then def.value == nil
						else type(def.value) == "number" and math.abs(def.value - value) <= 1e-12 * value
					if not same then
						problem(`{where}: value {tostring(def.value)} is off the budget rule ({tostring(value)})`)
					end
				end
				local power = Budget.power(budgetKey, def.rarity, def.seaId, config)
				if def.power ~= power then
					problem(`{where}: power {tostring(def.power)} is off the budget rule ({power})`)
				end
				if def.seaId >= 2 then
					byKey[budgetKey] = byKey[budgetKey] or {}
					byKey[budgetKey][def.seaId] = byKey[budgetKey][def.seaId] or {}
					byKey[budgetKey][def.seaId][def.rarity] = def
				end
			end
		end
	end
	-- Never falling: with rarity inside a sea, and with the sea at a rarity
	-- (sea 2 against sea 1 too, for the kinds sea 1 has).
	local seaOne: { [string]: { [string]: any } } = {}
	for _, def in items do
		if def.seaId == 1 and KINDS[def.kind] and isRarity(def.rarity) and not shopItems[def.id] then
			local budgetKey = Budget.keyOf(def.kind, def.role)
			seaOne[budgetKey] = seaOne[budgetKey] or {}
			seaOne[budgetKey][def.rarity] = def
		end
	end
	for budgetKey, seas in byKey do
		for seaId, byRarity in seas do
			local previous = nil
			for _, rarity in RARITIES do
				local def = byRarity[rarity]
				if def ~= nil then
					if previous ~= nil and ((def.value or 0) < (previous.value or 0) or def.power < previous.power) then
						problem(`items.{def.id}: weaker than {previous.id} of a lower rarity`)
					end
					previous = def
					-- The nearest sea before with this kind or role (crew roles
					-- alternate between seas), else sea 1's egg pool.
					local before = nil
					for earlier = seaId - 1, 2, -1 do
						if seas[earlier] ~= nil then
							before = seas[earlier][rarity]
							break
						end
					end
					if before == nil then
						before = (seaOne[budgetKey] or {})[rarity]
					end
					if before ~= nil and ((def.value or 0) < (before.value or 0) or def.power < before.power) then
						problem(`items.{def.id}: weaker than {before.id} of the sea before`)
					end
				end
			end
		end
	end
	for index = 1, #RARITIES - 3 do
		local low, high = budget.valueBase[RARITIES[index]], budget.valueBase[RARITIES[index + 3]]
		if type(low) ~= "number" or type(high) ~= "number" or 20 * low > high + 1e-12 then
			problem(`budget.valueBase: a rainbow {RARITIES[index]} (x20) beats a plain {RARITIES[index + 3]}`)
		end
	end
	-- The owner's check on every pair: an egg of sea s with sea f >= s the
	-- furthest sells at f's price of its tier (answer 2) and is worn on
	-- f's ships (stage 3 plan, «5.5 по ответу 19»).
	local lastSea = math.min(config.launchLastSea, #config.seas)
	for key, egg in eggs do
		if egg.seaId >= 2 and not egg.future then
			for furthest = egg.seaId, lastSea do
				local at = eggs[`egg_s{furthest}_{egg.tier}`]
				if at ~= nil then
					local ratio = Budget.checkRatio(egg, items, config, at)
					if ratio > 1 + 1e-9 then
						problem(
							`eggs.{key}: income a coin {string.format("%.2f", ratio)}x the best first level's with sea {furthest} the furthest (owner's check)`
						)
					end
				end
			end
		end
	end

	-- Pets (commit 5.3): slots open in rising seas, caps above 0, a bonus of
	-- the three for every sea from the first slot's.
	local lastFrom = 0
	for index, fromSea in config.pets.slotsFromSea do
		if type(fromSea) ~= "number" or fromSea <= lastFrom then
			problem(`pets.slotsFromSea[{index}]: {tostring(fromSea)} must rise`)
		end
		lastFrom = if type(fromSea) == "number" then fromSea else lastFrom
	end
	if not (config.pets.coinCap > 0 and config.pets.luckCap > 0) then
		problem("pets: the caps must be above 0")
	end
	for seaId = config.pets.slotsFromSea[1], #config.seas do
		if EFFECT_OF_PET[config.pets.bySea[seaId]] == nil then
			problem(`pets.bySea[{seaId}]: {tostring(config.pets.bySea[seaId])} is not coins, luck or openSpeed`)
		end
	end

	-- The fleet's battle skills (commit 5.4, reading 8): each takes the
	-- strongest worn, so the two strongest together -- Anne Bonny's and
	-- Zheng Shi's -- stay under a sea's x5 ("one find never gives x5").
	local strongestSkill = { bossDamageMult = 1, fleetPowerMult = 1 }
	for _, def in items do
		if def.kind == "captain" and type(def.perks) == "table" then
			for skill in strongestSkill do
				local value = def.perks[skill]
				if type(value) == "number" then
					strongestSkill[skill] = math.max(strongestSkill[skill], value)
				end
			end
		end
	end
	local battle = strongestSkill.bossDamageMult * strongestSkill.fleetPowerMult
	if battle >= 5 then
		problem(`captains: the strongest battle skills together make the effective power x{battle}, a sea's x5 or more`)
	end

	-- The tavern (commit 5.4; reading 10): rarities of the pool, a price for
	-- each; with sea n the furthest, a captain is no better a coin than its
	-- basic egg (seas 4-7), and with the merge's margin (15 copies -> a
	-- rainbow x20) below the best first level; in every sea an offer costs
	-- more than it sells for (no buy-and-sell loop), at its own sea's price,
	-- the lowest it is sold at.
	for _, rarity in config.tavern.rarities do
		local minutes = config.tavern.priceMinutes[rarity]
		if type(minutes) ~= "number" or minutes <= 0 then
			problem(`tavern.priceMinutes.{rarity}: must be above 0`)
		end
	end
	for seaId = config.tavern.opensAtSea, config.launchLastSea do
		local egg = eggs[`egg_s{seaId}_basic`]
		if egg == nil then
			continue
		end
		local eggPerCoin = Budget.eggGain(egg, items, config) / Budget.eggPrice(egg, config)
		local margin = config.merge.powerMultiplier[3] / (config.merge.requirements[1] * config.merge.requirements[2])
		for _, rarity in config.tavern.rarities do
			local def = items[`captain_s{seaId}_{rarity}`]
			local minutes = config.tavern.priceMinutes[rarity]
			if def == nil then
				problem(`tavern: no captain_s{seaId}_{rarity} to offer`)
			elseif type(minutes) == "number" and minutes > 0 then
				local price = Tavern.price(def.id, { seaUnlocked = seaId }, config, items)
				local perCoin = Budget.contribution(def, 0, config, seaId) / price
				if perCoin > eggPerCoin then
					problem(`tavern: a {rarity} captain of sea {seaId} is a better buy a coin than the basic egg`)
				end
				if perCoin * margin > Budget.levelGainPerCoin(seaId, config) then
					problem(`tavern: 15 {rarity} captains of sea {seaId} merged beat the best first level a coin`)
				end
			end
		end
	end

	for seaId = config.tavern.opensAtSea, #config.seas do
		for _, rarity in config.tavern.rarities do
			local itemId = `captain_s{seaId}_{rarity}`
			local minutes = config.tavern.priceMinutes[rarity]
			if items[itemId] ~= nil and type(minutes) == "number" and minutes > 0 then
				local price = Tavern.price(itemId, { seaUnlocked = seaId }, config, items)
				local sold = Items.sellValue(itemId, "normal", config, items)
				if sold >= price then
					problem(`tavern: {itemId} sells for {sold}, its price {price} or more`)
				end
			end
		end
	end

	-- The forge (commit 5.5; owner's answers 15 and 17).
	Validate.forgeProblems(problem)
	Validate.catalogProblems(problem)

	-- Shipyard goods and ship classes.
	for goodsId, goods in config.shipyard.goods do
		if items[goods.itemId] == nil then
			problem(`shipyard.goods.{goodsId}: item {tostring(goods.itemId)} does not exist`)
		end
		-- A fixed price or a price in basic eggs of the furthest sea, never both.
		if (goods.price == nil) == (goods.priceEggs == nil) then
			problem(`shipyard.goods.{goodsId}: exactly one of price and priceEggs`)
		elseif goods.price ~= nil and (type(goods.price) ~= "number" or goods.price <= 0 or goods.price % 1 ~= 0) then
			problem(`shipyard.goods.{goodsId}: price must be a positive whole number`)
		elseif goods.priceEggs ~= nil and (type(goods.priceEggs) ~= "number" or goods.priceEggs <= 0) then
			problem(`shipyard.goods.{goodsId}: priceEggs must be above 0`)
		end
		if goods.inEggs ~= nil and goods.inEggs ~= true then
			problem(`shipyard.goods.{goodsId}: inEggs is true or absent`)
		end
		-- A good "and from eggs" is in its item's sea's pool.
		local inPool = false
		local itemDef = items[goods.itemId]
		local poolEgg = itemDef and eggs[`egg_s{itemDef.seaId}_basic`]
		for _, list in (poolEgg and poolEgg.pool or {}) :: any do
			for _, itemId in list do
				inPool = inPool or itemId == goods.itemId
			end
		end
		if goods.inEggs and not inPool then
			problem(`shipyard.goods.{goodsId}: inEggs, but not in its sea's egg pool`)
		end
		local def = items[goods.itemId]
		if def ~= nil and def.kind ~= "plank" and def.kind ~= "engine" then
			problem(`shipyard.goods.{goodsId}: the shipyard sells boards and engines, not {tostring(def.kind)}`)
		end
		-- A good priced in eggs, in every launch sea from its item's: its
		-- income gain a coin is no more than the basic egg's there, and below
		-- the best first level's (the owner's check, answer 4).
		if def ~= nil and goods.priceEggs ~= nil and def.seaId ~= nil then
			for seaId = def.seaId, config.launchLastSea do
				local egg = eggs[`egg_s{seaId}_basic`]
				if egg == nil then
					continue
				end
				local price = goods.priceEggs * Budget.eggPrice(egg, config)
				local perCoin = Budget.contribution(def, 0) / price
				local eggPerCoin = Budget.eggGain(egg, items, config) / Budget.eggPrice(egg, config)
				if perCoin > eggPerCoin then
					problem(`shipyard.goods.{goodsId}: in sea {seaId} a better buy a coin than the basic egg`)
				end
				if perCoin > Budget.levelGainPerCoin(seaId, config) then
					problem(`shipyard.goods.{goodsId}: in sea {seaId} a better buy a coin than the best first level`)
				end
			end
		end
	end
	-- Ship classes (docs/plans/stage3.md, part 1): one class per sea from
	-- the boat's sea 2 on, prices by the gate rule and a slot ladder that
	-- never shrinks (items stay in their slots on a rebuild); each sea's
	-- class earns more in its sea than the class before it in its own, and
	-- a ship sent past its sea earns no more than at home (below).
	local classBySea: { [number]: string } = {}
	local share = config.shipyard.classPriceShareOfGate
	for classId, def in config.shipClasses do
		local where = `shipClasses.{classId}`
		if not isSnakeCase(classId) then
			problem(`{where}: id is not snake_case`)
		end
		-- Buildings have no data table yet (ShipyardService.addBuilding has
		-- no callers), so only goods can collide with a class id.
		if config.shipyard.goods[classId] ~= nil then
			problem(`{where}: the same id as a shipyard good (both go through Shipyard_Buy)`)
		end
		if type(def.seaId) ~= "number" or config.seas[def.seaId] == nil then
			problem(`{where}: seaId {tostring(def.seaId)} is not a sea`)
		elseif def.seaId < 2 then
			problem(`{where}: seaId {def.seaId} is below the boat's sea 2`)
		elseif classBySea[def.seaId] ~= nil then
			problem(`{where}: sea {def.seaId} already has class {classBySea[def.seaId]}`)
		else
			classBySea[def.seaId] = classId
		end
		if type(def.cargoFactor) ~= "number" or not (def.cargoFactor > 0 and def.cargoFactor < math.huge) then
			problem(`{where}: cargoFactor must be a positive finite number`)
		end
		for kind, count in def.slots do
			if not KINDS[kind] then
				problem(`{where}: unknown slot kind {kind}`)
			end
			if type(count) ~= "number" or count < 1 or count % 1 ~= 0 then
				problem(`{where}: slot count for {kind} must be a positive whole number`)
			end
		end
		local slots = def.slots
		local function within(kind: string, low: number, high: number)
			local count = slots[kind]
			if count == nil or count < low or count > high then
				problem(`{where}: {kind} slots {tostring(count)} outside {low}..{high} (GAME_DESIGN §4)`)
			end
		end
		within("plank", 1, 1)
		-- One engine slot (GAME_DESIGN §4), if any (from sea 7's class).
		if slots.engine ~= nil and slots.engine ~= 1 then
			problem(`{where}: engine slots {tostring(slots.engine)}, one at most (GAME_DESIGN §4)`)
		end
		within("mast", 1, 4)
		within("cannon", 2, 8)
		within("crew", 2, 12)
		if slots.sail ~= slots.mast then
			problem(`{where}: a sail per mast, got {tostring(slots.sail)} sails for {tostring(slots.mast)} masts`)
		end
		local name = strings.shipClasses[classId]
		if def.future then
			if name ~= nil then
				problem(`{where}: a future class has no name until its update`)
			end
		elseif type(name) ~= "string" or name == "" then
			problem(`{where}: no display name in strings.shipClasses`)
		end
		-- The in-sentence names of every class on sale ("Копи на шлюп",
		-- "Перестрой во флагман").
		local onSale = not def.future and classId ~= ProfileSchema.FIRST_SHIP_CLASS
		for _, list in { "shipClassesLower", "shipClassesInto" } do
			local text = strings[list] and strings[list][classId]
			if onSale and (type(text) ~= "string" or text == "") then
				problem(`{where}: no in-sentence name in strings.{list}`)
			elseif not onSale and text ~= nil then
				problem(`{where}: the boat and future classes are never on sale, no strings.{list}`)
			end
		end
		if classId == ProfileSchema.FIRST_SHIP_CLASS then
			if def.seaId ~= 2 or def.cargoFactor ~= 1 or def.price ~= nil or def.future then
				problem(`{where}: the first class is sea 2's, k = 1, no price, not future`)
			end
		elseif type(def.seaId) == "number" and config.seas[def.seaId] ~= nil and def.seaId >= 2 then
			local expected = share * Voyage.gateCost(def.seaId, config)
			if type(def.price) ~= "number" or math.abs(def.price - expected) > 1e-9 * expected then
				problem(`{where}: price {tostring(def.price)} is not {share} x gate {def.seaId} = {expected}`)
			elseif def.price % 1 ~= 0 then
				problem(`{where}: price must be a whole number`)
			end
		end
	end
	for _, list in { "shipClasses", "shipClassesLower", "shipClassesInto" } do
		for classId in strings[list] or {} do
			if config.shipClasses[classId] == nil then
				problem(`strings.{list}.{classId}: no such ship class`)
			end
		end
	end
	if classBySea[2] ~= ProfileSchema.FIRST_SHIP_CLASS then
		problem(`shipClasses: sea 2's class must be the first class {ProfileSchema.FIRST_SHIP_CLASS}`)
	end
	local outEarnsAt: number? = nil
	for seaId = 3, #config.seas do
		local classId, previousId = classBySea[seaId], classBySea[seaId - 1]
		if classId == nil then
			problem(`shipClasses: no class for sea {seaId}`)
		elseif previousId ~= nil then
			local def, previous = config.shipClasses[classId], config.shipClasses[previousId]
			for kind, count in previous.slots do
				if (def.slots[kind] or 0) < count then
					problem(`shipClasses.{classId}: fewer {kind} slots than {previousId}`)
				end
			end
			if def.future and seaId == #config.seas and def.cargoFactor ~= previous.cargoFactor then
				problem(`shipClasses.{classId}: the last sea's k must equal {previousId}'s`)
			end
			-- The rebuild pays (stage 3 plan, part 1, decision 4): in its own
			-- sea a class earns more coins a minute than the class before in
			-- its own, on empty markets: k(n) x base(n) > k(n-1) x base(n-1).
			local ratio = config.seas[seaId].baseValue / config.seas[seaId - 1].baseValue
			if type(def.cargoFactor) == "number" and type(previous.cargoFactor) == "number" then
				if def.cargoFactor * ratio <= previous.cargoFactor then
					problem(`shipClasses.{classId}: earns no more in sea {seaId} than {previousId} in its own sea`)
				end
			end
			-- Sent one sea past its own, a class earns no more coins than at
			-- home (owner's answer 1): olderClassFactor x base ratio <= 1.
			if config.economy.olderClassFactor * ratio > 1 + 1e-9 and outEarnsAt == nil then
				outEarnsAt = seaId
			end
		end
	end

	if outEarnsAt ~= nil then
		problem(`economy.olderClassFactor: a ship sent to sea {outEarnsAt} would out-earn its own sea`)
	end

	-- Seas: one unique resource each, with a display name.
	local seenResources = {}
	for seaId, sea in config.seas do
		if not isSnakeCase(sea.resourceId) then
			problem(`seas[{seaId}]: resourceId missing or not snake_case`)
		elseif seenResources[sea.resourceId] then
			problem(`seas[{seaId}]: resource {sea.resourceId} already used by sea {seenResources[sea.resourceId]}`)
		else
			seenResources[sea.resourceId] = seaId
		end
		if strings.resources[sea.resourceId] == nil then
			problem(`seas[{seaId}]: no display name for {tostring(sea.resourceId)}`)
		end
		if strings.seaNames[seaId] == nil then
			problem(`seas[{seaId}]: no display name`)
		end
		if sea.marketScope ~= "server" and sea.marketScope ~= "player" then
			problem(`seas[{seaId}]: marketScope must be "server" or "player", got {tostring(sea.marketScope)}`)
		end
	end

	-- The launch's last sea (owner's answer 5): a whole sea number from 2
	-- up to the last configured sea; its next sea has a name for the
	-- closed gate's sign.
	local last = config.launchLastSea
	if type(last) ~= "number" or last % 1 ~= 0 or last < 2 or last > #config.seas then
		problem(`launchLastSea must be a whole sea number in 2..{#config.seas}, got {tostring(last)}`)
	else
		if last < #config.seas and strings.seaNames[last + 1] == nil then
			problem(`launchLastSea: sea {last + 1} (the closed gate) has no display name`)
		end
		-- Every sea up to it is playable: no `future` class, egg or item
		-- (they have no names until their update), so raising
		-- launchLastSea never opens a sea of nameless content.
		for classId, def in config.shipClasses do
			if def.future and def.seaId <= last then
				problem(`shipClasses.{classId}: future, but sea {def.seaId} is within launchLastSea {last}`)
			end
		end
		for eggId, egg in eggs do
			if egg.future and egg.seaId <= last then
				problem(`eggs.{eggId}: future, but sea {egg.seaId} is within launchLastSea {last}`)
			end
		end
		for itemId, def in items do
			if def.future and def.seaId <= last then
				problem(`items.{itemId}: future, but sea {def.seaId} is within launchLastSea {last}`)
			end
		end
	end

	-- First-entry events (SPEC_SYSTEMS §6.4; stage 3 plan, part 3,
	-- decision 2; owner's answer 6): sea 1 has none, seas 2-7 have one, each names an event of config.seaEvents with a reward
	-- the game can grant, a card title and, for a boost, a profile field.
	local template = ProfileSchema.template()
	local REWARD_KINDS = { coins = true, randomItem = true, boost = true }
	if config.seas[1].firstEntryEvent ~= nil then
		problem("seas[1]: sea 1 has no first-entry event (its first voyage is the game's start)")
	end
	local usedEvents = {}
	for seaId, sea in config.seas do
		local eventId = sea.firstEntryEvent
		if eventId == nil and seaId >= 2 and seaId <= 7 then
			problem(`seas[{seaId}]: no firstEntryEvent`)
		end
		if eventId ~= nil then
			if usedEvents[eventId] ~= nil then
				problem(`seas[{seaId}]: firstEntryEvent {eventId} also in sea {usedEvents[eventId]}`)
			end
			usedEvents[eventId] = seaId
			local def = config.seaEvents[eventId]
			if def == nil then
				problem(`seas[{seaId}]: firstEntryEvent {eventId} is not in config.seaEvents`)
			end
			if strings.chests.names[eventId] == nil then
				problem(`seas[{seaId}]: no card title strings.chests.names.{eventId}`)
			end
			if config.seas[seaId + 1] == nil or config.seas[seaId + 1].gateCostToEnter == nil then
				problem(`seas[{seaId}]: no next gate for the event's share`)
			end
		end
	end
	for eventId, def in config.seaEvents do
		local where = `seaEvents.{eventId}`
		local reward = def.reward or {}
		if usedEvents[eventId] == nil then
			problem(`{where}: no sea uses it`)
		end
		if not REWARD_KINDS[reward.kind] then
			problem(`{where}: reward kind {tostring(reward.kind)} is not one the game grants`)
		elseif reward.kind == "coins" then
			-- Exactly one size: a share of the next gate, or V of a chest not
			-- from a voyage (the golden galleon).
			local byShare = type(reward.nextGateShare) == "number"
				and reward.nextGateShare > 0
				and reward.nextGateShare < 1
			local byChest = reward.offVoyageChest == true
			if reward.offVoyageChest ~= nil and not byChest then
				problem(`{where}: offVoyageChest must be true or absent`)
			end
			if byShare == byChest or (reward.nextGateShare ~= nil and not byShare) then
				problem(`{where}: coins need exactly one of nextGateShare in (0, 1) or offVoyageChest = true`)
			end
		elseif reward.kind == "randomItem" then
			if not isRarity(reward.minRarity) then
				problem(`{where}: randomItem needs a minRarity`)
			end
		elseif reward.kind == "boost" then
			if template.boosts[reward.boost] == nil or strings.boosts[reward.boost] == nil then
				problem(`{where}: boost {tostring(reward.boost)} has no profile field or bar line`)
			end
			if strings.chests[reward.boost] == nil and reward.boost ~= "luck" and reward.boost ~= "coins" then
				problem(`{where}: boost {tostring(reward.boost)} has no card line`)
			end
			-- Whole: the bar and the card print it with %d.
			if type(reward.mult) ~= "number" or reward.mult <= 1 or reward.mult % 1 ~= 0 then
				problem(`{where}: boost mult must be a whole number above 1`)
			end
			-- The aurora's rise must leave "nothing" a chance (VoyageEvents.chances).
			local chances = config.voyage.eventChances
			if
				reward.boost == "aurora"
				and type(reward.mult) == "number"
				and (reward.mult - 1) * (chances.golden_mutation + chances.rainbow_mutation) > chances.nothing
			then
				problem(`{where}: aurora mult leaves no chance for nothing`)
			end
			-- Timed, or (the aurora: its profile field counts departures) a
			-- whole number of the fleet's next departures.
			local field = template.boosts[reward.boost]
			if field ~= nil and field.departuresLeft ~= nil then
				local departures = reward.departures
				if type(departures) ~= "number" or departures < 1 or departures % 1 ~= 0 or reward.durationMinutes then
					problem(`{where}: a departures boost needs whole departures >= 1 and no durationMinutes`)
				end
			elseif type(reward.durationMinutes) ~= "number" or reward.durationMinutes <= 0 or reward.departures then
				problem(`{where}: boost needs durationMinutes`)
			end
		end
	end

	-- The server's storms (stage 4 plan, S1; SPEC_SYSTEMS §8): positive
	-- minutes, min <= max, a storm shorter than the shortest interval (no
	-- two at once), a multiplier of at least 1 -- and the worst product of
	-- the multipliers (a storm over the aurora) leaves "nothing" a chance
	-- (VoyageEvents.chances asserts the same at every roll).
	-- The market event (stage 4 plan, M2): a positive interval, a length
	-- shorter than it (one event's state at a time), a whole multiplier of
	-- at least 1 (the banner and the pill print it with %d); 0 minutes
	-- would spin Market.advanceEvent for ever.
	local marketEvent = config.market and config.market.event
	if type(marketEvent) ~= "table" then
		problem("config.market.event is missing")
	else
		local every, length, mult = marketEvent.everyMinutes, marketEvent.durationMinutes, marketEvent.multiplier
		if type(every) ~= "number" or not (every > 0 and every < math.huge) then
			problem("market.event.everyMinutes must be a positive number")
		elseif type(length) ~= "number" or not (length > 0 and length < every) then
			problem("market.event.durationMinutes must be positive and shorter than everyMinutes")
		end
		if type(mult) ~= "number" or mult < 1 or mult % 1 ~= 0 then
			problem("market.event.multiplier must be a whole number of at least 1")
		end
	end

	local storms = config.storms
	if type(storms) ~= "table" then
		problem("config.storms is missing")
	else
		for _, key in { "everyMinMinutes", "everyMaxMinutes", "durationMinutes", "eventMult" } do
			local value = storms[key]
			if type(value) ~= "number" or not (value > 0 and value < math.huge) then
				problem(`storms.{key} must be a positive number`)
			end
		end
		if
			type(storms.everyMinMinutes) == "number"
			and type(storms.everyMaxMinutes) == "number"
			and type(storms.durationMinutes) == "number"
		then
			if storms.everyMinMinutes > storms.everyMaxMinutes then
				problem("storms.everyMinMinutes must not exceed everyMaxMinutes")
			end
			if storms.durationMinutes >= storms.everyMinMinutes then
				problem("storms.durationMinutes must be shorter than everyMinMinutes: two storms would overlap")
			end
		end
		if type(storms.eventMult) == "number" then
			-- Whole: the banner prints it with %d.
			if storms.eventMult < 1 or storms.eventMult % 1 ~= 0 then
				problem("storms.eventMult must be a whole number of at least 1")
			end
			local worstMutation = 1
			for _, def in config.seaEvents do
				local reward = def.reward
				if reward ~= nil and reward.boost == "aurora" and type(reward.mult) == "number" then
					worstMutation = math.max(worstMutation, reward.mult)
				end
			end
			local chances = config.voyage.eventChances
			local others = 0
			for outcome, chance in chances do
				if outcome == "golden_mutation" or outcome == "rainbow_mutation" then
					others += chance * worstMutation
				elseif outcome ~= "nothing" then
					others += chance
				end
			end
			if others * storms.eventMult > 1 then
				problem(
					`storms.eventMult {storms.eventMult} over the aurora x{worstMutation} leaves no chance for nothing ({others * storms.eventMult})`
				)
			end
		end
	end

	-- The warehouse by the furthest sea (owner's answer 8; commit F): a
	-- whole capacity for every sea, none under the base, none smaller than
	-- the sea before (a gate never shrinks it), sea 10 as sea 9.
	local warehouse = config.warehouse
	local bySea = warehouse.capacityBySea
	if type(bySea) ~= "table" or #bySea ~= #config.seas then
		problem(`warehouse.capacityBySea must give each of the {#config.seas} seas a capacity`)
	else
		for seaId, capacity in bySea do
			if type(capacity) ~= "number" or capacity % 1 ~= 0 or capacity < warehouse.capacityPerResource then
				problem(`warehouse.capacityBySea[{seaId}] must be a whole number >= {warehouse.capacityPerResource}`)
			elseif seaId > 1 and type(bySea[seaId - 1]) == "number" and capacity < bySea[seaId - 1] then
				problem(`warehouse.capacityBySea[{seaId}] is smaller than sea {seaId - 1}'s: a gate never shrinks it`)
			end
		end
		if bySea[#bySea] ~= bySea[#bySea - 1] then
			problem("warehouse.capacityBySea: sea 10 takes sea 9's (the reference runs to sea 9)")
		end
	end

	-- Bosses (GAME_DESIGN §6; owner's answer 7): every sea 2 up to the
	-- launch's last has one boss of its own, named, with a chest title; the
	-- battle lasts 3-5 s; the requirement is a whole number above 0; no
	-- boss can open in the first ten minutes; the first win's find exists
	-- in the sea's basic egg pool.
	local rules = config.bossRules
	if type(rules) ~= "table" or type(rules.openAfterSeaTimes) ~= "number" or rules.openAfterSeaTimes <= 0 then
		problem("bossRules.openAfterSeaTimes must be a number above 0")
	elseif not isRarity(rules.firstWinRarity) then
		problem("bossRules.firstWinRarity must be a rarity")
	elseif type(rules.repeatIncomeMinutes) ~= "number" or rules.repeatIncomeMinutes <= 0 then
		problem("bossRules.repeatIncomeMinutes must be a number above 0")
	else
		-- A goal bar's short name is for a real boss: a mistyped key would
		-- fall back to the long name, 12 px on a phone (commit E).
		for bossId, name in strings.bosses.goalNames or {} do
			if config.bosses[bossId] == nil then
				problem(`strings.bosses.goalNames.{bossId}: not a boss in config.bosses`)
			elseif type(name) ~= "string" or name == "" then
				problem(`strings.bosses.goalNames.{bossId}: must be a name`)
			end
		end
		local bossSea = {}
		for bossId, def in config.bosses do
			local where = `bosses.{bossId}`
			if strings.bosses.names[bossId] == nil then
				problem(`{where}: no name in strings.bosses.names`)
			end
			if strings.chests.names[`{bossId}_chest`] == nil then
				problem(`{where}: no chest title strings.chests.names.{bossId}_chest`)
			end
			for _, field in { "hp", "volleys" } do
				local value = def[field]
				if type(value) ~= "number" or value < 1 or value % 1 ~= 0 then
					problem(`{where}: {field} must be a whole number >= 1`)
				end
			end
			if type(def.battleSeconds) ~= "number" or def.battleSeconds < 3 or def.battleSeconds > 5 then
				problem(`{where}: battleSeconds must be 3-5 (owner's answer 7)`)
			end
			if def.seaId ~= nil then
				bossSea[bossId] = def.seaId
				local sea = config.seas[def.seaId]
				if sea == nil or sea.bossId ~= bossId then
					problem(`{where}: seas[{tostring(def.seaId)}].bossId is not {bossId}`)
				else
					local need = Boss.requiredPower(def, config, items)
					if need <= 0 or need % 1 ~= 0 then
						problem(`{where}: requirement {need} must be a whole number above 0`)
					end
					local minutes = config.seas[def.seaId + 1] and config.seas[def.seaId + 1].gateTimeMinutesRef
					local earliest = math.max(def.notBeforeSeconds or 0, rules.openAfterSeaTimes * (minutes or 0) * 60)
					if earliest < config.ftue.quietEvents.untilSeconds then
						problem(`{where}: could open at {earliest} s of play, inside the first ten minutes`)
					end
					local egg = eggs[`egg_s{def.seaId}_basic`]
					local pool = egg and egg.pool[rules.firstWinRarity]
					if pool == nil or #pool == 0 then
						problem(`{where}: the sea's basic egg has no {rules.firstWinRarity} find for the first win`)
					end
				end
			end
		end
		for seaId = 2, math.min(config.launchLastSea, #config.seas) do
			local bossId = config.seas[seaId].bossId
			if bossId == nil or bossSea[bossId] ~= seaId then
				problem(`seas[{seaId}]: no boss of its own (bossId)`)
			end
		end
		if strings.chests.names.boss_repeat_chest == nil then
			problem("no chest title strings.chests.names.boss_repeat_chest")
		end
	end

	-- Gifts for play time (SPEC_ENGAGEMENT §3.1; stage 3 plan, part 6,
	-- task 1): minutes strictly growing, known kinds with finite positive
	-- numbers, egg tiers and chests that exist.
	local function positive(value: any): boolean
		return type(value) == "number" and value == value and value > 0 and value < math.huge
	end
	if not positive(config.voyage.offVoyageChestMinutes) then
		problem("voyage.offVoyageChestMinutes must be a positive number")
	end
	local lastMinutes = 0
	for index, gift in config.timeGifts do
		local where = `timeGifts[{index}]`
		if not positive(gift.minutes) or gift.minutes <= lastMinutes then
			problem(`{where}: minutes must grow strictly`)
		end
		lastMinutes = if positive(gift.minutes) then gift.minutes else lastMinutes
		if gift.kind == "coins" then
			if not positive(gift.minutesOfIncome) then
				problem(`{where}: coins need minutesOfIncome > 0`)
			end
		elseif gift.kind == "egg" then
			if config.eggs.tierPriceMultiplier[gift.tier] == nil then
				problem(`{where}: unknown egg tier {tostring(gift.tier)}`)
			end
			if not positive(gift.count) or gift.count % 1 ~= 0 then
				problem(`{where}: egg count must be a whole number >= 1`)
			end
		elseif gift.kind == "luck_boost" then
			if not positive(gift.multiplier) or not positive(gift.durationMinutes) then
				problem(`{where}: luck boost needs multiplier and durationMinutes > 0`)
			end
		elseif gift.kind == "chest" then
			if config.voyage.chestContents[gift.chestId] == nil then
				problem(`{where}: unknown chest {tostring(gift.chestId)}`)
			end
		else
			problem(`{where}: unknown kind {tostring(gift.kind)}`)
		end
	end

	-- Icon ids: empty (no icon yet) or an uploaded image; every icon the
	-- interface asks for is present.
	for _, name in { "shipyard", "eggs", "inventory", "coin" } do
		if icons[name] == nil then
			problem(`icons.{name} is missing (use "" for no icon yet)`)
		end
	end
	for name, id in icons do
		if type(id) ~= "string" or (id ~= "" and string.match(id, "^rbxassetid://%d+$") == nil) then
			problem(`icons.{name}: "{tostring(id)}" is neither "" nor rbxassetid://<digits>`)
		end
	end

	return problems
end

-- The forge (commit 5.5; owner's answers 15 and 17; stage 3 plan,
-- answers 11-16 reading 11):
--   * its config: a gate it opens at, a top rarity of the ladder, a price
--     above 0, at least two copies a kind change;
--   * one item a sea, kind, role and rarity (Forge.rarityTarget's index);
--   * a rarity up a coin no better than the best first level (the owner's
--     check, answers 3-4) for every item of sea s <= the furthest sea f,
--     f from the forge's gate to the launch's last sea, every variant --
--     the gain is the target's share of a ship's income over the copy's
--     (it could be worn as it is), the variant's merge tier on both;
--   * a rarity up costs more than the sale gains (no buy-and-sell loop),
--     at the lowest price the item meets (f = its sea or the forge's gate).
-- The owner's egg check with the free kind change and the slot limit is a
-- simulation (tools/sim/EggStream, a section of RunAll; owner's answer 19).
-- The book's section rewards (stage 3 plan, commits H and I): thresholds
-- rising, a share for each; the cosmetics on thresholds, of the three
-- kinds; the first threshold above every section's share found from the
-- start (else a reward at 0:00); the cap's share in (0, 1] and its table a
-- whole positive number for every launch sea and threshold; a section's
-- coins never fall from one threshold to the next. The table's numbers are
-- RunAll's to check (CatalogCaps re-derives them).
function Validate.catalogProblems(problem: (string) -> ())
	local Catalog = require("../../src/shared/logic/Catalog")
	local CatalogRewards = require("../../src/shared/logic/CatalogRewards")
	local rewards = config.catalog.rewards
	local last = 0
	for index, pct in rewards.thresholds do
		if type(pct) ~= "number" or pct <= last or pct > 100 then
			problem(`catalog.rewards.thresholds[{index}]: {tostring(pct)} must rise to 100 at most`)
		end
		last = if type(pct) == "number" then pct else last
		if type(rewards.gateShare[index]) ~= "number" or rewards.gateShare[index] <= 0 then
			problem(`catalog.rewards.gateShare[{index}]: a share above 0 for each threshold`)
		end
	end
	local kinds = { flags = true, titles = true, figureheads = true }
	for pct, kind in rewards.cosmetics do
		if table.find(rewards.thresholds, pct) == nil then
			problem(`catalog.rewards.cosmetics[{tostring(pct)}]: not a threshold`)
		end
		if not kinds[kind] then
			problem(`catalog.rewards.cosmetics[{tostring(pct)}]: {tostring(kind)} is not flags, titles or figureheads`)
		end
	end
	if type(rewards.eggCostShare) ~= "number" or rewards.eggCostShare <= 0 or rewards.eggCostShare > 1 then
		problem("catalog.rewards.eggCostShare: in (0, 1]")
	end
	local started = {}
	for _, itemId in config.catalog.startMarks do
		started[itemId] = true
	end
	for seaId = 1, config.launchLastSea do
		local found, total = 0, 0
		for _, row in Catalog.rows(seaId, items, config) do
			if Catalog.counted(items[row.itemId], row.variant, config) then
				total += 1
				found += if started[row.itemId] then 1 else 0
			end
		end
		if total > 0 and found * 100 >= rewards.thresholds[1] * total then
			problem(`catalog: sea {seaId}'s start marks ({found} of {total}) reach the first threshold`)
		end
		local caps = rewards.eggCapCoins[seaId]
		local before = 0
		for index in rewards.thresholds do
			local cap = caps and caps[index]
			if type(cap) ~= "number" or cap <= 0 or cap % 1 ~= 0 then
				problem(`catalog.rewards.eggCapCoins[{seaId}][{index}]: a whole number above 0`)
			end
			local coins = CatalogRewards.coins(seaId, index, config)
			if coins < before then
				problem(`catalog: sea {seaId}'s threshold {index} pays {coins}, less than the one before ({before})`)
			end
			before = coins
		end
	end
	Validate.masterProblems(problem)
end

-- The «Мастер коллекции» track (stage 3 plan, commit J): thresholds rising
-- in (0, 100], each with a cosmetic (the track pays no coins: a threshold
-- without one would be empty), every cosmetic kind -- the main track's
-- too -- on cfg.catalog.cosmeticKinds; `announce` a boolean; the titles
-- of all three kinds and the seas' genitive names for every launch sea,
-- 34 characters at most (the board over the head: 460 px at 18 px).
local TITLE_CHARACTERS = 34
function Validate.masterProblems(problem: (string) -> ())
	local catalog = config.catalog
	local master = catalog.master
	local known = {}
	for _, kind in catalog.cosmeticKinds do
		known[kind] = true
	end
	for pct, kind in catalog.rewards.cosmetics do
		if not known[kind] then
			problem(`catalog.rewards.cosmetics[{tostring(pct)}]: {tostring(kind)} is not in catalog.cosmeticKinds`)
		end
	end
	local last = 0
	for index, pct in master.thresholds do
		if type(pct) ~= "number" or pct <= last or pct > 100 then
			problem(`catalog.master.thresholds[{index}]: {tostring(pct)} must rise to 100 at most`)
		end
		last = if type(pct) == "number" then pct else last
		if master.cosmetics[pct] == nil then
			problem(`catalog.master.thresholds[{index}]: {tostring(pct)}% has no cosmetic (the track pays no coins)`)
		end
	end
	for pct, kind in master.cosmetics do
		if table.find(master.thresholds, pct) == nil then
			problem(`catalog.master.cosmetics[{tostring(pct)}]: not a threshold`)
		end
		if not known[kind] then
			problem(`catalog.master.cosmetics[{tostring(pct)}]: {tostring(kind)} is not in catalog.cosmeticKinds`)
		end
	end
	if not known[master.secretCosmetic] then
		problem(`catalog.master.secretCosmetic: {tostring(master.secretCosmetic)} is not in catalog.cosmeticKinds`)
	end
	if type(master.announce) ~= "boolean" then
		problem("catalog.master.announce: true or false")
	end
	for _, list in { "titles", "masterTitles", "secretTitles", "seaGenitive" } do
		for seaId = 1, config.launchLastSea do
			local text = strings.catalog[list] and strings.catalog[list][seaId]
			if type(text) ~= "string" or text == "" then
				problem(`strings.catalog.{list}[{seaId}]: no text`)
			elseif list ~= "seaGenitive" and (utf8.len(text) or 0) > TITLE_CHARACTERS then
				problem(`strings.catalog.{list}[{seaId}]: «{text}» is over {TITLE_CHARACTERS} characters`)
			end
		end
	end
end

function Validate.forgeProblems(problem: (string) -> ())
	local Forge = require("../../src/shared/logic/Forge")
	local forge = config.forge
	if type(forge.opensAtSea) ~= "number" or forge.opensAtSea < 2 or forge.opensAtSea > config.launchLastSea then
		problem(`forge.opensAtSea: a gate of the launch's seas`)
	end
	if table.find(config.eggs.rarityOrder, forge.topRarity) == nil then
		problem(`forge.topRarity: {tostring(forge.topRarity)} is not on the rarity ladder`)
		-- The checks below climb that ladder.
		return
	end
	if type(forge.rarityPriceEggs) ~= "number" or forge.rarityPriceEggs <= 0 then
		problem("forge.rarityPriceEggs: must be above 0")
	end
	if type(forge.kindInputs) ~= "number" or forge.kindInputs < 2 or forge.kindInputs % 1 ~= 0 then
		problem("forge.kindInputs: a whole number, 2 or more")
	end
	local seen = {}
	for itemId, def in items do
		if not def.future and def.seaId ~= nil then
			local key = `{def.seaId}|{def.kind}|{def.role or "-"}|{def.rarity}`
			if seen[key] ~= nil then
				problem(`items: {seen[key]} and {itemId} share sea, kind, role and rarity (the forge's step)`)
			end
			seen[key] = itemId
		end
	end

	local function tierOf(variant: string): number
		return config.merge.powerMultiplier[table.find(Items.VARIANTS, variant) :: number]
	end
	-- An item's share worn on the furthest sea's ships: its mast boosts the
	-- sails of that sea's class, its captain sails there (as Budget.eggGain
	-- with `at`; stage 3 plan, «5.5 по ответу 19»).
	local function shareOf(itemId: string, furthest: number): number
		local def = items[itemId]
		local egg = eggs[`egg_s{furthest}_basic`]
		local sailUpper = if egg ~= nil then Budget.sailUpper(egg, items, config) else 0
		return Budget.contribution(def, sailUpper, config, furthest)
	end
	local worst = { ratio = 0, label = "" }
	for itemId, def in items do
		local target = Forge.rarityTarget(itemId, config, items)
		if target ~= nil and def.seaId <= math.min(config.launchLastSea, #config.seas) then
			for _, variant in Items.VARIANTS do
				local lowest = math.max(def.seaId, forge.opensAtSea)
				local cheapest = Forge.rarityPrice(itemId, variant, { seaUnlocked = lowest }, config, items) :: number
				local sold = Items.sellValue(target, variant, config, items)
					- Items.sellValue(itemId, variant, config, items)
				if sold >= cheapest then
					problem(
						`forge: {itemId} ({variant}) up a rarity sells for {sold} more, its price {cheapest} or less`
					)
				end
				for furthest = lowest, math.min(config.launchLastSea, #config.seas) do
					local gain = shareOf(target, furthest) - shareOf(itemId, furthest)
					local price =
						Forge.rarityPrice(itemId, variant, { seaUnlocked = furthest }, config, items) :: number
					local ratio = gain * tierOf(variant) / price / Budget.levelGainPerCoin(furthest, config)
					if ratio > worst.ratio then
						worst = { ratio = ratio, label = `{itemId} ({variant}) in sea {furthest}` }
					end
					if ratio > 1 then
						problem(
							`forge: {itemId} ({variant}) up a rarity in sea {furthest} beats the best first level a coin (x{string.format(
								"%.2f",
								ratio
							)})`
						)
					end
				end
			end
		end
	end
	Validate.forgeWorstRarity = worst
end

return Validate
