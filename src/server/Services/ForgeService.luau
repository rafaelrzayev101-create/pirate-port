-- The forge (stage 3 plan, commit 5.5; owner's answers 15 and 17):
-- Forge_Rarity(itemId, variant) and Forge_Kind(itemA, itemB, itemC,
-- variant, targetId) over the pure Forge module, one PlayerData.update an
-- action; the forge building on the owner's plot from gate 5 (PlotService).
-- The result reaches the hold and the book in the same update, and the
-- section rewards come with that sync (CatalogService's hook).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Forge = require(Shared.logic.Forge)
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)

local ForgeService = {}

local function run(player: Player, action: (data: any) -> (boolean, any, boolean?), kind: string)
	local ok, result, invalid = PlayerData.update(player, action)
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
		kind = kind,
		itemId = result.itemId,
		variant = result.variant,
		price = result.price,
		isNew = result.isNew,
	})
	return true
end

local function upRarity(player: Player, itemId: string, variant: string)
	return run(player, function(data)
		return Forge.upRarity(data, itemId, variant, config, items)
	end, "forge_rarity")
end

local function reforge(player: Player, itemA: string, itemB: string, itemC: string, variant: string, targetId: string)
	return run(player, function(data)
		return Forge.reforge(data, { itemA, itemB, itemC }, variant, targetId, config, items)
	end, "forge_kind")
end

function ForgeService.init()
	Remotes.handle("Forge_Rarity", upRarity)
	Remotes.handle("Forge_Kind", reforge)
end

return ForgeService
