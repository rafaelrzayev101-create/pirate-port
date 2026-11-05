-- Server entry point: starts every service in dependency order.

local Services = script.Parent:WaitForChild("Services")

local Remotes = require(Services.Remotes)
local PlayerData = require(Services.PlayerData)
local DevService = require(Services.DevService)

Remotes.init()
PlayerData.init()
DevService.init()

print("[PiratePort] server ready")
