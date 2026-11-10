-- Inventory, catalog, equipment and fleet power, no Roblox API.
-- Inventory counts are per variant (normal/gold/rainbow, SPEC_SYSTEMS §3).
-- An equipped item is not in the inventory: equipping moves one copy into
-- the slot and returns the replaced one.
-- Actions return (true, result) or (false, reason, invalid).

local Economy = require("./Economy")
local Market = require("./Market")
local Numbers = require("./Numbers")
local Slots = require("./Slots")
local Ships = require("./Ships")
local Pets = require("./Pets")
local Captains = require("./Captains")

local Items = {}

-- The pseudo ship id of a worn pet in a merge plan (commit 5.3).
Items.PETS = "pets"

Items.VARIANTS = { "normal", "gold", "rainbow" }

local function entryFor(data, itemId: string)
	local entry = data.inventory[itemId]
	if entry == nil then
		entry = { normal = 0, gold = 0, rainbow = 0 }
		data.inventory[itemId] = entry
	end
	return entry
end

function Items.count(data, itemId: string, variant: string): number
	local entry = data.inventory[itemId]
	return if entry then entry[variant] or 0 else 0
end

-- Adds copies and marks the catalog; true if this item/variant is new.
function Items.add(data, itemId: string, variant: string, n: number?): boolean
	local entry = entryFor(data, itemId)
	entry[variant] += n or 1
	local catalog = data.catalog[itemId]
	if catalog == nil then
		catalog = { normal = false, gold = false, rainbow = false }
		data.catalog[itemId] = catalog
	end
	local isNew = not catalog[variant]
	catalog[variant] = true
	return isNew
end

function Items.remove(data, itemId: string, variant: string, n: number?): boolean
	local amount = n or 1
	local entry = data.inventory[itemId]
	if entry == nil or (entry[variant] or 0) < amount then
		return false
	end
	entry[variant] -= amount
	return true
end

Items.AUTO_SELL_RARITIES = { common = true, uncommon = true }

-- Item_AutoSell (stage 3 plan, part 4, decision 2): the "sell commons /
-- uncommons" checkboxes. Saved at any time; they act from 10:00 of play.
function Items.setAutoSell(data, rarity: string, enabled: boolean): (boolean, any, boolean?)
	if not Items.AUTO_SELL_RARITIES[rarity] or type(enabled) ~= "boolean" then
		return false, "bad_setting", true
	end
	data.settings.autoSell[rarity] = enabled
	return true, { rarity = rarity, enabled = enabled }
end

-- Whether a find just added by an egg is sold at once (stage 3 plan,
-- part 4, decision 2; SPEC_SYSTEMS §5): the checkbox of its rarity is on,
-- it is a normal copy already in the catalog before (never a new one),
-- the hold keeps one merge of its copies besides it (GAME_DESIGN §5: three
-- make a gold, the rest is sold), "Надеть" has no slot for it, and the
-- sale itself is open (from 10:00, sellable).
function Items.autoSellDue(data, itemId: string, variant: string, isNew: boolean, cfg, itemDefs): boolean
	local def = itemDefs[itemId]
	local settings = data.settings and data.settings.autoSell
	if def == nil or settings == nil or not settings[def.rarity] or variant ~= "normal" or isNew then
		return false
	end
	if data.stats.playSeconds < cfg.ftue.quietEvents.untilSeconds or not Items.sellable(itemId, cfg, itemDefs) then
		return false
	end
	local keep = cfg.merge.requirements[Ships.VARIANT_TIER.normal]
	if Items.count(data, itemId, variant) <= keep then
		return false
	end
	-- A pet is kept while «Надеть» has a pet slot for it (commit 5.3).
	if def.kind == Pets.KIND then
		return Pets.bestSlot(data, itemId, variant, cfg, itemDefs) == nil
	end
	return Items.slotFor(data, itemId, variant, cfg, itemDefs) == nil
end

-- Whether an item is a shipyard good "only from the shipyard" (no
-- `inEggs`: the pine board) -- the engine of sea 7 is in sea 7's eggs too
-- (commit 5.6b).
function Items.shipyardOnly(itemId: string, cfg): boolean
	for _, good in cfg.shipyard.goods do
		if good.itemId == itemId and not good.inEggs then
			return true
		end
	end
	return false
