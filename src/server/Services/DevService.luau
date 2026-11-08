-- Studio-only test tools. Outside Studio nothing here is created, so a
-- live client has no Remote to call. The start-up require check lives next
-- to it as its own scripts (src/server/RequireCheck.server.luau and
-- src/client/RequireCheck.client.luau): it has to run even when this
-- service's own requires, or Main's, are broken.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VoyageEvents = require(Shared.logic.VoyageEvents)
local Items = require(Shared.logic.Items)
local items = require(Shared.data.items)
local PlayerData = require(script.Parent.PlayerData)
local VoyageService = require(script.Parent.VoyageService)

local DevService = {}

local function remote(folder: Folder, name: string, handler: (player: Player, ...any) -> ())
	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.OnServerEvent:Connect(handler)
	event.Parent = folder
end

function DevService.init()
	if not RunService:IsStudio() then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "DevRemotes"

	remote(folder, "Dev_ResetProfile", function(player)
		PlayerData.resetForStudio(player)
		print(`[Dev] profile of {player.Name} reset to a new player`)
	end)

	-- A full State_Sync on request, for Play checks through MCP that connect
	-- after the join's own (tools/play). Changes no data.
	remote(folder, "Dev_Resync", function(player)
		PlayerData.resyncForStudio(player)
	end)

	-- The next departure gets this outcome (chests and mutations are rare).
	remote(folder, "Dev_ForceEvent", function(player, outcome)
		if typeof(outcome) == "string" and table.find(VoyageEvents.OUTCOMES, outcome) ~= nil then
			VoyageService.forceNextEvent(player, outcome)
			print(`[Dev] next voyage of {player.Name}: {outcome}`)
		end
	end)

	-- One copy of an item into the hold, for Play checks that need a find
	-- the scripted pass doesn't have (an epic to sell, stage 3 part 4).
	remote(folder, "Dev_GrantItem", function(player, itemId, variant)
		if typeof(itemId) ~= "string" or items[itemId] == nil then
			return
		end
		local v = if variant == "gold" or variant == "rainbow" then variant else "normal"
		PlayerData.update(player, function(data)
			Items.add(data, itemId, v)
			return true
		end)
		print(`[Dev] {player.Name} got {itemId} ({v})`)
	end)

	-- Coins for Play checks that open many eggs (auto-sell, stage 3 part 4).
	remote(folder, "Dev_GrantCoins", function(player, amount)
		if typeof(amount) ~= "number" or amount ~= amount or amount <= 0 or amount > 1e12 or amount % 1 ~= 0 then
			return
		end
		PlayerData.update(player, function(data)
			data.coins += amount
			return true
		end)
		print(`[Dev] {player.Name} got {amount} coins`)
	end)

	folder.Parent = ReplicatedStorage
end

return DevService
