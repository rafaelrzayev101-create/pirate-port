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

local CatalogEggs = {}

CatalogEggs.THRESHOLDS = { 0.25, 0.5, 0.75, 1 }

export type SeaResult = {
	total: number,
	-- eggs[threshold] = the eggs each trial took to reach it (nil: cap).
	eggs: { [number]: { number } },
	capped: { [number]: number },
}

-- `trials` runs of sea `seaId`'s section on its own random stream; a run
-- stops at 100% or at `cap` eggs.
function CatalogEggs.run(seaId: number, trials: number, seed: number, cap: number, cfg, itemDefs, eggDefs): SeaResult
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
		local function note(rowKey: string, eggs: number)
			if counted[rowKey] and not seen[rowKey] then
				seen[rowKey] = true
				found += 1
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
		end
		for index = nextIndex, #CatalogEggs.THRESHOLDS do
			result.capped[CatalogEggs.THRESHOLDS[index]] += 1
		end
	end
	return result
end

return CatalogEggs