end

-- Whether an item can be sold at all: the secret rarity has no price in
-- the documents, and goods only from the shipyard (the pine board) can't
-- be bought back past the hull slots (stage 3 plan, part 4, decision 1).
function Items.sellable(itemId: string, cfg, itemDefs): boolean
	local def = itemDefs[itemId]
	if def == nil or cfg.items.sellFrac[def.rarity] == nil then
		return false
	end
	return not Items.shipyardOnly(itemId, cfg)
end

-- What one copy sells for (SPEC_SYSTEMS §5): by the item's own sea, no
-- coin multipliers.
function Items.sellValue(itemId: string, variant: string, cfg, itemDefs): number
	local def = itemDefs[itemId]
	return Economy.sellValue(def.rarity, variant, def.seaId or 1, cfg)
end

-- Item_Sell (SPEC_SYSTEMS §5, §9; stage 3 plan, part 4, decision 1):
-- `count` copies from the hold (equipped ones are not for sale) for
-- sellValue each, whole coins with the fraction kept in coinRemainder.
-- No coin multipliers and no totalEarned: buying eggs to sell the finds
-- must not print money or inflate "earned". The catalog mark stays.
-- Not before the first ten minutes are over (a refusal without a strike:
-- play time may differ by a second between client and server).
function Items.sell(data, itemId: string, variant: string, count: number, cfg, itemDefs): (boolean, any, boolean?)
	if itemDefs[itemId] == nil then
		return false, "unknown_item", true
	end
	if cfg.items.sellVariantMultiplier[variant] == nil then
		return false, "bad_variant", true
	end
	if not Numbers.isPositiveFiniteInteger(count) then
		return false, "bad_count", true
	end
	if not Items.sellable(itemId, cfg, itemDefs) then
		return false, "not_sellable", true
	end
	if data.stats.playSeconds < cfg.ftue.quietEvents.untilSeconds then
		return false, "sell_locked"
	end
	if not Items.remove(data, itemId, variant, count) then
		return false, "not_in_hold"
	end
	local value = Items.sellValue(itemId, variant, cfg, itemDefs) * count
	local coins, remainder = Market.applyRevenue(data.coinRemainder, value)
	data.coinRemainder = remainder
	data.coins += coins
	return true, { itemId = itemId, variant = variant, count = count, coins = coins }
end

-- Item power at its variant's tier (normal x1, gold x3, rainbow x20).
function Items.power(def, variant: string, cfg): number
	return Ships.variantPower(def, variant, cfg)
end

-- Fleet power: the power of every equipped item of every ship (boards
-- have 0; SPEC_SYSTEMS §9, Boss_Fight).
function Items.fleetPower(data, itemDefs, cfg): number
	local total = 0
	for _, ship in data.ships do
		for _, equipped in ship.equipped do
			local def = itemDefs[equipped.id]
			if def ~= nil then
				total += Items.power(def, equipped.variant, cfg)
			end
		end
	end
	return total
end

-- How good an item is in its slot, for "Надень" (stage 3 plan, part 2,
-- decision 8): the value of its effect first (a missing effect counts as 0
-- of the same type), then its power. Items of one kind (and one crew role)
-- share an effect type, so the values compare like with like.
local function better(aValue: number, aPower: number, bValue: number, bPower: number): boolean
	-- Tolerance: 0.1 x 3 is 0.30000000000000004, and rounding noise must not
	-- swap an item for one that only looks better.
	if math.abs(aValue - bValue) > 1e-9 then
		return aValue > bValue
	end
	return aPower > bPower
end

-- "Надень" replaces an equipped item only with one no worse in either
-- number and better in one (stage 3 plan, part 2, decision 8, as amended
-- in commit 3): it never trades fleet power for a percent, or a percent for
-- power -- that choice is the player's, by hand.
local function dominates(aValue: number, aPower: number, bValue: number, bPower: number): boolean
	local valueNoWorse = aValue >= bValue - 1e-9
	local powerNoWorse = aPower >= bPower
	return valueNoWorse and powerNoWorse and (aValue > bValue + 1e-9 or aPower > bPower)
