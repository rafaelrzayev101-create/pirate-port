-- The first minutes (SPEC_ENGAGEMENT §2), no Roblox API.
--
-- Funnel steps are read from the profile's state, not stored as separate
-- flags: a step counts once the state shows it happened. advance() moves
-- flags.onboardingStep forward through consecutive done steps, so each
-- step is logged exactly once and in order, even if the player did
-- something early (an egg merge before the crab, say).
--
-- goal() picks the one thing the goal bar shows (exactly one goal and one
-- hint at a time): the scripted step while the first minutes last, then a
-- ready merge, the rebuild into the sea's class (or saving for it), a
-- sea's open boss, then the nearest of gate and egg guarantee -- or, once
-- the last sea of the launch is open (its gate is closed), the cheapest
-- level.

local Boss = require("./Boss")
local Catalog = require("./Catalog")
local CatalogRewards = require("./CatalogRewards")
local Gates = require("./Gates")
local Items = require("./Items")
local Shipyard = require("./Shipyard")
local Ships = require("./Ships")
local Slots = require("./Slots")
local Voyage = require("./Voyage")

local Onboarding = {}

local function anyFleetPowerEquipped(data, itemDefs): boolean
	for _, ship in data.ships do
		for _, equipped in ship.equipped do
			local def = itemDefs[equipped.id]
			if def ~= nil and def.power > 0 then
				return true
			end
		end
	end
	return false
end

-- SPEC_ENGAGEMENT §2 funnel, steps 1-10 (11 starter pack: stage 5; 12
-- catalog 10% at 15:00: stage 3).
Onboarding.STEPS = {
	{
		name = "spawned",
		done = function()
			return true
		end,
	},
	{
		name = "first_voyage_sent",
		done = function(data)
			return data.stats.voyages >= 1
		end,
	},
	{
		name = "first_sale",
		done = function(data)
			return data.stats.sales >= 1
		end,
	},
	{
		name = "first_purchase",
		done = function(data)
			return data.shipyard.boardsBought >= 1
		end,
	},
	{
		name = "free_egg_opened",
		done = function(data)
			return data.rewards.free_egg == "claimed"
		end,
	},
	{
		name = "item_equipped",
		done = function(data, itemDefs)
			return anyFleetPowerEquipped(data, itemDefs)
		end,
	},
	{
		name = "gate_2_unlocked",
		done = function(data)
			return data.seaUnlocked >= 2
		end,
	},
	{
		name = "second_dock",
		done = function(data)
			return data.docks >= 2
		end,
	},
	{
		name = "boss1_defeated",
		done = function(data)
			return data.bosses.old_crab == "defeated"
		end,
	},
	{
		name = "first_merge",
		done = function(data)
			return data.stats.merges >= 1
		end,
	},
}

-- Funnel step 12 (SPEC_ENGAGEMENT §2, stage 3 plan commit G): 15:00 of
-- play, logged once by its own flag -- the steps before it advance in
-- order and step 11 (the starter pack) comes with stage 5.
Onboarding.MIN15 = { step = 12, name = "reached_min_15" }

function Onboarding.min15Due(data, cfg): boolean
	return not data.flags.reachedMin15 and data.stats.playSeconds >= cfg.ftue.reachedMin15Seconds
end

-- Sets the flag when due; true once.
function Onboarding.markMin15(data, cfg): boolean
	if not Onboarding.min15Due(data, cfg) then
		return false
	end
	data.flags.reachedMin15 = true
	return true
end

-- Moves onboardingStep forward; returns the newly reached steps
-- ({ step, name }) in order, for funnel logging.
function Onboarding.advance(data, itemDefs): { { step: number, name: string } }
	local reached = {}
	local step = data.flags.onboardingStep
	while step < #Onboarding.STEPS do
		local nextStep = Onboarding.STEPS[step + 1]
		if not nextStep.done(data, itemDefs) then
			break
		end
		step += 1
		table.insert(reached, { step = step, name = nextStep.name })
	end
	data.flags.onboardingStep = step
	return reached
end

export type Goal = {
	id: string,
	progress: number?,
	current: number?,
	target: number?,
	secondsLeft: number?,
	action: { kind: string, args: { any } }?,
	arrow: string?, -- plot anchor the hint arrow points at
	classId: string?, -- rebuild goals: the class on sale; level: the class
	bossId: string?, -- boss_sea: the boss
	seaId: number?, -- catalog: the book's section
	track: string?, -- level: "cargo" or "speed"
	waiting: boolean?, -- save_for_rebuild with the coins: the ship is away
}

