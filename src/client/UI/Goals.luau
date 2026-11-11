-- What the goal bar shows: exactly one goal (Onboarding.goal, shared with
-- the tests), its action button and the one hint arrow. Refreshed on
-- every sync and twice a second for timers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Onboarding = require(Shared.logic.Onboarding)
local Catalog = require(Shared.logic.Catalog)
local NumberFormat = require(Shared.logic.NumberFormat)
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local Strings = require(Shared.data.strings)
local State = require(script.Parent.Parent.State)
local GoalBar = require(script.Parent.GoalBar)
local Arrow = require(script.Parent.Arrow)
local Juice = require(script.Parent.Juice)
local ShipyardShop = require(script.Parent.ShipyardShop)
local CatalogPanel = require(script.Parent.CatalogPanel)

local Goals = {}

local localPlayer = Players.LocalPlayer

local function clock(seconds: number): string
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local function dockReadyAt(): number?
	local port = workspace:FindFirstChild("Port")
	local plots = port and port:FindFirstChild("Plots")
	if plots == nil then
		return nil
	end
	for _, plot in plots:GetChildren() do
		if plot:GetAttribute("OwnerUserId") == localPlayer.UserId then
			local site = plot:FindFirstChild("Dock2Construction")
			local readyAt = site and site:GetAttribute("ReadyAt")
			return if type(readyAt) == "number" then readyAt else nil
		end
	end
	return nil
end

local ACTIONS = {
	send = function(args)
		for _, shipId in args do
			State.send("Voyage_Send", shipId)
		end
	end,
	claim = function(args)
		for _, shipId in args do
			State.send("Voyage_Claim", shipId)
		end
	end,
	open_shop = function()
		ShipyardShop.open()
	end,
	free_egg = function()
		State.send("Reward_Claim", "ftue", "free_egg")
	end,
	equip = function(args)
		State.send("Ship_Equip", args[1], args[2], args[3], args[4])
	end,
	gate = function(args)
		State.send("Gate_Unlock", args[1])
	end,
	fight = function(args)
		State.send("Boss_Fight", args[1])
	end,
	merge = function(args)
		State.send("Item_Merge", args[1], args[2])
	end,
	open_catalog = function(args)
		CatalogPanel.open(args[1])
	end,
}

local function goalText(goal, data): string
	local texts = Strings.goals
	if goal.id == "gate" then
		return string.format(texts.gate, Strings.seaNames[data.seaUnlocked + 1] or "")
	elseif goal.id == "at_sea" then
		return string.format(texts.at_sea, goal.secondsLeft or 0)
	elseif goal.id == "dock_building" then
		return string.format(texts.dock_building, clock(goal.secondsLeft or 0))
	elseif goal.id == "rebuild" then
		return string.format(texts.rebuild, Strings.shipClassesInto[goal.classId] or "")
	elseif goal.id == "boss_sea" then
		local names = Strings.bosses
		return string.format(texts.boss_sea, names.goalNames[goal.bossId] or names.names[goal.bossId] or "")
	elseif goal.id == "level" then
		local name = Strings.shipClassesLower[goal.classId] or Strings.shipClasses[goal.classId] or ""
		return string.format(texts[if goal.track == "speed" then "level_speed" else "level_cargo"], name)
	elseif goal.id == "catalog" then
		-- N% of the whole section (rounded down); the bar runs to the
		-- nearest threshold (commit H).
		local found, total = Catalog.progress(data, goal.seaId, items, config)
		return string.format(
			texts.catalog,
			Strings.seaNames[goal.seaId] or "",
			if total > 0 then math.floor(found * 100 / total) else 0
		)
	elseif goal.id == "save_for_rebuild" then
		local key = if goal.waiting then "save_for_rebuild_waiting" else goal.id
		return string.format(texts[key], Strings.shipClassesLower[goal.classId] or "")
	end
	return texts[goal.id] or goal.id
end

function Goals.refresh()
	local data = State.data
	if data == nil then
		return
	end
	local goal = Onboarding.goal(data, config, items, { now = State.gameNow(), dockReadyAt = dockReadyAt() })
	if goal == nil then
		GoalBar.set(nil)
		Arrow.point(nil)
		return
	end
	local action = goal.action
	GoalBar.set({
		id = goal.id,
		text = goalText(goal, data),
		progress = goal.progress,
		valueText = if goal.current ~= nil and goal.target ~= nil
			then `{NumberFormat.short(goal.current)} / {NumberFormat.shortUp(goal.target)}`
			else nil,
		actionText = if action ~= nil then Strings.goals.actions[action.kind] else nil,
		actionKind = if action ~= nil then action.kind else nil,
		onAction = if action ~= nil
			then function()
				Juice.play("click")
				ACTIONS[action.kind](action.args)
			end
			else nil,
	})
	Arrow.point(goal.arrow)
end

function Goals.init()
	Arrow.init()
	State.onChanged(function()
		Goals.refresh()
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			Goals.refresh()
		end
	end)
end

return Goals
