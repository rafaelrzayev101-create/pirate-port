-- Client entry point.

local Client = script.Parent

local State = require(Client.State)
local DevPanel = require(Client.UI.DevPanel)

State.init()
DevPanel.init()
