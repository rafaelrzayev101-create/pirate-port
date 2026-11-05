-- Server entry point: starts every service in dependency order.

local Services = script.Parent:WaitForChild("Services")

local Remotes = require(Services.Remotes)

Remotes.init()

print("[PiratePort] server ready")
