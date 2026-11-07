-- Content validator (CLAUDE.md rule 6): checks the data tables in
-- src/shared/data against each other. Returns a list of problems; empty
-- means valid. Run directly with `lune run tools/validate/run.luau`; the
-- test suite (tests/content.spec.luau) also requires it to be empty.

local config = require("../../src/shared/data/config")
local items = require("../../src/shared/data/items")
local eggs = require("../../src/shared/data/eggs")
local strings = require("../../src/shared/data/strings")
local icons = require("../../src/shared/data/icons")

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
local EFFECTS = { cargo = true, fleetPower = true }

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
		if not isRarity(def.rarity) then
			problem(`{where}: unknown rarity {tostring(def.rarity)}`)
		end
		if type(def.name) ~= "string" or #def.name == 0 then
			problem(`{where}: missing name`)
		end
		if type(def.seaId) ~= "number" or config.seas[def.seaId] == nil then
			problem(`{where}: seaId {tostring(def.seaId)} is not a sea`)
		end
		if not EFFECTS[def.effect] then
			problem(`{where}: effect must be "cargo" or "fleetPower"`)
		end
		if (def.kind == "plank") ~= (def.effect == "cargo") then
			problem(`{where}: boards (and only boards) have the cargo effect`)
		end
		if type(def.power) ~= "number" or not (def.power > 0) or def.power == math.huge then
			problem(`{where}: power must be a positive finite number`)
		elseif def.effect == "fleetPower" then
			-- Whole numbers at every merge tier, or a fraction would show
			-- up on the card after a merge.
			for tier, multiplier in config.merge.powerMultiplier do
				local power = def.power * multiplier
				if power % 1 ~= 0 then
					problem(`{where}: fleet power {power} at merge tier {tier} is not a whole number`)
				end
			end
		end
	end

	-- Eggs.
	for key, egg in eggs do
		local where = `eggs.{key}`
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
					elseif def.kind == "plank" then
						problem(`{where}: {itemId} is a board; boards never come from eggs`)
					end
				end
			end
		end
	end

	-- Shipyard goods and ship classes.
	for goodsId, goods in config.shipyard.goods do
		if items[goods.itemId] == nil then
			problem(`shipyard.goods.{goodsId}: item {tostring(goods.itemId)} does not exist`)
		end
		if type(goods.price) ~= "number" or goods.price <= 0 or goods.price % 1 ~= 0 then
			problem(`shipyard.goods.{goodsId}: price must be a positive whole number`)
		end
	end
	for class, def in config.ships do
		for kind, count in def.slots do
			if not KINDS[kind] then
				problem(`ships.{class}: unknown slot kind {kind}`)
			end
			if type(count) ~= "number" or count < 1 or count % 1 ~= 0 then
				problem(`ships.{class}: slot count for {kind} must be a positive whole number`)
			end
		end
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

return Validate
