-- Egg_Open and Ship_Equip (SPEC_SYSTEMS §9) over EggShop and Items, plus
-- the first-minutes free egg (SPEC_ENGAGEMENT §2, 1:30): it becomes
-- "ready" after config.ftue.freeEggAtSeconds of play and is claimed
-- through Reward_Claim("ftue", "free_egg") with a guaranteed rare find.
--
-- Coin eggs are not paid randomness yet (coins can't be bought for Robux
-- before stage 5); PolicyService and the real odds window come with paid
-- offers (CLAUDE.md, Roblox rules).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EggShop = require(Shared.logic.EggShop)
local FtueEvents = require(Shared.logic.FtueEvents)
local Items = require(Shared.logic.Items)
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local eggs = require(Shared.data.eggs)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local RewardService = require(script.Parent.RewardService)
local PlotService = require(script.Parent.Parent.World.PlotService)

local EggService = {}

type Listener = (player: Player, result: { [string]: any }) -> ()

local FREE_EGG = FtueEvents.FREE_EGG_KEY

local rng = Random.new()
local openedListeners: { Listener } = {}
local equippedListeners: { Listener } = {}

function EggService.onOpened(listener: Listener)
	table.insert(openedListeners, listener)
end

function EggService.onEquipped(listener: Listener)
	table.insert(equippedListeners, listener)
end

-- Announces an opened egg to the client (ceremony) and to listeners.
function EggService.announce(player: Player, result: { [string]: any }, source: string)
	PlayerData.pushEvent(player, RewardService.eggEvent(result, source))
	for _, listener in openedListeners do
		task.spawn(listener, player, result)
	end
end

local function open(player: Player, eggId: string, count: number)
	local ok, result, invalid = PlayerData.update(player, function(data)
		return EggShop.buy(data, eggId, count, rng, config, eggs, os.time(), items)
	end)
	if ok == nil then
		return false, "not_loaded"
	end
	if not ok then
		if not invalid then
			PlayerData.pushEvent(player, { kind = "refused", reason = result })
		end
		return false, result, invalid
	end
	EggService.announce(player, result, "shop")
	return true
end

local function claimFreeEgg(player: Player)
	if PlayerData.get(player) == nil then
		return false, "not_loaded"
	end
	local ok, result, invalid = PlayerData.update(player, function(profile)
		return FtueEvents.claimFreeEgg(profile, rng, config, eggs, items, os.time())
	end)
	if not ok then
		return false, result, invalid
	end
	EggService.announce(player, result, "free")
	return true
end

local function equip(player: Player, shipId: string, slotId: string, itemId: string, variant: string)
	local ok, result, invalid = PlayerData.update(player, function(data)
		local equipped, detail, bad = Items.equip(data, shipId, slotId, itemId, variant, config, items, os.time())
		if equipped then
			detail.fleetPower = Items.fleetPower(data, items, config)
		end
		return equipped, detail, bad
	end)
	if ok == nil then
		return false, "not_loaded"
	end
	if not ok then
		if not invalid then
			PlayerData.pushEvent(player, { kind = "refused", reason = result })
		end
		return false, result, invalid
	end
	PlotService.syncPlot(player)
	PlayerData.pushEvent(player, {
		kind = "equipped",
		shipId = shipId,
		slotId = slotId,
		itemId = itemId,
		variant = variant,
		fleetPower = result.fleetPower,
	})
	for _, listener in equippedListeners do
		task.spawn(listener, player, result)
	end
	return true
end

-- Ship_Unequip (stage 3 plan, part 4, decision 3): back to the hold, at
-- the dock only.
local function unequip(player: Player, shipId: string, slotId: string)
	local ok, result, invalid = PlayerData.update(player, function(data)
		local done, detail, bad = Items.unequip(data, shipId, slotId, config, os.time())
		if done then
			detail.fleetPower = Items.fleetPower(data, items, config)
		end
		return done, detail, bad
	end)
	if ok == nil then
		return false, "not_loaded"
	end
	if not ok then
		if not invalid then
			PlayerData.pushEvent(player, { kind = "refused", reason = result })
		end
		return false, result, invalid
	end
	PlotService.syncPlot(player)
	PlayerData.pushEvent(player, {
		kind = "unequipped",
		shipId = shipId,
		slotId = slotId,
		itemId = result.itemId,
		variant = result.variant,
		fleetPower = result.fleetPower,
	})
	return true
end

-- Marks the free egg ready once enough play time has passed.
local function watchFreeEgg()
	while true do
		task.wait(1)
		for _, player in Players:GetPlayers() do
			local data = PlayerData.get(player)
			if
				data ~= nil
				and data.rewards[FREE_EGG] == nil
				and data.stats.playSeconds >= config.ftue.freeEggAtSeconds
			then
				PlayerData.update(player, function(profile)
					profile.rewards[FREE_EGG] = "ready"
				end)
			end
		end
	end
end

function EggService.init()
	Remotes.handle("Egg_Open", open)
	Remotes.handle("Ship_Equip", equip)
	Remotes.handle("Ship_Unequip", unequip)
	RewardService.register("ftue", FREE_EGG, claimFreeEgg)
	task.spawn(watchFreeEgg)
end

return EggService
