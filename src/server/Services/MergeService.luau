-- Item_Merge (SPEC_SYSTEMS §9) over Items.merge: always succeeds with
-- enough copies (no randomness), hold copies first, at most one equipped.
-- Item_Sell over Items.sell: copies from the hold for coins (stage 3 plan,
-- part 4, decision 1). Item_AutoSell sets the auto-sell checkboxes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.logic.Items)
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local PlotService = require(script.Parent.Parent.World.PlotService)

local MergeService = {}

type Listener = (player: Player, result: { [string]: any }) -> ()

local mergedListeners: { Listener } = {}

function MergeService.onMerged(listener: Listener)
	table.insert(mergedListeners, listener)
end

local function merge(player: Player, itemId: string, variant: string)
	local ok, result, invalid = PlayerData.update(player, function(data)
		return Items.merge(data, itemId, variant, config, items)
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
	-- A worn pet's merge (commit 5.3) changes no ship: PetService redraws it.
	if result.shipId ~= nil and result.shipId ~= Items.PETS then
		PlotService.syncPlot(player)
	end
	PlayerData.pushEvent(player, {
		kind = "merged",
		itemId = result.itemId,
		to = result.to,
		shipId = result.shipId,
		isNew = result.isNew,
	})
	for _, listener in mergedListeners do
		task.spawn(listener, player, result)
	end
	return true
end

local function sell(player: Player, itemId: string, variant: string, count: number)
	local ok, result, invalid = PlayerData.update(player, function(data)
		return Items.sell(data, itemId, variant, count, config, items)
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
	PlayerData.pushEvent(player, {
		kind = "item_sold",
		itemId = result.itemId,
		variant = result.variant,
		count = result.count,
		coins = result.coins,
	})
	return true
end

-- Item_AutoSell: the "sell commons / uncommons" checkboxes (stage 3 plan,
-- part 4, decision 2). The new setting reaches the client with the sync.
local function setAutoSell(player: Player, rarity: string, enabled: boolean)
	local ok, result, invalid = PlayerData.update(player, function(data)
		return Items.setAutoSell(data, rarity, enabled)
	end)
	if ok == nil then
		return false, "not_loaded"
	end
	return ok, if ok then nil else result, invalid
end

function MergeService.init()
	Remotes.handle("Item_Merge", merge)
	Remotes.handle("Item_Sell", sell)
	Remotes.handle("Item_AutoSell", setAutoSell)
end

return MergeService
