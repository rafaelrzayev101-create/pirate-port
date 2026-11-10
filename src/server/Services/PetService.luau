-- Pet_Equip / Pet_Unequip (SPEC_SYSTEMS §9; stage 3 plan, commit 5.3) over
-- the pure Pets module, and the "Pets" attribute of each player -- the
-- worn pets as "itemId:variant" in slot order -- from which every client
-- draws the pets that follow that player (PetView).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Pets = require(Shared.logic.Pets)
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local Items = require(Shared.logic.Items)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local MergeService = require(script.Parent.MergeService)

local PetService = {}

-- The worn pets of `data` as the attribute's text, in slot order.
function PetService.attributeOf(data): string
	local parts = {}
	local worn = data.pets and data.pets.equipped or {}
	for _, slotId in Pets.slotIds(config) do
		local each = worn[slotId]
		if each ~= nil then
			table.insert(parts, `{each.id}:{each.variant}`)
		end
	end
	return table.concat(parts, ",")
end

local function syncAttribute(player: Player)
	local data = PlayerData.get(player)
	if data ~= nil then
		player:SetAttribute("Pets", PetService.attributeOf(data))
	end
end

local function answer(player: Player, ok, result, invalid, kind: string)
	if ok == nil then
		return false, "not_loaded"
	end
	if not ok then
		if not invalid then
			PlayerData.pushEvent(player, { kind = "refused", reason = result })
		end
		return false, result, invalid
	end
	syncAttribute(player)
	PlayerData.pushEvent(player, {
		kind = kind,
		slotId = result.slotId,
		itemId = result.itemId,
		variant = result.variant,
	})
	return true
end

local function equip(player: Player, slotId: string, itemId: string, variant: string)
	local ok, result, invalid = PlayerData.update(player, function(data)
		return Pets.equip(data, slotId, itemId, variant, config, items)
	end)
	return answer(player, ok, result, invalid, "pet_equipped")
end

local function unequip(player: Player, slotId: string)
	local ok, result, invalid = PlayerData.update(player, function(data)
		return Pets.unequip(data, slotId, config)
	end)
	return answer(player, ok, result, invalid, "pet_unequipped")
end

function PetService.init()
	Remotes.handle("Pet_Equip", equip)
	Remotes.handle("Pet_Unequip", unequip)
	PlayerData.onLoaded(syncAttribute)
	PlayerData.onReset(syncAttribute)
	-- A merge that took the worn pet: its slot now holds the new tier.
	MergeService.onMerged(function(player, result)
		if result.shipId == Items.PETS then
			syncAttribute(player)
		end
	end)
end

return PetService