-- The rebuild into the furthest sea's class (stage 3 plan, part 1,
-- decision 4), only when it raises the ship's coins a minute: a new class
-- starts its levels at 0, so a well-levelled old ship can earn more.
-- "rebuild" when it can be bought now; "save_for_rebuild" when the coins
-- are short or every ship it could rebuild is at sea (a ship back with
-- its cargo stands at its dock, commit 5.6a).
local function rebuildGoal(data, cfg, itemDefs, now: number): Goal?
	local offer = Shipyard.rebuildOffer(data, cfg, now)
	if offer == nil then
		return nil
	end
	local before, after = Shipyard.rebuildIncome(data, offer, cfg, itemDefs)
	if after <= before then
		return nil
	end
	if offer.blocker == nil then
		return {
			id = "rebuild",
			classId = offer.classId,
			action = { kind = "open_shop", args = {} },
			arrow = "Shipyard",
		}
	end
	return {
		id = "save_for_rebuild",
		classId = offer.classId,
		progress = math.min(1, data.coins / offer.price),
		current = data.coins,
		target = offer.price,
		waiting = offer.blocker == "ship_at_sea" and data.coins >= offer.price,
	}
end

local function shipStates(data, now: number)
	local idle, atSea, ready = {}, {}, {}
	for _, shipId in Slots.shipOrder(data.ships) do
		local state = Ships.state(data.ships[shipId], now)
		table.insert(if state == "Idle" then idle elseif state == "AtSea" then atSea else ready, shipId)
	end
	return idle, atSea, ready
end

local function gateGoal(data, cfg): Goal?
	local nextSea = data.seaUnlocked + 1
	local sea = cfg.seas[nextSea]
	if sea == nil or sea.gateCostToEnter == nil or nextSea > cfg.launchLastSea then
		return nil
	end
	local price = Voyage.gateCost(nextSea, cfg)
	return {
		id = "gate",
		progress = math.clamp(data.coins / price, 0, 1),
		current = data.coins,
		target = price,
		action = if data.coins >= price then { kind = "gate", args = { nextSea } } else nil,
	}
end

-- After the last sea of the launch (owner's answer 5, stage 3 plan): the
-- cheapest cargo or speed level of the fleet's furthest class, cargo on a
-- tie. Its button opens the shipyard once the coins are there.
-- The furthest sea's section of the book while a threshold of its
-- rewards is still to come (commits G and H): the progress runs to the
-- nearest one not granted yet (ceil(pct x rows / 100) rows); pressing it
-- opens the book there.
local function catalogGoal(data, cfg, itemDefs): Goal?
	local seaId = math.min(data.seaUnlocked, cfg.launchLastSea)
	local found, total = Catalog.progress(data, seaId, itemDefs, cfg)
	if total == 0 then
		return nil
	end
	for _, pct in cfg.catalog.rewards.thresholds do
		if data.rewards[CatalogRewards.key(seaId, pct)] ~= "claimed" then
			local target = math.ceil(pct * total / 100)
			return {
				id = "catalog",
				seaId = seaId,
				progress = math.clamp(found / target, 0, 1),
				current = found,
				target = target,
				action = { kind = "open_catalog", args = { seaId } },
			}
		end
	end
	return nil
end

local function levelGoal(data, cfg): Goal?
	if not Shipyard.upgradesUnlocked(data, cfg) then
		return nil
	end
	local class, classSea = nil, -math.huge
	for _, shipId in Slots.shipOrder(data.ships) do
		local candidate = data.ships[shipId].class
		local seaId = cfg.shipClasses[candidate].seaId
		if seaId > classSea then
			class, classSea = candidate, seaId
		end
	end
	if class == nil then
		return nil
	end
	local track, price = "cargo", Shipyard.upgradePrice(data, class, "cargo", cfg)
	local speedPrice = Shipyard.upgradePrice(data, class, "speed", cfg)
	if speedPrice < price then
		track, price = "speed", speedPrice
	end
	return {
		id = "level",
		classId = class,
		track = track,
		progress = math.clamp(data.coins / price, 0, 1),
		current = data.coins,
		target = price,
		action = if data.coins >= price then { kind = "open_shop", args = {} } else nil,
		arrow = if data.coins >= price then "Shipyard" else nil,
	}
end

-- A sea's boss, open and not yet beaten (owner's answer 7): the lowest
-- sea's, once the fleet is strong enough for it. A boss out of reach is
-- no next step: the gate stays the goal, and the boss's own bar by the
-- pier shows the shortfall.
local function bossGoal(data, cfg, itemDefs): Goal?
	local found, foundSea = nil, math.huge
	for bossId, def in cfg.bosses do
		if def.seaId ~= nil and def.seaId < foundSea and Boss.status(data, bossId) == "available" then
			found, foundSea = bossId, def.seaId
		end
	end
	if found == nil then
		return nil
	end
	local need = Boss.requiredPower(cfg.bosses[found], cfg, itemDefs)
	local power = Boss.effectivePower(data, cfg, itemDefs)
	if power < need then
		return nil
	end
	return {
		id = "boss_sea",
		bossId = found,
		progress = 1,
		action = { kind = "fight", args = { found } },
		arrow = "BossSpot",
	}
end

-- First hold item with a merge ready, in id order.
local function mergeGoal(data, cfg, itemDefs): Goal?
	local ids = {}
	for itemId in data.inventory do
		table.insert(ids, itemId)
	end
	table.sort(ids)
	for _, itemId in ids do
		if itemDefs[itemId] ~= nil then
			for _, variant in Items.VARIANTS do
				if Items.mergePlan(data, itemId, variant, cfg) ~= nil then
					return { id = "merge", progress = 1, action = { kind = "merge", args = { itemId, variant } } }
				end
			end
		end
	end
	return nil
