-- Sea gates and the second dock on screen: the gate ceremony, the dock's
-- building-site countdown (every plot, from its ReadyAt attribute) and the
-- "second boat" moment.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ships = require(Shared.logic.Ships)
local config = require(Shared.data.config)
local Strings = require(Shared.data.strings)
local State = require(script.Parent.Parent.State)
local Theme = require(script.Parent.Theme)
local Juice = require(script.Parent.Juice)

local ProgressView = {}

local function clock(seconds: number): string
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local function updateCountdowns()
	local port = workspace:FindFirstChild("Port")
	local plots = port and port:FindFirstChild("Plots")
	if plots == nil then
		return
	end
	local now = State.serverNow()
	for _, plot in plots:GetChildren() do
		local site = plot:FindFirstChild("Dock2Construction")
		local readyAt = site and site:GetAttribute("ReadyAt")
		local label = site and site:FindFirstChild("Text", true) :: TextLabel?
		if label ~= nil and type(readyAt) == "number" then
			local left = math.max(0, math.ceil(readyAt - now))
			label.Text = if left > 0 then string.format(Strings.dock.building, clock(left)) else Strings.dock.almost
		end
	end
end

local function onEvent(event: { [string]: any })
	if event.kind == "gate_unlocked" then
		local sea = config.seas[event.seaId]
		Juice.play("fanfare")
		Juice.flash(Theme.gold, 0.5)
		Juice.toast(string.format(Strings.gates.opened, Strings.seaNames[event.seaId] or ""))
		if sea ~= nil then
			-- From gate 3 only the sea's class sails there (Ships.routeSea).
			local classId = Ships.classForSea(event.seaId, config)
			local carrier = if classId ~= "boat" then Strings.shipClassesLower[classId] else nil
			task.delay(2.6, function()
				local resource = Strings.resources[sea.resourceId] or ""
				Juice.toast(
					if carrier ~= nil
						then string.format(Strings.gates.resourceLineClass, resource, carrier)
						else string.format(Strings.gates.resourceLine, resource)
				)
			end)
		end
		if event.seaId == config.ftue.upgradesUnlockSea then
			task.delay(5.2, Juice.toast, Strings.gates.upgradesUnlocked)
		end
	elseif event.kind == "dock_built" then
		Juice.play("fanfare", 1.1)
		Juice.flash(Theme.green, 0.4)
		Juice.toast(Strings.dock.built)
	end
end

function ProgressView.init()
	State.onEvent(onEvent)
	task.spawn(function()
		while true do
			updateCountdowns()
			task.wait(0.5)
		end
	end)
end

return ProgressView
