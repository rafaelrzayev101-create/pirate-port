-- The item book in basic eggs (stage 3 plan, commit G, the measure of
-- question 11; commit I: a section counts its normal rows of rarities
-- common .. legendary): how many basic eggs of sea n bring sea n's section
-- to each threshold of cfg.catalog.rewards.thresholds, eggs only, no
-- Roblox API.
--
-- A counted row is found by its first normal copy: a golden drop gives a
-- gold copy, and a merge makes gold, never a normal row. The rows the
-- basic egg's pool doesn't hold (the pine, bought at the shipyard) and the
-- start marks (the boat's own gear) count as found from the start. The
-- pity and the secret roll are left out (secrets aren't in the percent).
--
-- With `forge` the kind change, lazily (plan, reading 8): normal copies
-- aren't merged, a mark stays after its copy is spent, so a rarity's
-- copies of its non-captain items reach min(N, d + max(0, floor((m - 1) /
-- (k - 1)))) rows -- N items, d of them found, m copies, k =
-- cfg.forge.kindInputs: k copies make one new row, the result a spare copy
-- for the next -- and a threshold counts
-- once that many rows are reachable (a greedy change can lose its copies
-- to a target that drops by itself later). Captains are found by drops
-- only (Forge.kindTargets leaves them out).
--
-- `CatalogEggs.expected` is the same measure's exact expectation (the cap
-- of a threshold's coins, reading 8): Poissonized, a row's first normal
-- copy comes at rate q = P(rarity) / pool items x (1 - golden) a basic
-- egg, the rarities are independent, and E[eggs to K rows] = integral of
-- P(found < K by t) dt over t.

local Catalog = require("../../src/shared/logic/Catalog")
local Forge = require("../../src/shared/logic/Forge")

local CatalogEggs = {}

-- The thresholds as shares (pct / 100), from config.
function CatalogEggs.thresholds(cfg): { number }
	local list = {}
	for _, pct in cfg.catalog.rewards.thresholds do
		table.insert(list, pct / 100)
	end
	return list
end

export type SeaResult = {
	total: number,
	-- eggs[threshold] = the eggs each trial took to reach it (nil: cap).
	eggs: { [number]: { number } },
	capped: { [number]: number },
}

-- A section's counted rows for the measure: the egg, its rarities by the
-- ladder, the rows found from the start, and by rarity the pool's
-- non-captain items (the kind change's) and captains.
local function layout(seaId: number, cfg, itemDefs, eggDefs)
	local egg = eggDefs[`egg_s{seaId}_basic`]
	assert(egg ~= nil, `no basic egg of sea {seaId}`)
	local started = {}
	for _, itemId in cfg.catalog.startMarks do
		started[itemId] = true
	end
	local inPool = {}
	local rarities = {}
	for _, rarity in cfg.eggs.rarityOrder do
		local list = egg.pool[rarity] or {}
		local chance = cfg.eggs.chances.basic[rarity] or 0
		if #list > 0 and chance > 0 then
			table.insert(rarities, { rarity = rarity, chance = chance, size = #list, items = list })
			for _, itemId in list do
				inPool[itemId] = true
			end
		end
	end
	local total, fromStart = 0, 0
	local counted: { [string]: boolean } = {}
	for _, row in Catalog.rows(seaId, itemDefs, cfg) do
		if Catalog.counted(itemDefs[row.itemId], row.variant, cfg) then
			total += 1
			counted[row.itemId] = true
			if not inPool[row.itemId] or started[row.itemId] then
				fromStart += 1
			end
		end
	end
	-- By rarity: the counted pool items not found from the start, split
	-- into the kind change's (non-captain) and captains.
	for _, entry in rarities do
		entry.common, entry.captains = {}, {}
		for _, itemId in entry.items do
			if counted[itemId] and not started[itemId] then
				if #Forge.kindTargets(itemId, cfg, itemDefs) > 0 then
					table.insert(entry.common, itemId)
				else
					table.insert(entry.captains, itemId)
				end
			end
		end
	end
	return egg, rarities, total, fromStart, started
end

-- `trials` runs of sea `seaId`'s section on its own random stream; a run
-- stops at the last threshold (or the `last`-th) or at `cap` eggs.
function CatalogEggs.run(
	seaId: number,
	trials: number,
	seed: number,
	cap: number,
	cfg,
	itemDefs,
	eggDefs,
	forge: boolean?,
	last: number?
): SeaResult
	local _egg, rarities, total, fromStart, started = layout(seaId, cfg, itemDefs, eggDefs)
	local thresholds = CatalogEggs.thresholds(cfg)
	if last ~= nil then
		thresholds = table.move(thresholds, 1, last, 1, {})
	end
	local cumulative, sum = {}, 0
	-- Each pool item's role: 1 a kind change item of its rarity's group, 2 a
	-- captain, nil not counted (mythic, started) -- by rarity index.
	local role: { { [string]: number } } = {}
	for index, entry in rarities do
		sum += entry.chance
		cumulative[index] = sum
		role[index] = {}
		for _, itemId in entry.common do
			role[index][itemId] = 1
		end
		for _, itemId in entry.captains do
			role[index][itemId] = 2
		end
	end
	-- Started pool items of the kind change's groups: found, and their
	-- later copies count for the forge (sea 1's boat gear).
	local startedIn: { number } = {}
	for index, entry in rarities do
		startedIn[index] = 0
		for _, itemId in entry.items do
			if started[itemId] and #Forge.kindTargets(itemId, cfg, itemDefs) > 0 then
				role[index][itemId] = 3
				startedIn[index] += 1
			end
		end
	end
	local golden = cfg.eggs.goldenItemChance
	local result: SeaResult = { total = total, eggs = {}, capped = {} }
	for _, threshold in thresholds do
		result.eggs[threshold] = {}
		result.capped[threshold] = 0
	end
	-- math.random on its own seed (as ReferenceModel.makeRng).
	math.randomseed(seed)
	for _ = 1, trials do
		local seen: { [string]: boolean } = {}
		local distinct, copies, captains, reach = {}, {}, {}, {}
		local found = fromStart
		for index in rarities do
			distinct[index], copies[index], captains[index] = startedIn[index], 0, 0
			reach[index] = startedIn[index]
		end
		local nextIndex = 1
		local function pass(eggs: number)
			while nextIndex <= #thresholds and found >= thresholds[nextIndex] * total - 1e-9 do
				table.insert(result.eggs[thresholds[nextIndex]], eggs)
				nextIndex += 1
			end
		end
		pass(0)
		local eggs = 0
		while nextIndex <= #thresholds and eggs < cap do
			eggs += 1
			local roll = math.random() * sum
			local index = #rarities
			for at, edge in cumulative do
				if roll < edge then
					index = at
					break
				end
			end
			local entry = rarities[index]
			local itemId = entry.items[math.random(1, #entry.items)]
			local isGold = math.random() < golden
			local kind = role[index][itemId]
			if not isGold and kind ~= nil then
				if kind == 2 then
					if not seen[itemId] then
						seen[itemId] = true
						captains[index] += 1
						found += 1
					end
				else
					copies[index] += 1
					if kind == 1 and not seen[itemId] then
						seen[itemId] = true
						distinct[index] += 1
					end
					local groupSize = #entry.common + startedIn[index]
					local now = distinct[index]
					if forge then
						now = math.min(
							groupSize,
							distinct[index] + math.max(0, (copies[index] - 1) // (cfg.forge.kindInputs - 1))
						)
					end
					found += now - reach[index]
					reach[index] = now
				end
				pass(eggs)
			end
		end
		for index = nextIndex, #thresholds do
			result.capped[thresholds[index]] += 1
		end
	end
	return result
end

-- The rows needed for `pct` percent of `total` (whole numbers, as
-- CatalogRewards.reached: found x 100 >= pct x total).
function CatalogEggs.rowsFor(pct: number, total: number): number
	return (pct * total + 99) // 100
end

local expectedCache: { [string]: number } = {}

-- The expected basic eggs of sea `seaId` to `pct` percent of its section;
-- `forge` (default: the forge open in sea n, cfg.forge.opensAtSea) with
-- the lazy kind change. Cached by what it reads, not by the config table
-- (the sims clone it).
function CatalogEggs.expected(seaId: number, pct: number, cfg, itemDefs, eggDefs, forge: boolean?): number
	local withForge = if forge == nil then seaId >= cfg.forge.opensAtSea else forge
	local _egg, rarities, total, fromStart, started = layout(seaId, cfg, itemDefs, eggDefs)
	local golden = cfg.eggs.goldenItemChance
	local inputs = cfg.forge.kindInputs
	local parts = {
		tostring(seaId),
		tostring(pct),
		tostring(withForge),
		tostring(inputs),
		tostring(total),
		tostring(fromStart),
		string.format("%.17g", golden),
	}
	for _, entry in rarities do
		table.insert(
			parts,
			`{entry.rarity}:{string.format("%.17g", entry.chance)}:{entry.size}:{#entry.common}:{#entry.captains}`
		)
	end
	local cacheKey = table.concat(parts, "|")
	local known = expectedCache[cacheKey]
	if known ~= nil then
		return known
	end
	local need = CatalogEggs.rowsFor(pct, total) - fromStart
	if need <= 0 then
		expectedCache[cacheKey] = 0
		return 0
	end
	if withForge then
		for _, itemId in cfg.catalog.startMarks do
			assert(not started[itemId] or itemDefs[itemId].seaId ~= seaId, "the forge measure has no start marks")
		end
	end
	-- Per rarity: the rate of one item's normal copy a basic egg, and the
	-- occupancy of m copies over N kind change items (d found), m <= (k - 1) N
	-- (past that all N rows are reachable).
	local groups = {}
	for _, entry in rarities do
		local rate = entry.chance / entry.size * (1 - golden)
		local n = #entry.common
		local occupancy = {}
		if withForge and n > 0 then
			local row = table.create(n + 1, 0)
			row[1] = 1 -- d = 0 with m = 0 (index d + 1)
			occupancy[0] = row
			for m = 1, (inputs - 1) * n do
				local nextRow = table.create(n + 1, 0)
				for d = 0, n do
					local p = row[d + 1]
					if p > 0 then
						nextRow[d + 1] += p * d / n
						if d < n then
							nextRow[d + 2] += p * (n - d) / n
						end
					end
				end
				occupancy[m] = nextRow
				row = nextRow
			end
		end
		table.insert(groups, { rate = rate, n = n, captains = #entry.captains, occupancy = occupancy })
	end
	-- P(found < need by t eggs).
	local function below(t: number): number
		local dist = table.create(need, 0)
		dist[1] = 1 -- index found + 1, found < need only
		local function convolve(part: { number }, top: number)
			local out = table.create(need, 0)
			for a = 0, need - 1 do
				local pa = dist[a + 1]
				if pa > 0 then
					for b = 0, math.min(top, need - 1 - a) do
						out[a + b + 1] += pa * part[b + 1]
					end
				end
			end
			dist = out
		end
		local function binomial(count: number, p: number): { number }
			local part = table.create(count + 1, 0)
			for k = 0, count do
				local c = 1
				for j = 1, k do
					c = c * (count - k + j) / j
				end
				part[k + 1] = c * p ^ k * (1 - p) ^ (count - k)
			end
			return part
		end
		for _, group in groups do
			local p = 1 - math.exp(-group.rate * t)
			if group.captains > 0 then
				convolve(binomial(group.captains, p), group.captains)
			end
			if group.n > 0 then
				if not withForge then
					convolve(binomial(group.n, p), group.n)
				else
					local n = group.n
					local mean = n * group.rate * t
					local part = table.create(n + 1, 0)
					local pmf, cumulative = math.exp(-mean), 0
					for m = 0, (inputs - 1) * n do
						if m > 0 then
							pmf = pmf * mean / m
						end
						cumulative += pmf
						local occ = group.occupancy[m]
						for d = 0, n do
							local pd = occ[d + 1]
							if pd > 0 then
								local reached = math.min(n, d + math.max(0, (m - 1) // (inputs - 1)))
								part[reached + 1] += pmf * pd
							end
						end
					end
					part[n + 1] += math.max(0, 1 - cumulative)
					convolve(part, n)
				end
			end
		end
		local sumBelow = 0
		for _, p in dist do
			sumBelow += p
		end
		return sumBelow
	end
	-- The integral on [0, T], T doubled until the tail is gone; Simpson's
	-- rule on 2^14 intervals.
	local totalRate = 0
	for _, group in groups do
		totalRate += group.rate * (group.n + group.captains)
	end
	local upper = math.max(1, need / totalRate)
	while below(upper) > 1e-15 do
		upper *= 2
	end
	local steps = 16384
	local h = upper / steps
	local integral = below(0) + below(upper)
	for i = 1, steps - 1 do
		integral += (if i % 2 == 1 then 4 else 2) * below(i * h)
	end
	local value = integral * h / 3
	expectedCache[cacheKey] = value
	return value
end

return CatalogEggs