end

function Items.equip(data, shipId: string, slotId: string, itemId: string, variant: string, cfg, itemDefs, now: number)
	assert(type(now) == "number", "Items.equip needs now")
	local ship = data.ships[shipId]
	if ship == nil then
		return false, "no_ship", true
	end
	local def = itemDefs[itemId]
	if def == nil then
		return false, "unknown_item", true
	end
	local slotKind = Slots.kindOf(ship.class, slotId, cfg)
	if slotKind == nil or slotKind ~= def.kind then
		return false, "wrong_slot", true
	end
	-- Replacing only at the dock (stage 3 plan, part 4, decision 3; a ship
	-- back with its cargo is at its dock too, commit 5.6a): a voyage's
	-- cargo and length are fixed at departure, so swapping items off a
	-- ship at sea would let one board serve every departure. An empty slot
	-- can be filled at sea ("Надень" of the first minutes).
	if Items.count(data, itemId, variant) < 1 then
		return false, "not_owned", true
	end
	if ship.equipped[slotId] ~= nil and not Ships.atDock(ship, now) then
		return false, "ship_at_sea"
	end
	Items.remove(data, itemId, variant)
	local previous = ship.equipped[slotId]
	if previous ~= nil then
		entryFor(data, previous.id)[previous.variant] += 1
	end
	ship.equipped[slotId] = { id = itemId, variant = variant }
	return true, { shipId = shipId, slotId = slotId, replaced = previous }
end

-- Ship_Unequip (stage 3 plan, part 4, decision 3): the item in a slot of
-- a ship at its dock (Idle or back with its cargo, commit 5.6a) back to
-- the hold. Replacing by hand is unequip, then
-- "Надеть". A ship at sea, an empty slot (a repeated press) and the first
-- ten minutes (play time may differ by a second) are refusals without a
-- strike; a foreign ship or a slot the class doesn't have is garbage.
function Items.unequip(data, shipId: string, slotId: string, cfg, now: number): (boolean, any, boolean?)
	assert(type(now) == "number", "Items.unequip needs now")
	local ship = data.ships[shipId]
	if ship == nil then
		return false, "no_ship", true
	end
	if Slots.kindOf(ship.class, slotId, cfg) == nil then
		return false, "wrong_slot", true
	end
	if data.stats.playSeconds < cfg.ftue.quietEvents.untilSeconds then
		return false, "unequip_locked"
	end
	if not Ships.atDock(ship, now) then
		return false, "ship_at_sea"
	end
	local equipped = ship.equipped[slotId]
	if equipped == nil then
		return false, "slot_empty"
	end
	ship.equipped[slotId] = nil
	entryFor(data, equipped.id)[equipped.variant] += 1
	return true, { shipId = shipId, slotId = slotId, itemId = equipped.id, variant = equipped.variant }
end

-- The first equipped copy of itemId/variant in dock order, if any.
function Items.firstEquipped(data, itemId: string, variant: string, cfg): (string?, string?)
	for _, shipId in Slots.shipOrder(data.ships) do
		local ship = data.ships[shipId]
		for _, slotId in Slots.ids(ship.class, cfg) do
			local equipped = ship.equipped[slotId]
			if equipped ~= nil and equipped.id == itemId and equipped.variant == variant then
				return shipId, slotId
			end
		end
	end
	return nil, nil
end

-- How a merge of itemId/variant would be paid: copies from the inventory
-- first, at most one equipped copy (SPEC_SYSTEMS §9). Returns
-- (fromInventory, shipId, slotId) or nil when there aren't enough copies.
function Items.mergePlan(data, itemId: string, variant: string, cfg): (number?, string?, string?)
	local tier = Ships.VARIANT_TIER[variant]
	local needed = if tier then cfg.merge.requirements[tier] else nil
	if needed == nil then
		return nil
	end
	local held = Items.count(data, itemId, variant)
	if held >= needed then
		return needed, nil, nil
	end
	if held == needed - 1 then
		local shipId, slotId = Items.firstEquipped(data, itemId, variant, cfg)
		if shipId ~= nil then
			return held, shipId, slotId
		end
		-- A worn pet counts as the one worn copy (commit 5.3): "pets".
		local petSlot = Pets.firstWorn(data, itemId, variant, cfg)
		if petSlot ~= nil then
			return held, Items.PETS, petSlot
		end
	end
	return nil
