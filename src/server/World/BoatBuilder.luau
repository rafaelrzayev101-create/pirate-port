-- A boat (CLAUDE.md rule 5). The world slot Boat_1 (docs/WORLD_SLOTS.md):
-- a hand-made model of that name in assets/ is used when there is one,
-- else a boat from simple parts. Faces +Z (out to sea); the part named
-- Hull is the PrimaryPart, so Model:PivotTo moves it whole. Everything is
-- anchored: boats are moved by tweening the pivot.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Parts = require(ReplicatedStorage:WaitForChild("Shared").util.Parts)
local Assets = require(script.Parent.Assets)

local BoatBuilder = {}

local SLOT = "Boat_1"

local WOOD = Color3.fromRGB(122, 82, 48)
local DECK = Color3.fromRGB(176, 128, 82)
local SAIL = Color3.fromRGB(240, 234, 214)
local FLAG = Color3.fromRGB(190, 40, 40)

-- Hull colors by the variant of the equipped board (none = plain wood).
BoatBuilder.HULL_COLORS = {
	none = WOOD,
	normal = Color3.fromRGB(150, 105, 62),
	gold = Color3.fromRGB(212, 170, 60),
	rainbow = Color3.fromRGB(150, 90, 220),
}

local function part(props: { [string]: any }, parent: Instance): BasePart
	local className = props.ClassName or "Part"
	local instance = Instance.new(className) :: BasePart
	instance.Anchored = true
	instance.CanCollide = false
	instance.CanTouch = false
	instance.CanQuery = true
	instance.TopSurface = Enum.SurfaceType.Smooth
	instance.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props do
		if key ~= "ClassName" then
			(instance :: any)[key] = value
		end
	end
	instance.Parent = parent
	return instance
end

-- A boat at `pivot` (the hull's centre at the waterline): the Boat_1
-- asset if it exists and has a Hull, else the placeholder.
function BoatBuilder.build(name: string, pivot: CFrame): Model
	local asset = Assets.clone(SLOT)
	local hull = Parts.find(asset, "Hull")
	if asset ~= nil and hull ~= nil then
		asset.Name = name
		asset.PrimaryPart = hull
		asset:PivotTo(pivot)
		return asset
	elseif asset ~= nil then
		Assets.warnMissing(SLOT, { "Hull" })
	end
	return BoatBuilder.placeholder(name, pivot)
end

-- The boat from simple parts.
function BoatBuilder.placeholder(name: string, pivot: CFrame): Model
	local model = Instance.new("Model")
	model.Name = name

	local hull = part({
		Name = "Hull",
		Size = Vector3.new(4, 1.6, 9),
		CFrame = pivot,
		Color = WOOD,
		Material = Enum.Material.WoodPlanks,
	}, model)
	part({
		ClassName = "WedgePart",
		Name = "Bow",
		Size = Vector3.new(4, 1.6, 3),
		-- A default wedge rises toward +Z with its slope on top; flipped
		-- about X, the slope is underneath and the tip points forward.
		CFrame = pivot * CFrame.new(0, 0, 6) * CFrame.Angles(math.pi, 0, 0),
		Color = WOOD,
		Material = Enum.Material.WoodPlanks,
	}, model)
	part({
		Name = "Deck",
		Size = Vector3.new(3.6, 0.2, 8.6),
		CFrame = pivot * CFrame.new(0, 0.85, 0),
		Color = DECK,
		Material = Enum.Material.Wood,
	}, model)
	part({
		ClassName = "Part",
		Name = "Mast",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(8, 0.45, 0.45),
		CFrame = pivot * CFrame.new(0, 4.8, 0.5) * CFrame.Angles(0, 0, math.rad(90)),
		Color = WOOD,
		Material = Enum.Material.Wood,
	}, model)
	part({
		Name = "Sail",
		Size = Vector3.new(3.6, 4.2, 0.1),
		CFrame = pivot * CFrame.new(0, 5.2, 0.8),
		Color = SAIL,
		Material = Enum.Material.Fabric,
	}, model)
	part({
		Name = "Flag",
		Size = Vector3.new(0.1, 0.6, 1),
		CFrame = pivot * CFrame.new(0, 8.9, 0),
		Color = FLAG,
		Material = Enum.Material.Fabric,
	}, model)

	model.PrimaryPart = hull
	return model
end

-- Recolours the boat to show the equipped board's variant (or none): the
-- parts named HullTrim if the model has any (so a hand-painted hull keeps
-- its colours), else Hull and Bow.
function BoatBuilder.setHull(model: Model, variant: string?)
	local color = BoatBuilder.HULL_COLORS[variant or "none"] or BoatBuilder.HULL_COLORS.none
	local trims = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and descendant.Name == "HullTrim" then
			table.insert(trims, descendant)
		end
	end
	if #trims == 0 then
		-- The PrimaryPart is the Hull (BoatBuilder.build sets it).
		for _, piece in { model.PrimaryPart, Parts.find(model, "Bow") } do
			if piece ~= nil then
				table.insert(trims, piece)
			end
		end
	end
	for _, piece in trims do
		piece.Color = color
	end
end

return BoatBuilder
