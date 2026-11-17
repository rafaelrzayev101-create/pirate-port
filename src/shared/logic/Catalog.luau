-- The item book (stage 3 plan, part 4, commit G; owner's answers 9-11), no
-- Roblox API. A section per launch sea, inside it the kinds in
-- cfg.catalog.kindOrder, each item in three rows -- normal, gold, rainbow.
-- `future` items are not in the book; the rows cfg.catalog.hidden names
-- (the radiant pine: at most 7 copies) are not either. Secret items show
-- as «???» but stay out of the percent (1 in 50 000). The resources'
-- mutations show in the section's «Добыча» block, found ones only, out of
-- the percent until stage 4's sea choice.
--
-- Marks: `Catalog.mark` (through Items.add: finds, merges, the shipyard,
-- the tavern) and `Catalog.markMutation` (a voyage's claim) note a new row
-- in catalogNew ("NEW"), cleared only by `Catalog.seen` (Catalog_Seen) for
-- its section; the book shows NEW on its own rows only.

local Catalog = {}

Catalog.VARIANTS = { "normal", "gold", "rainbow" }
-- The book's rarity order inside a kind: the eggs' ladder, then secret.
local SECRET = "secret"

local function key(itemId: string, variant: string): string
	return `{itemId}.{variant}`
end
Catalog.key = key

-- Whether a row is in the book at all.
function Catalog.shown(def, variant: string, cfg): boolean
	if def == nil or def.future then
		return false
	end
	local hidden = cfg.catalog.hidden[def.id]
	return not (hidden ~= nil and hidden[variant] == true)
end

-- Whether a row counts toward its section's percent: a shown normal row
-- of a rarity in cfg.catalog.countedRarities (common .. legendary; commit
-- I). The rest -- mythic and secret items, gold and rainbow rows -- stays
-- in the book outside the percent.
function Catalog.counted(def, variant: string, cfg): boolean
	return variant == "normal"
		and Catalog.shown(def, variant, cfg)
		and def.rarity ~= SECRET
		and table.find(cfg.catalog.countedRarities, def.rarity) ~= nil
end

-- Whether a row is on the «Мастер коллекции» track (owner's answer 18,
-- commit J): a shown row outside the percent, not a secret item's (mythic
-- normal rows, gold and rainbow rows; the radiant pine is not shown).
function Catalog.inMaster(def, variant: string, cfg): boolean
	return Catalog.shown(def, variant, cfg) and def.rarity ~= SECRET and not Catalog.counted(def, variant, cfg)
end

-- Whether an item is a secret one (its rows: outside both percents).
function Catalog.isSecret(def): boolean
	return def ~= nil and def.rarity == SECRET
end

-- The book's sections: seas 1..launchLastSea.
function Catalog.sections(cfg): { number }
	local list = {}
	for seaId = 1, cfg.launchLastSea do
		table.insert(list, seaId)
	end
	return list
end

-- The rows don't depend on the profile: kept per item table and config
-- (weak keys), so a check on every sync doesn't sort them again (commit H).
local rowCache = setmetatable({}, { __mode = "k" }) :: any

-- A section's rows in the book's order: kinds by cfg.catalog.kindOrder,
-- rarities by the eggs' ladder then secret, ids alphabetically within a
-- rarity, the three variants of an item together.
function Catalog.rows(seaId: number, itemDefs, cfg): { { itemId: string, variant: string } }
	local byConfig = rowCache[itemDefs]
	if byConfig == nil then
		byConfig = setmetatable({}, { __mode = "k" })
		rowCache[itemDefs] = byConfig
	end
	local bySea = byConfig[cfg]
	if bySea == nil then
		bySea = {}
		byConfig[cfg] = bySea
	end
	local cached = bySea[seaId]
	if cached == nil then
		cached = Catalog.buildRows(seaId, itemDefs, cfg)
		-- Shared by every caller: read-only.
		for _, row in cached do
			table.freeze(row)
		end
		table.freeze(cached)
		bySea[seaId] = cached
	end
	return cached
end

function Catalog.buildRows(seaId: number, itemDefs, cfg): { { itemId: string, variant: string } }
	local kindRank, rarityRank = {}, {}
	for index, kind in cfg.catalog.kindOrder do
		kindRank[kind] = index
	end
	for index, rarity in cfg.eggs.rarityOrder do
		rarityRank[rarity] = index
	end
	rarityRank[SECRET] = #cfg.eggs.rarityOrder + 1
	local ids = {}
	for itemId, def in itemDefs do
		if def.seaId == seaId and not def.future and kindRank[def.kind] ~= nil then
			table.insert(ids, itemId)
		end
	end
	table.sort(ids, function(a, b)
		local da, db = itemDefs[a], itemDefs[b]
		if kindRank[da.kind] ~= kindRank[db.kind] then
			return kindRank[da.kind] < kindRank[db.kind]
		end
		local ra, rb = rarityRank[da.rarity] or 0, rarityRank[db.rarity] or 0
		if ra ~= rb then
			return ra < rb
		end
		return a < b
	end)
	local rows = {}
	for _, itemId in ids do
		for _, variant in Catalog.VARIANTS do
			if Catalog.shown(itemDefs[itemId], variant, cfg) then
				table.insert(rows, { itemId = itemId, variant = variant })
			end
		end
	end
	return rows
end

function Catalog.has(data, itemId: string, variant: string): boolean
	local entry = data.catalog[itemId]
	return entry ~= nil and entry[variant] == true
end

-- A section's track rows and the found ones among them (commit J).
function Catalog.masterProgress(data, seaId: number, itemDefs, cfg): (number, number)
	local found, total = 0, 0
	for _, row in Catalog.rows(seaId, itemDefs, cfg) do
		if Catalog.inMaster(itemDefs[row.itemId], row.variant, cfg) then
			total += 1
			if Catalog.has(data, row.itemId, row.variant) then
				found += 1
			end
		end
	end
	return found, total
end

-- A section's counted rows and the found ones among them.
function Catalog.progress(data, seaId: number, itemDefs, cfg): (number, number)
	local found, total = 0, 0
	for _, row in Catalog.rows(seaId, itemDefs, cfg) do
		if Catalog.counted(itemDefs[row.itemId], row.variant, cfg) then
			total += 1
			if Catalog.has(data, row.itemId, row.variant) then
				found += 1
			end
		end
	end
	return found, total
end

-- A section's percent as a share, 0..1.
function Catalog.percent(data, seaId: number, itemDefs, cfg): number
	local found, total = Catalog.progress(data, seaId, itemDefs, cfg)
	return if total > 0 then found / total else 0
end

-- The whole book's share: every section's counted rows together.
function Catalog.bookPercent(data, itemDefs, cfg): number
	local found, total = 0, 0
	for _, seaId in Catalog.sections(cfg) do
		local f, t = Catalog.progress(data, seaId, itemDefs, cfg)
		found += f
		total += t
	end
	return if total > 0 then found / total else 0
end

-- Marks a row; a new row is "NEW" until its section is seen. Returns
-- whether it was new. Items.add calls it for every copy added.
function Catalog.mark(data, itemId: string, variant: string): boolean
	local entry = data.catalog[itemId]
	if entry == nil then
		entry = { normal = false, gold = false, rainbow = false }
		data.catalog[itemId] = entry
	end
	if entry[variant] then
		return false
	end
	entry[variant] = true
	data.catalogNew = data.catalogNew or {}
	data.catalogNew[key(itemId, variant)] = true
	return true
end

-- The start marks (owner's answer 11): the boat's own gear of sea 1 in the
-- book from the first minute, no copies and no "NEW". Called on every
-- profile load, so old profiles get them as new ones do; returns whether
-- it marked any.
function Catalog.startMarks(data, cfg): boolean
	local changed = false
	for _, itemId in cfg.catalog.startMarks do
		local entry = data.catalog[itemId]
		if entry == nil then
			entry = { normal = false, gold = false, rainbow = false }
			data.catalog[itemId] = entry
		end
		if not entry.normal then
			entry.normal = true
			changed = true
		end
	end
	return changed
end

-- A resource's mutation seen at a claim ("gold" or "rainbow"); returns
-- whether it is new. Its "NEW" is keyed "mutation:<resourceId>.<variant>".
function Catalog.markMutation(data, resourceId: string, variant: string): boolean
	data.mutationCatalog = data.mutationCatalog or {}
	local entry = data.mutationCatalog[resourceId]
	if entry == nil then
		entry = { gold = false, rainbow = false }
		data.mutationCatalog[resourceId] = entry
	end
	if entry[variant] then
		return false
	end
	entry[variant] = true
	data.catalogNew = data.catalogNew or {}
	data.catalogNew[key(`mutation:{resourceId}`, variant)] = true
	return true
end

-- The section's rows still "NEW", in the book's order (the book's own rows
-- only; the mutations of its sea's resource after them).
function Catalog.newRows(data, seaId: number, itemDefs, cfg): { string }
	local fresh = data.catalogNew or {}
	local list = {}
	for _, row in Catalog.rows(seaId, itemDefs, cfg) do
		local rowKey = key(row.itemId, row.variant)
		if fresh[rowKey] then
			table.insert(list, rowKey)
		end
	end
	local resourceId = cfg.seas[seaId] and cfg.seas[seaId].resourceId
	if resourceId ~= nil then
		for _, variant in { "gold", "rainbow" } do
			local rowKey = key(`mutation:{resourceId}`, variant)
			if fresh[rowKey] then
				table.insert(list, rowKey)
			end
		end
	end
	return list
end

-- Catalog_Seen(seaId): clears the section's "NEW" -- every key of its
-- items (a hidden row's too) and its resource's mutations. A section past
-- the launch or not a whole number is a strike; nothing to clear is not.
function Catalog.seen(data, seaId: number, itemDefs, cfg): (boolean, any, boolean?)
	if seaId % 1 ~= 0 or seaId < 1 or seaId > cfg.launchLastSea then
		return false, "no_section", true
	end
	local fresh = data.catalogNew or {}
	local cleared = 0
	for rowKey in fresh do
		local itemId = string.match(rowKey, "^(.+)%.%a+$")
		local def = itemId and itemDefs[itemId]
		local resourceId = itemId and string.match(itemId, "^mutation:(.+)$")
		local inSection = (def ~= nil and def.seaId == seaId)
			or (resourceId ~= nil and cfg.seas[seaId].resourceId == resourceId)
		if inSection then
			fresh[rowKey] = nil
			cleared += 1
		end
	end
	if cleared == 0 then
		return false, "nothing_new"
	end
	return true, { seaId = seaId, cleared = cleared }
end

return Catalog
