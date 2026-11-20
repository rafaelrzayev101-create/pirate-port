-- Ships and voyages (SPEC_SYSTEMS §6), no Roblox API. Acts on a profile
-- (ProfileSchema shape); `now` is always passed in (os.time() on the
-- server), so a voyage started before logout resolves the same at login.
--
-- States (§6.1): Idle (no voyage) -> AtSea (before readyAt)
-- -> Ready (arrived, cargo on board) -> Idle once all cargo is unloaded.
-- Cargo is fixed at departure (§6.2):
--   floor(baseCargo(class, sea) * (1 + cargo bonus) * 2^(L/25))
-- where L is the class cargo level and baseCargo the class rule of the
-- stage 3 plan, part 1 (Ships.baseCargo); the speed level only shortens
-- the voyage. The departure event is rolled at send (§6.3).
--
-- Actions return (true, result) or (false, reason, invalid). `invalid`
-- marks a foreign or impossible request (strike); without it the refusal
-- is an ordinary game one ("ship at sea", "warehouse full").

local Captains = require("./Captains")
local Catalog = require("./Catalog")
local CostCurve = require("./CostCurve")
local Pets = require("./Pets")
local ProfileSchema = require("./ProfileSchema")
local Slots = require("./Slots")
local Voyage = require("./Voyage")
local VoyageEvents = require("./VoyageEvents")

local Ships = {}

export type RNGLike = {
	NextNumber: (self: RNGLike) -> number,
}

export type ItemDef = {
	id: string,
	power: number, -- fleet power
	effect: (
		"cargo" | "sailSpeed" | "sailBoost" | "speed" | "luck" | "bossDamage" | "petCoins" | "openSpeed" | "captainMult"
	)?,
	value: number?, -- the effect's size
	[string]: any,
}

Ships.VARIANT_TIER = { normal = 1, gold = 2, rainbow = 3 }

-- The first whole second at which the ship is back. The server decides
-- with os.time() (whole seconds) and speed levels make durations
-- fractional (45 / 1.4 = 32.14 s), so server and client both round up.
function Ships.readyAt(voyage: { departedAt: number, duration: number }): number
	return math.ceil(voyage.departedAt + voyage.duration)
end

function Ships.state(ship: { voyage: any }, now: number): "Idle" | "AtSea" | "Ready"
	local voyage = ship.voyage
	if voyage == nil then
		return "Idle"
	end
	if now < Ships.readyAt(voyage) then
		return "AtSea"
	end
	return "Ready"
end

-- Whether a ship stands at its dock (stage 3 plan, answers 11-16,
-- reading 13): it is not at sea -- Idle, or Ready (back, its cargo
-- waiting to be claimed). Items can be replaced and the ship rebuilt
-- there: the voyage's cargo and length were fixed at departure, and the
-- claim takes the voyage's own sea and cargo.
function Ships.atDock(ship: { voyage: any }, now: number): boolean
	assert(type(now) == "number", "Ships.atDock needs now")
	return Ships.state(ship, now) ~= "AtSea"
end

-- Whether the ship wears an engine (seas 7+, stage 3 plan, part 5): it
-- leaves again by itself once a claim has unloaded it (owner's answer 16,
-- Departures.afterClaim); its speed doesn't depend on the wind -- the
-- wind comes on stage 5 ("Попутный ветер"); a storm (stage 4) changes no
-- ship's speed (stage 4 plan, reading 3).
function Ships.hasEngine(ship, itemDefs: { [string]: ItemDef }): boolean
	for _, equipped in ship.equipped do
		local def = itemDefs[equipped.id]
		if def ~= nil and def.kind == "engine" then
			return true
		end
	end
	return false
end

-- A merge tier's multiplier (normal x1, gold x3, rainbow x20), for both an
-- item's power and its effect's value.
local function tierMultiplier(variant: string, cfg): number
	local tier = Ships.VARIANT_TIER[variant]
	assert(tier ~= nil, `unknown variant {variant}`)
	return cfg.merge.powerMultiplier[tier]
end

-- Fleet power of an item at its variant's tier.
function Ships.variantPower(def: ItemDef, variant: string, cfg): number
	return def.power * tierMultiplier(variant, cfg)
end

-- The size of an item's effect at its variant's tier (0 without one).
function Ships.variantValue(def: ItemDef, variant: string, cfg): number
	return (def.value or 0) * tierMultiplier(variant, cfg)
end