end

local function equipGoal(data, cfg, itemDefs, now: number): Goal?
	local ids = {}
	for itemId in data.inventory do
		table.insert(ids, itemId)
	end
	table.sort(ids)
	for _, itemId in ids do
		local def = itemDefs[itemId]
		if def ~= nil and def.power > 0 then
			for _, variant in Items.VARIANTS do
				if Items.count(data, itemId, variant) > 0 then
					local shipId, slotId = Items.bestSlotAtDock(data, itemId, variant, cfg, itemDefs, now)
					if shipId ~= nil then
						return { id = "equip", action = { kind = "equip", args = { shipId, slotId, itemId, variant } } }
					end
				end
			end
		end
	end
	return nil
end

-- The voyage loop's own next step, if there is one to press.
local function voyageGoal(data, now: number): Goal?
	local idle, atSea, ready = shipStates(data, now)
	if #ready > 0 then
		return { id = "claim", action = { kind = "claim", args = ready }, arrow = "Dock1" }
	end
	if #idle > 0 then
		return { id = "send", action = { kind = "send", args = idle }, arrow = "Dock1" }
	end
	if #atSea > 0 then
		local voyage = data.ships[atSea[1]].voyage
		local left = math.max(0, Ships.readyAt(voyage) - now)
		return { id = "at_sea", progress = 1 - left / voyage.duration, secondsLeft = math.ceil(left) }
	end
	return nil
end

-- `view.now` is server time; `view.dockReadyAt` the building site's
-- ReadyAt (os.time) when there is one.
function Onboarding.goal(data, cfg, itemDefs, view: { now: number, dockReadyAt: number? }): Goal?
	local step = data.flags.onboardingStep
	local now = view.now

	if step < 3 then
		-- Steps 1-2: the first voyage and its automatic sale.
		local goal = voyageGoal(data, now)
		if goal ~= nil then
			return goal
		end
		return { id = "unloading" }
	end
	if step < 4 then
		local price = cfg.shipyard.goods.plank_pine.price
		local blocker = Shipyard.boardBlocker(data, cfg)
		if blocker == nil then
			if data.coins >= price then
				return { id = "buy_board", action = { kind = "open_shop", args = {} }, arrow = "Shipyard" }
			end
			return { id = "save_for_board", progress = data.coins / price, current = data.coins, target = price }
		end
	end
	if step < 5 and data.rewards.free_egg == "ready" then
		return { id = "free_egg", action = { kind = "free_egg", args = {} } }
	end
	if step < 6 and data.rewards.free_egg == "claimed" then
		local goal = equipGoal(data, cfg, itemDefs, view.now)
		if goal ~= nil then
			return goal
		end
	end
	if step < 7 then
		return gateGoal(data, cfg)
	end
	if step < 8 then
		local status = Gates.dock2Status(data, cfg)
		if status == "building" or status == "ready" then
			return {
				id = "dock_building",
				secondsLeft = if view.dockReadyAt then math.max(0, math.ceil(view.dockReadyAt - now)) else nil,
			}
		end
	end
	if step < 9 and data.bosses.old_crab == "available" then
		return { id = "boss", action = { kind = "fight", args = { "old_crab" } }, arrow = "BossSpot" }
	end
	if step < 10 then
		local goal = mergeGoal(data, cfg, itemDefs)
		if goal ~= nil then
			return goal
		end
	end
	-- After the script: a ready merge, the rebuild, then the nearest of
	-- egg guarantee and gate. Past the launch's last sea the gate is
	-- closed and the end of the chain is the cheapest level instead (the
	-- guarantee stood beside the gate; owner's answer 5).
	local merge = mergeGoal(data, cfg, itemDefs)
	if merge ~= nil then
		return merge
	end
	local rebuild = rebuildGoal(data, cfg, itemDefs, now)
	if rebuild ~= nil then
		return rebuild
	end
	local boss = bossGoal(data, cfg, itemDefs)
	if boss ~= nil then
		return boss
	end
	if data.seaUnlocked >= cfg.launchLastSea then
		-- «The nearest level, then the catalog» (stage 3 plan, part 3
		-- reading 8; commit G): a level the coins reach, else the furthest
		-- sea's section while it is short of 100%, else the level's saving.
		local level = levelGoal(data, cfg)
		if level ~= nil and level.action ~= nil then
			return level
		end
		local book = catalogGoal(data, cfg, itemDefs)
		if book ~= nil then
			return book
		end
		return level
	end
	local gate = gateGoal(data, cfg)
	local best = gate
	for eggId, count in data.pity do
		local tier = string.match(eggId, "_(%a+)$")
		local pity = tier and cfg.eggs.pity[tier]
		if pity ~= nil and count > 0 then
			local progress = count / pity.guaranteeAfter
			if best == nil or progress > (best.progress or 0) then
				best = { id = "pity", progress = progress, current = count, target = pity.guaranteeAfter }
			end
		end
	end
	return best
end

return Onboarding
