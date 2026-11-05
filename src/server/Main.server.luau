-- Server entry point: starts every service in dependency order.

local Services = script.Parent:WaitForChild("Services")
local World = script.Parent:WaitForChild("World")

local Remotes = require(Services.Remotes)
local PlayerData = require(Services.PlayerData)
local DevService = require(Services.DevService)
local PlotService = require(World.PlotService)
local VoyageService = require(Services.VoyageService)
local SellService = require(Services.SellService)
local ShipyardService = require(Services.ShipyardService)
local RewardService = require(Services.RewardService)
local EggService = require(Services.EggService)
local ProgressService = require(Services.ProgressService)

Remotes.init()
PlayerData.init()
PlotService.init()
VoyageService.init()
SellService.init()
ShipyardService.init()
RewardService.init()
EggService.init()
ProgressService.init()
DevService.init()

print("[PiratePort] server ready")