-- Sum of the `effect` values of the ship's equipped items.
function Ships.effectSum(ship, effect: string, itemDefs: { [string]: ItemDef }, cfg): number
	local total = 0
	for _, equipped in ship.equipped do
		local def = itemDefs[equipped.id]
		if def ~= nil and def.effect == effect then
			total += Ships.variantValue(def, equipped.variant, cfg)
		end
	end
	return total
end

-- Sum of the cargo bonuses of the ship's equipped items (boards, sailors).
function Ships.cargoBonus(ship, itemDefs: { [string]: ItemDef }, cfg): number
	return Ships.effectSum(ship, "cargo", itemDefs, cfg)
end

function Ships.levels(data, ship): { cargo: number, speed: number }
	return data.upgrades[ship.class] or { cargo = 0, speed = 0 }
end

-- The class of sea `seaId`: the class with the smallest own sea at or
-- after it (the boat for seas 1-2, then one class per sea).
function Ships.classForSea(seaId: number, cfg): string
	local best, bestSea = nil, math.huge
	for classId, def in cfg.shipClasses do
		if def.seaId >= seaId and def.seaId < bestSea then
			best, bestSea = classId, def.seaId
		end
	end
	assert(best ~= nil, `no ship class for sea {seaId}`)
	return best
end

-- Units per voyage of a class in sea `seaId`, before boards and levels:
-- r * k per minute in its own sea and before it, olderClassFactor as much
-- per minute for every sea beyond its own (stage 3 plan, part 1).
function Ships.baseCargo(classId: string, seaId: number, cfg): number
	local def = cfg.shipClasses[classId]
	assert(def ~= nil, `unknown ship class {classId}`)
	local perVoyage = cfg.economy.shipUnitsPerMinute * def.cargoFactor * cfg.seas[seaId].voyageSeconds / 60
	return perVoyage * cfg.economy.olderClassFactor ^ math.max(0, seaId - def.seaId)
end

