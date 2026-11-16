-- The item book in basic eggs (stage 3 plan, commit G; the measure of
-- question 11): how many basic eggs of sea n a player needs to bring
-- sea n's section to 25 / 50 / 75 / 100%, eggs only, no Roblox API.
--
-- Each egg: a rarity by the basic tier's shares at luck 1, an item of the
-- pool's rarity, the golden drop (cfg.eggs.goldenItemChance) a gold copy;
-- the player merges whenever it can (3 normal -> gold, 5 gold -> rainbow,
-- cfg.merge.requirements), so a row is found with its first copy of the
-- tier. The rows the basic egg's pool doesn't hold (the pine, bought at
-- the shipyard) and the start marks (the boat's own gear) count as found
-- from the start; the shipyard's engine of sea 7 is in the basic egg's
-- pool and is counted by eggs. The pity and
-- the secret roll are left out (secrets aren't in the percent).

local Catalog = require("../../src/shared/logic/Catalog")
local Forge = require("../../src/shared/logic/Forge")

local CatalogEggs = {}

CatalogEggs.THRESHOLDS = { 0.25, 0.5, 0.75, 1 }

export type SeaResult = {
	total: number,
	-- eggs[threshold] = the eggs each trial took to reach it (nil: cap).
	eggs: { [number]: { number } },
	capped: { [number]: number },
}

-- `trials` runs of sea `seaId`'s section on its own random stream; a run
-- stops at 100% or at `cap` eggs. With `forge` (commit 5.5) the forge's
-- kind change, free, after every egg: three spare copies of a rarity and
-- variant -- copies of items whose three rows are all found, no captains,
-- normal and gold copies as the merges leave them -- into a row of that
-- rarity and variant not found yet, while there is one. A copy still
-- needed for its own item's merge stays (the merge finds a row too).
function CatalogEggs.run(
	seaId: number,
	trials: number,
	seed: number,
	cap: number,
	cfg,
	itemDefs,
	eggDefs,
	forge: boolean?
): SeaResult
	local egg = eggDefs[`egg_s{seaId}_basic`]
	assert(egg ~= nil, `no basic egg of sea {seaId}`)
	local inPool = {}
	local rarities, cumulative = {}, {}
	local sum = 0
	for _, rarity in cfg.eggs.rarityOrder do
		local list = egg.pool[rarity] or {}
		local chance = cfg.eggs.chances.basic[rarity] or 0
		if #list > 0 and chance > 0 then
			sum += chance
			table.insert(rarities, list)
			table.insert(cumulative, sum)
			for _, itemId in list do
				inPool[itemId] = true
			end
		end
	end
	-- The counted rows: those of pool items are found by eggs, the rest
	-- from the start.
	-- The start marks (sea 1's boat gear) are found from the start too.
	local started = {}
	for _, itemId in cfg.catalog.startMarks do
		started[`{itemId}.normal`] = true
	end
	local total, fromStart = 0, 0
	local counted = {}
	for _, row in Catalog.rows(seaId, itemDefs, cfg) do
		local rowKey = `{row.itemId}.{row.variant}`
		if Catalog.counted(itemDefs[row.itemId], row.variant, cfg) then
			total += 1
			if inPool[row.itemId] and not started[rowKey] then
				counted[rowKey] = true
			else
				fromStart += 1
			end
		end
	end
	-- The kind change's items by rarity (pool items it takes), id order.
	local changeable: { [string]: { string } } = {}
	if forge then
		for _, list in rarities do
			for _, itemId in list do
				if #Forge.kindTargets(itemId, cfg, itemDefs) > 0 then
					local rarity = itemDefs[itemId].rarity
					changeable[rarity] = changeable[rarity] or {}
					table.insert(changeable[rarity], itemId)
				end
			end
		end
		for _, list in changeable do
			table.sort(list)
		end
	end
	-- The kind change's rows (normal and gold) with their rarity, and the
	-- keys built once: the per-egg loop builds no strings.
	local VARIANT_ROWS = { "normal", "gold" }
	local rowOf: { [string]: { [string]: string } } = {}
	local changeRow: { [string]: { rarity: string, variant: string } } = {}
	for rarity, list in changeable do
		for _, itemId in list do
			rowOf[itemId] = {}
			for _, variant in VARIANT_ROWS do
				local rowKey = `{itemId}.{variant}`
				rowOf[itemId][variant] = rowKey
				if counted[rowKey] then
					changeRow[rowKey] = { rarity = rarity, variant = variant }
				end
			end
			rowOf[itemId].rainbow = `{itemId}.rainbow`
		end
	end
	local toGold, toRainbow = cfg.merge.requirements[1], cfg.merge.requirements[2]
	local golden = cfg.eggs.goldenItemChance
	local result: SeaResult = { total = total, eggs = {}, capped = {} }
	for _, threshold in CatalogEggs.THRESHOLDS do
		result.eggs[threshold] = {}
		result.capped[threshold] = 0
	end
	-- math.random on its own seed (as ReferenceModel.makeRng): fast enough
	-- for a few hundred thousand eggs a trial.
	math.randomseed(seed)
	for _ = 1, trials do
		local normals, golds = {}, {}
		local found = fromStart
		local seen = {}
		local nextIndex = 1
		-- Rows the kind change could still give, by rarity and variant.
		local missing: { [string]: { [string]: number } } = {}
		for _, info in changeRow do
			missing[info.rarity] = missing[info.rarity] or { normal = 0, gold = 0 }
			missing[info.rarity][info.variant] += 1
		end
		-- An item whose three rows are found (or out of the percent): its
		-- copies help the book only through the kind change.
		local function spare(itemId: string): boolean
			local rows = rowOf[itemId]
			for _, variant in Catalog.VARIANTS do
				local rowKey = rows[variant]
				if counted[rowKey] and not seen[rowKey] then
					return false
				end
			end
			return true
		end
		local function note(rowKey: string, eggs: number)
			if counted[rowKey] and not seen[rowKey] then
				seen[rowKey] = true
				found += 1
				local info = changeRow[rowKey]
				if info ~= nil then
					missing[info.rarity][info.variant] -= 1
				end
				while
					nextIndex <= #CatalogEggs.THRESHOLDS
					and found >= CatalogEggs.THRESHOLDS[nextIndex] * total - 1e-9
				do
					table.insert(result.eggs[CatalogEggs.THRESHOLDS[nextIndex]], eggs)
					nextIndex += 1
				end
			end
		end
		-- Rows found from the start may pass a threshold already.
		while nextIndex <= #CatalogEggs.THRESHOLDS and found >= CatalogEggs.THRESHOLDS[nextIndex] * total - 1e-9 do
			table.insert(result.eggs[CatalogEggs.THRESHOLDS[nextIndex]], 0)
			nextIndex += 1
		end
		local eggs = 0
		while nextIndex <= #CatalogEggs.THRESHOLDS and eggs < cap do
			eggs += 1
			local roll = math.random() * sum
			local list = rarities[#rarities]
			for index, edge in cumulative do
				if roll < edge then
					list = rarities[index]
					break
				end
			end
			local itemId = list[math.random(1, #list)]
			if math.random() < golden then
				golds[itemId] = (golds[itemId] or 0) + 1
				note(`{itemId}.gold`, eggs)
			else
				normals[itemId] = (normals[itemId] or 0) + 1
				note(`{itemId}.normal`, eggs)
				if normals[itemId] >= toGold then
					normals[itemId] -= toGold
					golds[itemId] = (golds[itemId] or 0) + 1
					note(`{itemId}.gold`, eggs)
				end
			end
			if (golds[itemId] or 0) >= toRainbow then
				golds[itemId] -= toRainbow
				note(`{itemId}.rainbow`, eggs)
			end
			local rarity = itemDefs[itemId].rarity
			local group = forge and changeable[rarity]
			if group then
				for _, variant in VARIANT_ROWS do
					local held = if variant == "normal" then normals else golds
					while missing[rarity] ~= nil and missing[rarity][variant] > 0 do
						local copies, target = 0, nil
						for _, id in group do
							if spare(id) then
								copies += held[id] or 0
							end
							local rowKey = rowOf[id][variant]
							if target == nil and counted[rowKey] and not seen[rowKey] then
								target = id
							end
						end
						if copies < cfg.forge.kindInputs or target == nil then
							break
						end
						-- The most numerous spare copies first.
						for _ = 1, cfg.forge.kindInputs do
							local most, mostId = 0, nil
							for _, id in group do
								if spare(id) and (held[id] or 0) > most then
									most, mostId = held[id], id
								end
							end
							held[mostId :: string] -= 1
						end
						held[target] = (held[target] or 0) + 1
						note(rowOf[target][variant], eggs)
					end
				end
			end
		end
		for index = nextIndex, #CatalogEggs.THRESHOLDS do
			result.capped[CatalogEggs.THRESHOLDS[index]] += 1
		end
	end
	return result
end

return CatalogEggs