end

-- Item_Merge: always succeeds when there are enough copies (no randomness,
-- CLAUDE.md). 3 normal -> 1 gold, 5 gold -> 1 rainbow. If an equipped copy
-- was used, the result goes into its slot; otherwise to the inventory.
function Items.merge(data, itemId: string, variant: string, cfg, itemDefs)
	if itemDefs[itemId] == nil then
		return false, "unknown_item", true
	end
	local tier = Ships.VARIANT_TIER[variant]
	if tier == nil or cfg.merge.requirements[tier] == nil then
		return false, "top_tier", true
	end
	local fromInventory, shipId, slotId = Items.mergePlan(data, itemId, variant, cfg)
	if fromInventory == nil then
		return false, "not_enough_copies"
	end
	local result = Items.VARIANTS[tier + 1]
	Items.remove(data, itemId, variant, fromInventory)
	local isNew
	if shipId == Items.PETS then
		data.pets.equipped[slotId :: string] = { id = itemId, variant = result }
		local catalog = data.catalog[itemId]
		isNew = catalog == nil or not catalog[result]
		Items.add(data, itemId, result, 0)
	elseif shipId ~= nil then
		data.ships[shipId].equipped[slotId :: string] = { id = itemId, variant = result }
		local catalog = data.catalog[itemId]
		isNew = catalog == nil or not catalog[result]
		Items.add(data, itemId, result, 0)
	else
		isNew = Items.add(data, itemId, result)
	end
	data.stats.merges += 1
	return true, { itemId = itemId, from = variant, to = result, shipId = shipId, slotId = slotId, isNew = isNew }
end

