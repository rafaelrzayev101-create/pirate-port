-- Chooses what the goal bar shows. Until the first-minutes script exists
-- (stage 2, onboarding commit) the goal is always the next sea gate.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NumberFormat = require(Shared.logic.NumberFormat)
local config = require(Shared.data.config)
local Strings = require(Shared.data.strings)
local State = require(script.Parent.Parent.State)
local GoalBar = require(script.Parent.GoalBar)

local Goals = {}

function Goals.refresh()
	local data = State.data
	if data == nil then
		return
	end
	local nextSea = (data.seaUnlocked or 1) + 1
	local sea = config.seas[nextSea]
	if sea == nil or sea.gateCostToEnter == nil then
		GoalBar.set(nil)
		return
	end
	local price = sea.gateCostToEnter
	local affordable = (data.coins or 0) >= price
	GoalBar.set({
		id = `gate_{nextSea}`,
		text = string.format(Strings.hud.gateGoal, Strings.seaNames[nextSea]),
		progress = (data.coins or 0) / price,
		valueText = `{NumberFormat.short(data.coins or 0)} / {NumberFormat.short(price)}`,
		actionText = if affordable then Strings.gates.open else nil,
		onAction = function()
			State.send("Gate_Unlock", nextSea)
		end,
	})
end

function Goals.init()
	State.onChanged(function()
		Goals.refresh()
	end)
end

return Goals
