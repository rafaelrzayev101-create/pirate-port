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

local FREE_EGG = "free_egg"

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
	PlayerData.pushEvent(player, {
		kind = "egg",
		source = source,
		eggId = result.eggId,
		itemId = result.itemId,
		rarity = result.rarity,
		variant = result.variant,
		isNew = result.isNew,
	})
	for _, listener in openedListeners do
		task.spawn(listener, player, result)
	end
end

-- Opens a real-roll egg for free (eggs from chests). Returns the result.
function EggService.openFree(player: Player, eggId: string, source: string): { [string]: any }?
	local egg = eggs[eggId]
	if egg == nil then
		return nil
	end
	local result = PlayerData.update(player, function(data)
		return EggShop.roll(data, egg, rng, config, os.time())
	end)
	if result ~= nil then
		EggService.announce(player, result, source)
	end
	return result
end

local function open(player: Player, eggId: string, count: number)
	local ok, result, invalid = PlayerData.update(player, function(data)
		return EggShop.buy(data, eggId, count, rng, config, eggs, os.time())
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
	local data = PlayerData.get(player)
	if data == nil then
		return false, "not_loaded"
	end
	local state = data.rewards[FREE_EGG]
	if state == "claimed" then
		return false, "already_claimed"
	elseif state ~= "ready" then
		return false, "reward_not_ready", true
	end
	local freeEgg = config.ftue.freeEgg
	local result = PlayerData.update(player, function(profile)
		profile.rewards[FREE_EGG] = "claimed"
		return EggShop.openForced(profile, freeEgg.eggId, freeEgg.rarity, rng, eggs)
	end)
	EggService.announce(player, result, "free")
	return true
end

local function equip(player: Player, shipId: string, slotId: string, itemId: string, variant: string)
	local ok, result, invalid = PlayerData.update(player, function(data)
		local equipped, detail, bad = Items.equip(data, shipId, slotId, itemId, variant, config, items)
		if equipped then
			detail.fleetPower = Items.fleetPower(data, items, config)
		end
		return equipped, detail, bad
	end)
	if ok == nil then
		return false, "not_loaded"
	end
	if not ok then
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
	RewardService.register("ftue", FREE_EGG, claimFreeEgg)
	task.spawn(watchFreeEgg)
end

return EggService
