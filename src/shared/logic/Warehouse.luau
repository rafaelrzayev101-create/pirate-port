-- Selling warehouse stock on the market (SPEC_SYSTEMS §7), no Roblox API.
-- A resource's market is its sea's marketScope: "server" -- the caller
-- (MarketService) owns S and passes it in already decayed to now;
-- "player" -- the player's own S lives in the profile (data.market) and
-- sellOnMarket reads and writes it. sell() itself prices against the S it
-- is given and returns the new S.
--
-- Within one resource, plain units sell first, then golden (x5 value),
-- then rainbow (x20), each through the market integral, so a big batch
-- moves the price exactly as selling it piece by piece would.
-- ftueBoost multiplies fish revenue until the first sale of sea-2 cargo
-- (SPEC_ENGAGEMENT §2); the coins boost multiplies any sale while active.
-- Coins stay whole: the fraction carries in coinRemainder (§0).

local Market = require("./Market")
local Numbers = require("./Numbers")

local Warehouse = {}

local BATCHES = {
	{ field = "units", mutation = nil },
	{ field = "goldUnits", mutation = "golden_mutation" },
	{ field = "rainbowUnits", mutation = "rainbow_mutation" },
}

-- Sea index of a resource, or nil if it isn't one.
function Warehouse.seaOf(resourceId: string, cfg): number?
	for seaId, sea in cfg.seas do
		if sea.resourceId == resourceId then
			return seaId
		end
	end
	return nil
end

-- The market a resource sells on: its sea's marketScope.
function Warehouse.marketScope(resourceId: string, cfg): ("player" | "server")?
	local seaId = Warehouse.seaOf(resourceId, cfg)
	if seaId == nil then
		return nil
	end
	return cfg.seas[seaId].marketScope
end

-- The player's own supply S of `resourceId`, decayed to `now` (os.time()).
-- Server clocks differ by seconds, so time never runs backwards here: S
-- only ever decays.
function Warehouse.ownSupply(data, resourceId: string, now: number, cfg): number
	local entry = data.market[resourceId]
	if entry == nil then
		return 0
	end
	local minutes = math.max(0, now - entry.at) / 60
	return Market.decaySupply(entry.S, minutes, cfg.market.decayPerMinute)
end

function Warehouse.stock(data, resourceId: string): number
	local entry = data.warehouse[resourceId]
	if entry == nil then
		return 0
	end
	return entry.units + entry.goldUnits + entry.rainbowUnits
end

-- The resource the automatic first sale (SPEC_ENGAGEMENT §2, 0:30) still
-- owes, or nil: nothing was ever sold and something is in stock. The
-- server sells it 5 s after the first unload and, if the player left in
-- those seconds, again on the next join -- so the first sale is never lost
-- and never happens twice (stats.sales is saved with the profile).
function Warehouse.firstSaleDue(data, cfg): string?
	if data.stats.sales > 0 then
		return nil
	end
	for seaId = 1, #cfg.seas do
		local resourceId = cfg.seas[seaId].resourceId
		if Warehouse.stock(data, resourceId) > 0 then
			return resourceId
		end
	end
	return nil
end

local function activeMult(boost, now: number): number
	return if boost ~= nil and boost.expiresAt > now then boost.mult else 1
end

-- Revenue multiplier for this sale apart from mutations. The caravan (sea
-- 4's first-entry event) replaces the coins boost while it is bigger and
-- never stretches it (stage 3 plan, part 3, decision 2).
function Warehouse.saleMultiplier(data, seaId: number, now: number, cfg): number
	local multiplier = 1
	if seaId == 1 and not data.flags.ftueBoostEnded then
		multiplier *= cfg.ftue.boost
	end
	return multiplier * math.max(activeMult(data.boosts.coins, now), activeMult(data.boosts.caravan, now))
end

-- Sells `amount` units (or "all") of `resourceId`. `S` is that resource's
-- recent supply, decayed to `now` by the caller; `baseMult` -- the market
-- event's x to the base (M2; 1 by default, and 1 for a seller before
-- 10:00 of play: nothing of the server reaches them then). The units go
-- into S as they are, not doubled. Returns (true, { coins, units,
-- revenue, newS }) or (false, reason, invalid).
function Warehouse.sell(
	data,
	S: number,
	resourceId: string,
	amount: number | string,
	now: number,
	cfg,
	baseMult: number?
): (boolean, any, boolean?)
	local seaId = Warehouse.seaOf(resourceId, cfg)
	if seaId == nil then
		return false, "unknown_resource", true
	end
	if amount ~= "all" and not Numbers.isPositiveFiniteInteger(amount) then
		return false, "bad_amount", true
	end
	local held = Warehouse.stock(data, resourceId)
	if held == 0 then
		return false, "nothing_to_sell"
	end
	local toSell = if amount == "all" then held else amount :: number
	if toSell > held then
		return false, "not_enough_stock"
	end

	local entry = data.warehouse[resourceId]
	local quietOver = data.stats.playSeconds >= cfg.ftue.quietEvents.untilSeconds
	local base = cfg.seas[seaId].baseValue * (if quietOver then baseMult or 1 else 1)
	local K = cfg.market.K
	local revenue = 0
	local left = toSell
	for _, batch in BATCHES do
		local available = entry[batch.field]
		local q = math.min(available, left)
		if q > 0 then
			local value = Market.revenueForSale(S, q, base, K) :: number
			local mutation = if batch.mutation then cfg.voyage.mutationMultiplier[batch.mutation] else 1
			revenue += value * mutation
			S += q
			entry[batch.field] = available - q
			left -= q
		end
	end

	revenue *= Warehouse.saleMultiplier(data, seaId, now, cfg)
	if seaId >= 2 and not data.flags.ftueBoostEnded then
		data.flags.ftueBoostEnded = true
	end
	local coins, remainder = Market.applyRevenue(data.coinRemainder, revenue)
	data.coinRemainder = remainder
	data.coins += coins
	data.totalEarned += coins
	data.stats.sales += 1
	return true, { coins = coins, units = toSell, revenue = revenue, newS = S, resourceId = resourceId }
end

-- Sells on the resource's own market. `serverS` is the server's S (decayed
-- to now) for a "server" resource and is ignored for a "player" one, whose
-- S comes from and goes back to the profile. Returns what sell() returns;
-- on success result.newServerS is the server's new S, or nil when the
-- market is the player's own (the caller then has nothing to store).
function Warehouse.sellOnMarket(
	data,
	serverS: number,
	resourceId: string,
	amount: number | string,
	now: number,
	cfg,
	baseMult: number?
): (boolean, any, boolean?)
	local scope = Warehouse.marketScope(resourceId, cfg)
	local S = if scope == "player" then Warehouse.ownSupply(data, resourceId, now, cfg) else serverS
	local ok, result, invalid = Warehouse.sell(data, S, resourceId, amount, now, cfg, baseMult)
	if not ok then
		return ok, result, invalid
	end
	if scope == "player" then
		data.market[resourceId] = { S = result.newS, at = now }
		result.newServerS = nil
	else
		result.newServerS = result.newS
	end
	return true, result
end

return Warehouse
