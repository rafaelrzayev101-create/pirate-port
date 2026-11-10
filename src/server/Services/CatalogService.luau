-- The item book (stage 3 plan, part 4, commit G): Catalog_Seen(seaId)
-- clears a section's "NEW" when the book shows it, over the pure Catalog
-- module. The marks themselves come with every copy added (Items.add) and
-- every claim of a mutation (Ships.claim); the start marks with every
-- profile load (PlayerData).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared.logic.Catalog)
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)

local CatalogService = {}

local function seen(player: Player, seaId: number)
	local ok, result, invalid = PlayerData.update(player, function(data)
		return Catalog.seen(data, seaId, items, config)
	end)
	if ok == nil then
		return false, "not_loaded"
	end
	if not ok then
		return false, result, invalid
	end
	return true
end

function CatalogService.init()
	Remotes.handle("Catalog_Seen", seen)
end

return CatalogService
