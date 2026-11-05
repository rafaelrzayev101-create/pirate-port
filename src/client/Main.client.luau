-- Client entry point.

local Client = script.Parent
local UI = Client:WaitForChild("UI")

local State = require(Client.State)
local Hud = require(UI.Hud)
local GoalBar = require(UI.GoalBar)
local Juice = require(UI.Juice)
local Goals = require(UI.Goals)
local WarehousePanel = require(UI.WarehousePanel)
local VoyageView = require(UI.VoyageView)
local ShipyardShop = require(UI.ShipyardShop)
local DevPanel = require(UI.DevPanel)

State.init()
Hud.init()
GoalBar.init()
Juice.init()
Goals.init()
WarehousePanel.init()
VoyageView.init()
ShipyardShop.init()
DevPanel.init()
