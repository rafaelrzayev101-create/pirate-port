-- A boat built from simple parts (CLAUDE.md rule 5). Faces +Z (out to
-- sea); the hull is the PrimaryPart, so Model:PivotTo moves it whole.
-- Everything is anchored: boats are moved by tweening the pivot.

local BoatBuilder = {}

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

-- Builds a boat at `pivot` (the hull's centre at the waterline).
function BoatBuilder.build(name: string, pivot: CFrame): Model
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

-- Recolours the hull to show the equipped board's variant (or none).
function BoatBuilder.setHull(model: Model, variant: string?)
	local color = BoatBuilder.HULL_COLORS[variant or "none"] or BoatBuilder.HULL_COLORS.none
	for _, name in { "Hull", "Bow" } do
		local piece = model:FindFirstChild(name) :: BasePart?
		if piece ~= nil then
			piece.Color = color
		end
	end
end

return BoatBuilder
