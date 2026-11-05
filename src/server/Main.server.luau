-- Server entry point: starts every service in dependency order.

local Services = script.Parent:WaitForChild("Services")
local World = script.Parent:WaitForChild("World")

local Remotes = require(Services.Remotes)
local PlayerData = require(Services.PlayerData)
local DevService = require(Services.DevService)
local PlotService = require(World.PlotService)

Remotes.init()
PlayerData.init()
PlotService.init()
DevService.init()

print("[PiratePort] server ready")
