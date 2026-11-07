-- Studio-only test tools. Outside Studio nothing here is created, so a
-- live client has no Remote to call. The start-up require check lives next
-- to it as its own scripts (src/server/RequireCheck.server.luau and
-- src/client/RequireCheck.client.luau): it has to run even when this
-- service's own requires, or Main's, are broken.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VoyageEvents = require(Shared.logic.VoyageEvents)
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

	folder.Parent = ReplicatedStorage
end

return DevService
