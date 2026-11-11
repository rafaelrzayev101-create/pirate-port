-- The book's section rewards (stage 3 plan, part 4, commit H; owner's
-- answers 10-11), no Roblox API. At 25 / 50 / 75 / 100% of sea n's
-- section (whole numbers: found x 100 >= pct x rows) coins of a share of
-- the gate into sea n + 1, once each (Rewards.grant, key
-- catalog_s<n>_<pct>); at 100% also the sea's cosmetic (a flag or a
-- figurehead) and its title. Checked by what the profile holds, not by the
-- moment of a mark: a threshold reached any way -- a find, a merge, the
-- tavern, the shipyard, before this commit -- is paid at the next check.

local Catalog = require("./Catalog")
local Rewards = require("./Rewards")

local CatalogRewards = {}

function CatalogRewards.key(seaId: number, pct: number): string
	return `catalog_s{seaId}_{pct}`
end

-- The coins of sea n's threshold `index` (1..4).
function CatalogRewards.coins(seaId: number, index: number, cfg): number
	local gate = cfg.seas[seaId + 1] and cfg.seas[seaId + 1].gateCostToEnter or 0
	return math.floor(cfg.catalog.rewards.gateShare[index] * gate + 0.5)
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
				local cosmetic = nil
				if pct == 100 then
					cosmetic = cfg.catalog.cosmetics[seaId]
					local list = if cosmetic == "flag" then "flags" else "figureheads"
					table.insert(parts, { kind = "cosmetic", cosmetic = list, seaId = seaId })
					table.insert(parts, { kind = "cosmetic", cosmetic = "titles", seaId = seaId })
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

-- The cosmetic of a kind the player wears: from the furthest sea it holds
-- ("flags", "figureheads", "titles"); nil when none.
function CatalogRewards.worn(data, kind: string): number?
	local best = nil
	for seaKey in (data.cosmetics and data.cosmetics[kind]) or {} do
		local seaId = tonumber(seaKey)
		if seaId ~= nil and (best == nil or seaId > best) then
			best = seaId
		end
	end
	return best
end

return CatalogRewards