-- Where "Надень" puts an item: the first empty slot of its kind in dock
-- order, else, of the items of that kind (for crew, of the same role) the
-- new one dominates -- no worse in both numbers, better in one -- the
-- weakest. nil when no slot would improve without a trade.
function Items.bestSlot(data, itemId: string, variant: string, cfg, itemDefs): (string?, string?)
	local def = itemDefs[itemId]
	if def == nil then
		return nil, nil
	end
	-- While these copies can merge, offer only the merge: equipping one of
	-- them (say, a crab board onto boat 2's empty hull) would leave two
	-- equipped copies, and a merge takes at most one, so it could never
	-- happen again.
	if Items.mergePlan(data, itemId, variant, cfg) ~= nil then
		return nil, nil
	end
	-- Shipyard goods (boards) also install themselves when bought
	-- (Shipyard.buyGoods), as normal copies. With one normal copy short of
	-- a merge, equipping one now would send the next purchase to another
	-- hull -- again two equipped copies, no merge -- so keep them in the
	-- hold: the next purchase completes the merge instead.
	-- Only goods "only from the shipyard": the engine's copies come from
	-- sea 7's eggs too (commit 5.6b), no purchase is waited for.
	local soldAtShipyard = Items.shipyardOnly(itemId, cfg)
	local needed = cfg.merge.requirements[Ships.VARIANT_TIER.normal]
	if soldAtShipyard and variant == "normal" and Items.count(data, itemId, variant) >= needed - 1 then
		return nil, nil
	end
	return Items.slotFor(data, itemId, variant, cfg, itemDefs)
end

-- What the client's "Надеть" offers (stage 3 plan, part 4, decision 3):
-- bestSlot, but a replacement only on a ship at its dock (Ships.atDock:
-- Idle or back with its cargo) -- the server refuses one at sea. An empty slot always comes first in bestSlot, so a
-- replacement means there is none; then the best one among ships at the
-- dock.
--
-- bestSlot keeps shipyard boards in the hold while the next purchase could
-- complete a merge; once no board can be bought (boardsBought at the
-- fleet's hulls), that never comes, so the plain rank decides -- or boards
-- taken off by "Снять" would be stuck with empty hulls (no "Надеть", no
-- purchase, no sale, no merge).
function Items.bestSlotAtDock(data, itemId: string, variant: string, cfg, itemDefs, now: number): (string?, string?)
	assert(type(now) == "number", "Items.bestSlotAtDock needs now")
	local boardsCapped = false
	for _, goods in cfg.shipyard.goods do
		if goods.itemId == itemId and not goods.inEggs then
			boardsCapped = data.shipyard.boardsBought >= Slots.fleetCount(data, "plank", cfg)
		end
	end
	local function pick(view): (string?, string?)
		local shipId, slotId = Items.bestSlot(view, itemId, variant, cfg, itemDefs)
		if shipId == nil and boardsCapped and Items.mergePlan(view, itemId, variant, cfg) == nil then
			shipId, slotId = Items.slotFor(view, itemId, variant, cfg, itemDefs)
		end
		return shipId, slotId
	end
	local shipId, slotId = pick(data)
	if shipId == nil or slotId == nil then
		return nil, nil
	end
	local ship = data.ships[shipId]
	if ship.equipped[slotId] == nil or Ships.atDock(ship, now) then
		return shipId, slotId
	end
	local view = table.clone(data)
	view.ships = {}
	for id, other in data.ships do
		if Ships.atDock(other, now) then
			view.ships[id] = other
		end
	end
	return pick(view)
end

-- Slot ids of one kind by n ("<kind>_<n>", Slots.ids), built once.
local slotIdCache: { [string]: { string } } = {}
local function slotIdsOf(kind: string): { string }
	local ids = slotIdCache[kind]
	if ids == nil then
		ids = setmetatable({}, {
			__index = function(list, n: number)
				local id = `{kind}_{n}`
				rawset(list, n, id)
				return id
			end,
		}) :: any
		slotIdCache[kind] = ids
	end
	return ids :: { string }
end

-- The slot "Надеть" would put a copy into, by rank alone: the first empty
-- slot of its kind in dock order, else the weakest equipped item it beats
-- in both numbers (crew of another role is never replaced). No merge or
-- shipyard rule: auto-sell asks this, so a find with a slot is kept even
-- while a merge of its copies is ready.
function Items.slotFor(data, itemId: string, variant: string, cfg, itemDefs): (string?, string?)
	local def = itemDefs[itemId]
	if def == nil then
		return nil, nil
	end
	if def.kind == nil then
		return nil, nil
	end
	local newValue, newPower = Ships.variantValue(def, variant, cfg), Items.power(def, variant, cfg)
	local weakestShip, weakestSlot = nil, nil
	local weakestValue, weakestPower = math.huge, math.huge
	-- Only the slots of the item's kind, in slot order (n ascending, as in
	-- Slots.ids): the rank of the others never matters.
	local ids = slotIdsOf(def.kind)
	for _, shipId in Slots.shipOrder(data.ships) do
		local ship = data.ships[shipId]
		local count = cfg.shipClasses[ship.class].slots[def.kind] or 0
		for n = 1, count do
			local slotId = ids[n]
			local current = ship.equipped[slotId]
			if current == nil then
				return shipId, slotId
			end
			local currentDef = itemDefs[current.id]
			-- Crew of another role is never replaced, only joined; nor a
			-- captain whose skill works on this ship by one without that
			-- skill (stage 3 plan, reading 8; commit 5.4).
			local keepsSkill = currentDef ~= nil
				and def.kind == Captains.KIND
				and currentDef.perks ~= nil
				and Captains.skillWorks(currentDef, data, Ships.routeSea(data, ship, cfg), cfg)
				and not Captains.sameSkill(def, currentDef)
			if not keepsSkill and (currentDef == nil or currentDef.role == def.role) then
				local value = if currentDef then Ships.variantValue(currentDef, current.variant, cfg) else 0
				local power = if currentDef then Items.power(currentDef, current.variant, cfg) else 0
				-- Of the items the new one beats in both numbers, the weakest.
				if dominates(newValue, newPower, value, power) and better(weakestValue, weakestPower, value, power) then
					weakestShip, weakestSlot, weakestValue, weakestPower = shipId, slotId, value, power
				end
			end
		end
	end
	return weakestShip, weakestSlot
end

return Items
