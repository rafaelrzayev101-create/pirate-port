-- The book's section rewards (stage 3 plan, part 4, commit H; owner's
-- answers 10-11; commit I: the owner's catalog rule and cap of
-- 2026-11-16), no Roblox API. At 30 / 50 / 75 / 100% of sea n's section
-- (whole numbers: found x 100 >= pct x rows) coins of a share of the gate
-- into sea n + 1, at most cfg.catalog.rewards.eggCapCoins (half the
-- expected cost of sea n's basic eggs to the threshold), once each
-- (Rewards.grant, key catalog_s<n>_<pct>); and the threshold's cosmetic:
-- the sea's flag at 50%, its title at 75%, its figurehead at 100%.
-- Checked by what the profile holds, not by the moment of a mark: a
-- threshold reached any way -- a find, a merge, the tavern, the shipyard,
-- the forge, before this commit -- is paid at the next check.

local Catalog = require("./Catalog")
local Rewards = require("./Rewards")

local CatalogRewards = {}

function CatalogRewards.key(seaId: number, pct: number): string
	return `catalog_s{seaId}_{pct}`
end

-- The coins of sea n's threshold `index` (1..4): the share of the gate
-- into sea n + 1, at most the table's cap.
function CatalogRewards.coins(seaId: number, index: number, cfg): number
	local rewards = cfg.catalog.rewards
	local gate = cfg.seas[seaId + 1] and cfg.seas[seaId + 1].gateCostToEnter or 0
	local byGate = math.floor(rewards.gateShare[index] * gate + 0.5)
	local caps = rewards.eggCapCoins[seaId]
	local cap = if caps ~= nil then caps[index] else nil
	return if cap ~= nil then math.min(byGate, cap) else byGate
end

-- Whether sea n's section holds `pct` percent, in whole numbers.
function CatalogRewards.reached(found: number, total: number, pct: number): boolean
	return total > 0 and found * 100 >= pct * total
end

-- Grants every threshold reached and not granted yet; returns what it
-- granted: { { seaId, pct, coins, cosmetic? } }.
function CatalogRewards.grantDue(data, cfg, itemDefs, ctx): { { [string]: any } }
	local granted = {}
	local rewards = cfg.catalog.rewards
	for _, seaId in Catalog.sections(cfg) do
		local found, total = Catalog.progress(data, seaId, itemDefs, cfg)
		for index, pct in rewards.thresholds do
			local key = CatalogRewards.key(seaId, pct)
			if data.rewards[key] ~= "claimed" and CatalogRewards.reached(found, total, pct) then
				local coins = CatalogRewards.coins(seaId, index, cfg)
				local parts = { { kind = "coins", amount = coins } }
				-- "flags", "titles" or "figureheads"; nil below 50%.
				local cosmetic = rewards.cosmetics[pct]
				if cosmetic ~= nil then
					table.insert(parts, { kind = "cosmetic", cosmetic = cosmetic, seaId = seaId })
				end
				local ok, given = Rewards.grant(data, { kind = "bundle", rewards = parts, key = key }, ctx)
				if ok then
					local paid = 0
					for _, part in given do
						if part.kind == "coins" then
							paid += part.amount
						end
					end
					table.insert(granted, { seaId = seaId, pct = pct, coins = paid, cosmetic = cosmetic })
				end
			end
		end
	end
	return granted
end

-- «Мастер коллекции» (owner's answer 18, stage 3 plan, commit J). At 50 /
-- 75 / 100% of a section's track rows (Catalog.inMaster; whole numbers as
-- the main track) the threshold's cosmetic -- the sea's gold flag, its
-- title «Мастер <моря>», its rainbow figurehead -- no coins, once each
-- (key catalog_master_s<n>_<pct>). A row of the sea's secret item, any
-- variant, gives its title «Хранитель тайны <моря>» (key
-- catalog_secret_s<n>) and the record for the hall of fame:
-- catalogSecrets["<n>"] = { itemId, variant, at }, `at` the check's
-- ctx.now, the first row in the book's order; never rewritten. Checked by
-- what the profile holds, as grantDue.

function CatalogRewards.masterKey(seaId: number, pct: number): string
	return `catalog_master_s{seaId}_{pct}`
end

function CatalogRewards.secretKey(seaId: number): string
	return `catalog_secret_s{seaId}`
end

-- The first found row of sea n's secret items in the book's order, or nil.
local function secretFound(data, seaId: number, itemDefs, cfg): { itemId: string, variant: string }?
	for _, row in Catalog.rows(seaId, itemDefs, cfg) do
		if Catalog.isSecret(itemDefs[row.itemId]) and Catalog.has(data, row.itemId, row.variant) then
			return row
		end
	end
	return nil
end

-- Grants every track threshold and secret title due; returns what it
-- granted: { { seaId, pct?, track = "master" | "secret", cosmetic } }.
function CatalogRewards.grantMasterDue(data, cfg, itemDefs, ctx): { { [string]: any } }
	local granted = {}
	local master = cfg.catalog.master
	for _, seaId in Catalog.sections(cfg) do
		local found, total = Catalog.masterProgress(data, seaId, itemDefs, cfg)
		for _, pct in master.thresholds do
			local key = CatalogRewards.masterKey(seaId, pct)
			local cosmetic = master.cosmetics[pct]
			if data.rewards[key] ~= "claimed" and CatalogRewards.reached(found, total, pct) then
				local ok =
					Rewards.grant(data, { kind = "cosmetic", cosmetic = cosmetic, seaId = seaId, key = key }, ctx)
				if ok then
					table.insert(granted, { seaId = seaId, pct = pct, track = "master", cosmetic = cosmetic })
				end
			end
		end
		local key = CatalogRewards.secretKey(seaId)
		if data.rewards[key] ~= "claimed" then
			local row = secretFound(data, seaId, itemDefs, cfg)
			if row ~= nil then
				local cosmetic = master.secretCosmetic
				local ok =
					Rewards.grant(data, { kind = "cosmetic", cosmetic = cosmetic, seaId = seaId, key = key }, ctx)
				if ok then
					data.catalogSecrets = data.catalogSecrets or {}
					local seaKey = tostring(seaId)
					if data.catalogSecrets[seaKey] == nil then
						data.catalogSecrets[seaKey] = { itemId = row.itemId, variant = row.variant, at = ctx.now }
					end
					table.insert(granted, { seaId = seaId, track = "secret", cosmetic = cosmetic })
				end
			end
		end
	end
	return granted
end

-- What a slot wears, by tier first, then from the furthest sea (owner's
-- answer 18: the master's before the main track's; the secret title
-- before the master's -- the rarer first): `slot` "flags", "figureheads"
-- or "titles". { seaId, tier = "secret" | "master" | "normal" } or nil.
local TIERS = {
	flags = { { "masterFlags", "master" }, { "flags", "normal" } },
	figureheads = { { "masterFigureheads", "master" }, { "figureheads", "normal" } },
	titles = { { "secretTitles", "secret" }, { "masterTitles", "master" }, { "titles", "normal" } },
}
CatalogRewards.TIERS = TIERS

function CatalogRewards.worn(data, slot: string): { seaId: number, tier: string }?
	for _, entry in TIERS[slot] or {} do
		local best = nil
		for seaKey in (data.cosmetics and data.cosmetics[entry[1]]) or {} do
			local seaId = tonumber(seaKey)
			if seaId ~= nil and (best == nil or seaId > best) then
				best = seaId
			end
		end
		if best ~= nil then
			return { seaId = best, tier = entry[2] }
		end
	end
	return nil
end

return CatalogRewards
