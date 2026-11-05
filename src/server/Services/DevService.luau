-- Studio-only test tools. Outside Studio nothing here is created, so a
-- live client has no Remote to call.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PlayerData = require(script.Parent.PlayerData)

local DevService = {}

function DevService.init()
	if not RunService:IsStudio() then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "DevRemotes"

	local reset = Instance.new("RemoteEvent")
	reset.Name = "Dev_ResetProfile"
	reset.OnServerEvent:Connect(function(player)
		PlayerData.resetForStudio(player)
		print(`[Dev] profile of {player.Name} reset to a new player`)
	end)
	reset.Parent = folder

	folder.Parent = ReplicatedStorage
end

return DevService
