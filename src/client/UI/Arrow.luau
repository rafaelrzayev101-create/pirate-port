-- The one hint arrow (SPEC_ENGAGEMENT §2: no more than one hint at a
-- time): a bobbing arrow over a named spot of the player's own plot.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Parts = require(Shared.util.Parts)
local WorldSlots = require(Shared.logic.WorldSlots)
local worldSlots = require(Shared.data.worldSlots)
local Build = require(script.Parent.Build)
local Theme = require(script.Parent.Theme)

local make = Build.make

local Arrow = {}

local localPlayer = Players.LocalPlayer
local arrow: Model
local target: string? = nil

local function ownPlot(): Instance?
	local port = workspace:FindFirstChild("Port")
	local plots = port and port:FindFirstChild("Plots")
	if plots == nil then
		return nil
	end
	for _, plot in plots:GetChildren() do
		if plot:GetAttribute("OwnerUserId") == localPlayer.UserId then
			return plot
		end
	end
	return nil
end

-- Where to point for an anchor name: the boat at a dock, the shop
-- counter, or the anchor part itself.
local function targetPosition(name: string): Vector3?
	local plot = ownPlot()
	if plot == nil then
		return nil
	end
	if name == "Shipyard" then
		local counter = Parts.find(plot:FindFirstChild("Shipyard"), "Counter")
		return if counter then counter.Position + Vector3.new(0, 6, 0) else nil
	end
	if name == "Dock1" then
		local boats = plot:FindFirstChild("Boats")
		local boat = boats and boats:FindFirstChild("ship_1") :: Model?
		if boat ~= nil then
			return boat:GetPivot().Position + Vector3.new(0, 12, 0)
		end
	end
	-- Where the server takes it from: its own slot model, or Anchors.
	local slot = WorldSlots.slotOf(name, worldSlots)
	local anchor = Parts.find(plot:FindFirstChild(slot or "Anchors"), name)
	return if anchor then anchor.Position + Vector3.new(0, 10, 0) else nil
end

function Arrow.point(name: string?)
	target = name
	if name == nil then
		arrow.Parent = nil
	end
end

local function neon(name: string, shape: Enum.PartType, size: Vector3): BasePart
	return make("Part", {
		Name = name,
		Shape = shape,
		Size = size,
		Color = Theme.gold,
		Material = Enum.Material.Neon,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Parent = arrow,
	})
end

-- A map-pin marker: a glowing ball on a shaft that ends in a small tip.
function Arrow.init()
	arrow = Instance.new("Model")
	arrow.Name = "HintArrow"
	local head = neon("Head", Enum.PartType.Ball, Vector3.new(2.2, 2.2, 2.2))
	local shaft = neon("Shaft", Enum.PartType.Block, Vector3.new(0.6, 3, 0.6))
	local tip = neon("Tip", Enum.PartType.Ball, Vector3.new(0.9, 0.9, 0.9))
	arrow.PrimaryPart = head

	RunService.RenderStepped:Connect(function()
		if target == nil then
			return
		end
		local position = targetPosition(target)
		if position == nil then
			arrow.Parent = nil
			return
		end
		local bob = math.sin(os.clock() * 4) * 0.8
		local base = position + Vector3.new(0, bob, 0)
		tip.CFrame = CFrame.new(base)
		shaft.CFrame = CFrame.new(base + Vector3.new(0, 1.7, 0))
		head.CFrame = CFrame.new(base + Vector3.new(0, 3.9, 0))
		arrow.Parent = workspace
	end)
end

return Arrow