-- Warehouse capacity of each resource while `seaUnlocked` is the
-- furthest open sea (SPEC_SYSTEMS §6.1; owner's answer 8): it grows with
-- the gates (config.warehouse.capacityBySea).
function Ships.capacity(seaUnlocked: number, cfg): number
	local bySea = cfg.warehouse.capacityBySea
	return bySea[math.clamp(seaUnlocked, 1, #bySea)]
end

function Ships.cargoUnits(data, ship, seaId: number, cfg, itemDefs: { [string]: ItemDef }): number
	local costCurve = cfg.costCurve
	local base = Ships.baseCargo(ship.class, seaId, cfg)
	local levelMultiplier = CostCurve.smoothMilestoneMultiplier(
		Ships.levels(data, ship).cargo,
		costCurve.milestoneInterval,
		costCurve.milestoneFactor
	)
	-- The pets' coins multiply every ship's cargo (commit 5.3), the captain
	-- its own ship's (commit 5.4; x1 with none).
	local petMult = Pets.coinMult(data, itemDefs, cfg)
	local captainMult = Captains.cargoMult(ship, seaId, itemDefs, cfg)
	return math.floor(
		base * (1 + Ships.cargoBonus(ship, itemDefs, cfg)) * levelMultiplier * petMult * captainMult + 1e-9
	)
end

-- The ship's speed from its items (stage 3 plan, part 2, decision 2):
-- sails' speed times (1 + the masts' boost), plus crew speed. Masts boost
-- sails only: with no sail speed (none equipped, or sea 1's sail, which has
-- no effect) they do nothing.
function Ships.itemSpeed(ship, itemDefs: { [string]: ItemDef }, cfg): number
	local sails = Ships.effectSum(ship, "sailSpeed", itemDefs, cfg)
	local boost = Ships.effectSum(ship, "sailBoost", itemDefs, cfg)
	return sails * (1 + boost) + Ships.effectSum(ship, "speed", itemDefs, cfg)
end

-- Voyage length: voyageSeconds / (1 + 0.1 L) / (1 + item speed)
-- (SPEC_SYSTEMS §6.1). Effect values are > 0 (validate), so it never
-- reaches 0 and never grows.
function Ships.duration(data, ship, seaId: number, cfg, itemDefs: { [string]: ItemDef }): number
	local byLevel =
		Voyage.duration(cfg.seas[seaId].voyageSeconds, Ships.levels(data, ship).speed, cfg.costCurve.timeDecay)
	-- Blackbeard's ship to a past sea (commit 5.4): x1.5 faster.
	return byLevel / (1 + Ships.itemSpeed(ship, itemDefs, cfg)) / Captains.speedMult(ship, data, seaId, itemDefs)
end

-- The sea a ship sails to: its class's own sea, or the furthest open sea
-- if that is nearer (owner, stage 3 plan, part 1, decision 2). A boat
-- keeps sailing to sea 2 after gate 3; only a new class goes further.
function Ships.routeSea(data, ship, cfg): number
	local def = cfg.shipClasses[ship.class]
	assert(def ~= nil, `unknown ship class {ship.class}`)
	return math.min(def.seaId, data.seaUnlocked)
end

-- Coins a minute from a ship's next voyages on its route. `priceOf(seaId)`
-- is the caller's coins per unit there now: the market price times any
-- sale multiplier (ftueBoost, coins boost).
function Ships.incomePerMinute(
	data,
	ship,
	cfg,
	itemDefs: { [string]: ItemDef },
	priceOf: (seaId: number) -> number
): number
	local seaId = Ships.routeSea(data, ship, cfg)
	local units = Ships.cargoUnits(data, ship, seaId, cfg, itemDefs)
	return units / Ships.duration(data, ship, seaId, cfg, itemDefs) * 60 * priceOf(seaId)
end

-- The fleet's income: the sum over its ships (owner, stage 3 plan).
function Ships.fleetIncomePerMinute(
	data,
	cfg,
	itemDefs: { [string]: ItemDef },
	priceOf: (seaId: number) -> number
): number
	local total = 0
	for _, ship in data.ships do
		total += Ships.incomePerMinute(data, ship, cfg, itemDefs, priceOf)
	end
	return total
end

-- The aurora (sea 7's first-entry event) while it covers the fleet's
-- next departures that roll an event, or nil. The boosts bar shows it by
-- the same rule.
function Ships.activeAurora(data)
	local aurora = data.boosts and data.boosts.aurora
	return if aurora ~= nil and (aurora.departuresLeft or 0) > 0 then aurora else nil
end

-- The aurora's x on mutation chances for a departure now: its mult while
-- it lasts, else 1. The one rule for Ships.send (which also spends a
-- departure of it) and Departures.chancesNow (which only reads it).
function Ships.auroraMult(data): number
	local aurora = Ships.activeAurora(data)
	return if aurora ~= nil then aurora.mult else 1
end

-- Departs `shipId` to its route sea (Ships.routeSea). `forcedEvent`
-- (Studio test tool only) replaces the rolled outcome without touching
-- chest pity. `eventMult` -- a storm's (Storms.eventMult; default 1)
-- multiplies the rolled chances of every event but "nothing".
function Ships.send(
	data,
	shipId: string,
	now: number,
	rng: RNGLike,
	cfg,
	itemDefs: { [string]: ItemDef },
	forcedEvent: string?,
	eventMult: number?
): (boolean, any, boolean?)
	local ship = data.ships[shipId]
	if ship == nil then
		return false, "no_ship", true
	end
	if Ships.state(ship, now) ~= "Idle" then
		return false, "not_idle"
	end
	local seaId = Ships.routeSea(data, ship, cfg)
	local event
	if forcedEvent ~= nil then
		event = forcedEvent
	else
		-- A departure that rolls spends one of the aurora's, the send on
		-- leave too.
		local mutationMult = Ships.auroraMult(data)
		local aurora = Ships.activeAurora(data)
		if aurora ~= nil then
			aurora.departuresLeft -= 1
		end
		local rolled = VoyageEvents.roll(rng, data.chestPity, cfg, mutationMult, eventMult)
		data.chestPity = rolled.chestPityNext
		event = rolled.outcome
	end
	local voyage = {
		seaId = seaId,
		departedAt = now,
		duration = Ships.duration(data, ship, seaId, cfg, itemDefs),
		cargo = Ships.cargoUnits(data, ship, seaId, cfg, itemDefs),
		event = event,
	}
	ship.voyage = voyage
	data.stats.voyages += 1
	return true, { shipId = shipId, seaId = seaId, duration = voyage.duration, cargo = voyage.cargo }
end

function Ships.warehouseEntry(data, resourceId: string)
	local entry = data.warehouse[resourceId]
	if entry == nil then
		entry = { units = 0, goldUnits = 0, rainbowUnits = 0 }
		data.warehouse[resourceId] = entry
	end
	return entry
end

function Ships.warehouseTotal(entry: { units: number, goldUnits: number, rainbowUnits: number }): number
	return entry.units + entry.goldUnits + entry.rainbowUnits
end

-- Unloads as much of an arrived ship's cargo as fits in the warehouse.
-- Golden and rainbow batches go to their own counters (§6.2). The ship is
-- Idle again only when nothing is left on board.
function Ships.claim(data, shipId: string, now: number, cfg): (boolean, any, boolean?)
	local ship = data.ships[shipId]
	if ship == nil then
		return false, "no_ship", true
	end
	if Ships.state(ship, now) ~= "Ready" then
		return false, "not_ready"
	end
	local voyage = ship.voyage
	local resourceId = cfg.seas[voyage.seaId].resourceId
	local entry = Ships.warehouseEntry(data, resourceId)
	local free = Ships.capacity(data.seaUnlocked, cfg) - Ships.warehouseTotal(entry)
	if free <= 0 then
		return false, "warehouse_full"
	end
	local moved = math.min(voyage.cargo, free)
	local mutation = nil
	if voyage.event == "golden_mutation" then
		entry.goldUnits += moved
		mutation = "gold"
	elseif voyage.event == "rainbow_mutation" then
		entry.rainbowUnits += moved
		mutation = "rainbow"
	else
		entry.units += moved
	end
	voyage.cargo -= moved
	-- The book's «Добыча» block (commit G): a mutation seen is marked.
	local mutationNew = mutation ~= nil and Catalog.markMutation(data, resourceId, mutation)
	local firstUnload = voyage.unloadStarted ~= true
	voyage.unloadStarted = true
	local event = voyage.event
	local seaId = voyage.seaId
	if voyage.cargo == 0 then
		ship.voyage = nil
	end
	return true,
		{
			shipId = shipId,
			seaId = seaId,
			resourceId = resourceId,
			moved = moved,
			remaining = voyage.cargo,
			mutation = mutation,
			mutationNew = mutationNew,
			event = event,
			firstUnload = firstUnload,
		}
end

export type AwayVoyage = {
	shipId: string,
	seaId: number,
	resourceId: string,
	cargo: number, -- units this claim moves or leaves on board
	toWarehouse: number,
	onBoard: number,
	event: string,
}

-- The "Корабли вернулись" window (SPEC_ENGAGEMENT §3.4): every ready
-- voyage (back while the player was away or before), or nil when there is
-- nothing to show -- no ready voyage, away for less than
-- cfg.returnScreen.minAwaySeconds, or lastLeftAt = 0 (never left, or a
-- profile from before it was kept).
--
-- Order: plain voyages first, then golden/rainbow batches, then chests,
-- each group in dock order -- "Забрать всё" claims in this order, so the
-- chest cards come last (SPEC_ENGAGEMENT §6.4). A voyage that already
-- started unloading has had its chest; it shows no event. The split
-- between warehouse and hold is what claiming in this order gives, so it
-- is worked out by doing exactly that on a copy of the profile.
function Ships.awaySummary(data, now: number, cfg): { voyages: { AwayVoyage }, total: number }?
	local lastLeftAt = data.stats.lastLeftAt or 0
	if lastLeftAt == 0 or now - lastLeftAt < cfg.returnScreen.minAwaySeconds then
		return nil
	end
	local copy = ProfileSchema.deepCopy(data)
	local ready = {}
	for dockIndex, shipId in Slots.shipOrder(copy.ships) do
		local ship = copy.ships[shipId]
		if Ships.state(ship, now) == "Ready" then
			local voyage = ship.voyage
			local event = voyage.event
			if voyage.unloadStarted and cfg.voyage.chestContents[event] ~= nil then
				event = "nothing"
			end
			local hint = VoyageEvents.hintFor(event)
			local rank = if hint == "chest" then 3 elseif hint == "mutation" then 2 else 1
			table.insert(ready, { shipId = shipId, event = event, rank = rank, dockIndex = dockIndex })
		end
	end
	if #ready == 0 then
		return nil
	end
	table.sort(ready, function(a, b)
		if a.rank ~= b.rank then
			return a.rank < b.rank
		end
		return a.dockIndex < b.dockIndex
	end)
	local voyages: { AwayVoyage } = {}
	local total = 0
	for _, entry in ready do
		local voyage = copy.ships[entry.shipId].voyage
		local seaId = voyage.seaId
		local ok, result = Ships.claim(copy, entry.shipId, now, cfg)
		local moved = if ok then result.moved else 0
		-- voyage.cargo is what is still on board (a full warehouse refuses).
		local onBoard = if ok then result.remaining else voyage.cargo
		table.insert(voyages, {
			shipId = entry.shipId,
			seaId = seaId,
			resourceId = cfg.seas[seaId].resourceId,
			cargo = moved + onBoard,
			toWarehouse = moved,
			onBoard = onBoard,
			event = entry.event,
		})
		total += moved + onBoard
	end
	return { voyages = voyages, total = total }
end

return Ships
