-- Barrels and wreckage on the water (stage 4 plan, S3, reading 7): each
-- client bobs its own copy of every one (the server keeps them Anchored at
-- their spot), hides them before 10:00 of its player's play -- they can't
-- be taken then, and the server refuses such a click too -- and fades one
-- that is taken or expired. The coins come as the usual popup
-- (PlayerData.pushEvent), an egg as its card.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local config = require(Shared.data.config)
local State = require(script.Parent.Parent.State)

local BarrelView = {}

-- Each barrel's spot as the server put it; the bob is around it.
local bases: { [Model]: CFrame } = {}
local hiddenNow: boolean? = nil
-- The bob: up and down this many studs, a slow roll, periods in seconds.
local BOB_STUDS, BOB_PERIOD = 0.25, 3.6
local ROLL_RADIANS, ROLL_PERIOD = 0.06, 5.2

local function quiet(): boolean
	local data = State.data
	return data == nil or data.stats == nil or (data.stats.playSeconds or 0) < config.ftue.quietEvents.untilSeconds
end

local function setHidden(model: Model, hidden: boolean)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.LocalTransparencyModifier = if hidden then 1 else 0
		elseif descendant:IsA("ClickDetector") then
			descendant.MaxActivationDistance = if hidden then 0 else config.barrels.maxDistance
		end
	end
end

local function fade(model: Model)
	bases[model] = nil
	local info = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			TweenService:Create(descendant, info, { Transparency = 1 }):Play()
		elseif descendant:IsA("ClickDetector") then
			descendant.MaxActivationDistance = 0
		end
	end
end

local function add(child: Instance)
	if not child:IsA("Model") then
		return
	end
	local model = child :: Model
	bases[model] = model:GetPivot()
	setHidden(model, quiet())
	-- Taken by someone, or expired: it fades before the server takes it away.
	model:GetAttributeChangedSignal("TakenBy"):Connect(function()
		fade(model)
	end)
	model:GetAttributeChangedSignal("Gone"):Connect(function()
		fade(model)
	end)
end

function BarrelView.init()
	local folder = workspace:WaitForChild("Barrels")
	for _, child in folder:GetChildren() do
		add(child)
	end
	folder.ChildAdded:Connect(add)
	folder.ChildRemoved:Connect(function(child)
		if child:IsA("Model") then
			bases[child] = nil
		end
	end)
	RunService.RenderStepped:Connect(function()
		local hidden = quiet()
		local changed = hidden ~= hiddenNow
		hiddenNow = hidden
		local t = os.clock()
		for model, base in bases do
			if changed then
				setHidden(model, hidden)
			end
			local phase = (model:GetAttribute("BarrelId") or 0) :: number
			local bob = BOB_STUDS * math.sin(2 * math.pi * t / BOB_PERIOD + phase)
			local roll = ROLL_RADIANS * math.sin(2 * math.pi * t / ROLL_PERIOD + phase * 0.7)
			model:PivotTo(base * CFrame.new(0, bob, 0) * CFrame.Angles(roll, 0, roll * 0.6))
		end
	end)
end

return BarrelView
