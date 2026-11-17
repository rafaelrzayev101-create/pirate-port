-- A ship (CLAUDE.md rule 5). The world slot Boat_1 for the boat, Ship_<classId>
-- for the classes of seas 3+ (docs/WORLD_SLOTS.md): a hand-made model of
-- that name in assets/ is used when there is one, else a ship from simple
-- parts. Faces +Z (out to sea); the part named
-- Hull is the PrimaryPart, so Model:PivotTo moves it whole. Everything is
-- anchored: boats are moved by tweening the pivot.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Parts = require(Shared.util.Parts)
local Tags = require(Shared.util.Tags)
local config = require(Shared.data.config)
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

-- The hand-made model of a class: Boat_1 for the boat, Ship_<classId> for
-- the classes of seas 3+ (docs/WORLD_SLOTS.md).
function BoatBuilder.slotOf(classId: string): string
	return if classId == "boat" then SLOT else `Ship_{classId}`
end

-- A ship of `classId` at `pivot` (the hull's centre at the waterline): the
-- class's asset if it exists and has a Hull, else the placeholder.
function BoatBuilder.build(name: string, pivot: CFrame, classId: string?): Model
	local class = classId or "boat"
	local slot = BoatBuilder.slotOf(class)
	local asset = Assets.clone(slot)
	local hull = Parts.find(asset, "Hull")
	local model
	if asset ~= nil and hull ~= nil then
		asset.Name = name
		asset.PrimaryPart = hull
		asset:PivotTo(pivot)
		model = asset
	else
		if asset ~= nil then
			Assets.warnMissing(slot, { "Hull" })
		end
		model = BoatBuilder.placeholder(name, pivot, class)
	end
	model:SetAttribute("Class", class)
	-- The book's figurehead (commit H), hidden until earned: built with the
	-- model, so every client gets it with the ship and moves it with it.
	BoatBuilder.ensureFigurehead(model)
	BoatBuilder.ensureFlagMarks(model)
	return model
end

-- The ship from simple parts. A class of a further sea is longer, with a
-- mast and a sail per mast slot and its cannons along the sides
-- (config.shipClasses[classId].slots); the width stays 4 studs, so the
-- hull keeps clear of the dock arm next to it.
function BoatBuilder.placeholder(name: string, pivot: CFrame, classId: string?): Model
	local class = config.shipClasses[classId or "boat"] or config.shipClasses.boat
	local step = math.max(0, class.seaId - config.shipClasses.boat.seaId)
	local length = 9 + 2 * step
	local masts = class.slots.mast or 1
	local cannons = class.slots.cannon or 0

	local model = Instance.new("Model")
	model.Name = name

	local hull = part({
		Name = "Hull",
		Size = Vector3.new(4, 1.6, length),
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
		CFrame = pivot * CFrame.new(0, 0, length / 2 + 1.5) * CFrame.Angles(math.pi, 0, 0),
		Color = WOOD,
		Material = Enum.Material.WoodPlanks,
	}, model)
	part({
		Name = "Deck",
		Size = Vector3.new(3.6, 0.2, length - 0.4),
		CFrame = pivot * CFrame.new(0, 0.85, 0),
		Color = DECK,
		Material = Enum.Material.Wood,
	}, model)
	-- Masts evenly along the hull, the tallest in the middle of three.
	for index = 1, masts do
		local z = (index - (masts + 1) / 2) * (length - 2) / masts + 0.5
		local height = if masts >= 3 and index == math.ceil(masts / 2) then 9 else 8
		part({
			ClassName = "Part",
			Name = "Mast",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(height, 0.45, 0.45),
			CFrame = pivot * CFrame.new(0, 0.8 + height / 2, z) * CFrame.Angles(0, 0, math.rad(90)),
			Color = WOOD,
			Material = Enum.Material.Wood,
		}, model)
		part({
			Name = "Sail",
			Size = Vector3.new(3.6, height * 0.525, 0.1),
			CFrame = pivot * CFrame.new(0, 0.8 + height * 0.55, z + 0.3),
			Color = SAIL,
			Material = Enum.Material.Fabric,
		}, model)
		if index == 1 then
			part({
				Name = "Flag",
				Size = Vector3.new(0.1, 0.6, 1),
				CFrame = pivot * CFrame.new(0, 0.8 + height + 0.1, z - 0.5),
				Color = FLAG,
				Material = Enum.Material.Fabric,
			}, model)
		end
	end
	-- Cannons in pairs on the deck along both sides, inside the hull's width
	-- (no face flush with the hull, so nothing flickers). The boat
	-- keeps the look of the first ten minutes: no cannons drawn.
	local perSide = if step > 0 then math.floor(cannons / 2) else 0
	for index = 1, perSide do
		local z = (index - (perSide + 1) / 2) * (length - 3) / math.max(perSide, 1)
		for _, side in { -1, 1 } do
			part({
				ClassName = "Part",
				Name = "Cannon",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.8, 0.35, 0.35),
				CFrame = pivot * CFrame.new(side * 1.35, 1.13, z),
				Color = Color3.fromRGB(45, 45, 50),
				Material = Enum.Material.Metal,
			}, model)
		end
	end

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

-- The book's cosmetics (stage 3 plan, commit H): a sea's colour for its
-- flag and figurehead, seas 1-7 (world colours live with the builders).
BoatBuilder.SEA_COLORS = {
	Color3.fromRGB(70, 150, 220),
	Color3.fromRGB(240, 200, 50),
	Color3.fromRGB(240, 120, 150),
	Color3.fromRGB(200, 90, 40),
	Color3.fromRGB(120, 120, 135),
	Color3.fromRGB(40, 170, 100),
	Color3.fromRGB(170, 220, 250),
}

-- The model's Figurehead part, hidden: a hand-made model's own, else one of
-- code standing on the bow's flat top at its tip (the placeholder's Bow is
-- a wedge flipped so its top is flat; with no Bow, just ahead of the Hull).
-- Called by BoatBuilder.build before the model goes into the world.
function BoatBuilder.ensureFigurehead(model: Model)
	local figurehead = Parts.find(model, "Figurehead")
	if figurehead == nil then
		local hull = model.PrimaryPart
		if hull == nil then
			return
		end
		local size = Vector3.new(0.8, 1.4, 1)
		local offset
		local bow = Parts.find(model, "Bow")
		if bow ~= nil then
			local center = hull.CFrame:ToObjectSpace(bow.CFrame).Position
			local top = center.Y + bow.Size.Y / 2
			local tip = center.Z + bow.Size.Z / 2
			offset = CFrame.new(0, top + size.Y / 2 + 0.02, tip - size.Z / 2 - 0.05)
		else
			offset = CFrame.new(0, hull.Size.Y * 0.35, hull.Size.Z / 2 + size.Z / 2)
		end
		figurehead = part({
			Name = "Figurehead",
			Size = size,
			CFrame = hull.CFrame * offset,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
		}, model)
	end
	(figurehead :: BasePart).Transparency = 1
end

-- The gold flag's mark (commit J): a dark rim and the sea's colour in the
-- flag's middle; thicker than the flag by 0.04 studs each, so no faces
-- meet (no flicker far off), whichever way a hand-made model turns it.
-- Built hidden with the model (as the figurehead): a part made later on
-- the server would stand where the server keeps the model -- at its dock
-- -- while a client moves the model at sea.
local MARK_RIM = Color3.fromRGB(40, 30, 20)
local MARK_DEPTH = 0.04
-- The tag the client's RainbowCosmetics turns round the hues.
BoatBuilder.RAINBOW_TAG = Tags.RAINBOW

function BoatBuilder.ensureFlagMarks(model: Model)
	local flag = Parts.find(model, "Flag")
	if flag == nil or Parts.find(model, "FlagMark") ~= nil then
		return
	end
	local size = flag.Size
	-- The flag's thin axis: the first smallest of X, Y, Z.
	local axes = { size.X, size.Y, size.Z }
	local thin = 1
	for index = 2, 3 do
		if axes[index] < axes[thin] then
			thin = index
		end
	end
	local function scaled(share: number, depth: number): Vector3
		local out = {}
		for index, value in axes do
			out[index] = if index == thin then value + depth else value * share
		end
		return Vector3.new(out[1], out[2], out[3])
	end
	for _, spec in { { "FlagMarkRim", 0.55, MARK_DEPTH, MARK_RIM }, { "FlagMark", 0.45, 2 * MARK_DEPTH, flag.Color } } do
		part({
			Name = spec[1],
			Size = scaled(spec[2], spec[3]),
			CFrame = flag.CFrame,
			Color = spec[4],
			Material = Enum.Material.SmoothPlastic,
			Transparency = 1,
		}, model)
	end
end

-- Puts the worn flag and figurehead on a ship's model, or takes them off
-- (CatalogRewards.worn: { seaId, tier } or nil). The flag recolours the
-- model's own Flag part (a placeholder's on its first mast, a hand-made
-- model's own): the sea's colour; the master's gold flag (commit J) gold
-- metal with the sea's mark. The figurehead shows the model's Figurehead
-- part (built hidden with the model): the sea's colour; the master's
-- rainbow one tagged for the client to turn round the hues. Nil: the flag
-- back to its own colour, the figurehead hidden.
function BoatBuilder.setCosmetics(
	model: Model,
	flag: { seaId: number, tier: string }?,
	figurehead: { seaId: number, tier: string }?
)
	local flagPart = Parts.find(model, "Flag")
	if flagPart ~= nil then
		local own = flagPart:GetAttribute("OwnColor")
		if own == nil then
			own = flagPart.Color
			flagPart:SetAttribute("OwnColor", own)
			flagPart:SetAttribute("OwnMaterial", flagPart.Material.Name)
		end
		local gold = flag ~= nil and flag.tier == "master"
		if flag == nil then
			flagPart.Color = own
		elseif gold then
			flagPart.Color = BoatBuilder.HULL_COLORS.gold
		else
			flagPart.Color = BoatBuilder.SEA_COLORS[flag.seaId] or own
		end
		local ownMaterial = (Enum.Material :: any)[flagPart:GetAttribute("OwnMaterial") or "Fabric"]
		flagPart.Material = if gold then Enum.Material.Metal else ownMaterial
		flagPart:SetAttribute("CatalogSea", if flag then flag.seaId else nil)
		flagPart:SetAttribute("CatalogTier", if flag then flag.tier else nil)
		local rim, mark = Parts.find(model, "FlagMarkRim"), Parts.find(model, "FlagMark")
		if rim ~= nil and mark ~= nil then
			rim.Transparency = if gold then 0 else 1
			mark.Transparency = if gold then 0 else 1
			if gold and flag then
				mark.Color = BoatBuilder.SEA_COLORS[flag.seaId] or mark.Color
			end
		end
	end
	local figurePart = Parts.find(model, "Figurehead")
	if figurePart ~= nil then
		local rainbow = figurehead ~= nil and figurehead.tier == "master"
		if figurehead == nil then
			figurePart.Transparency = 1
		else
			figurePart.Transparency = 0
			figurePart.Color = if rainbow
				then BoatBuilder.HULL_COLORS.rainbow
				else BoatBuilder.SEA_COLORS[figurehead.seaId] or figurePart.Color
		end
		figurePart:SetAttribute("CatalogSea", if figurehead then figurehead.seaId else nil)
		figurePart:SetAttribute("CatalogTier", if figurehead then figurehead.tier else nil)
		if rainbow then
			CollectionService:AddTag(figurePart, BoatBuilder.RAINBOW_TAG)
		else
			CollectionService:RemoveTag(figurePart, BoatBuilder.RAINBOW_TAG)
		end
	end
end

return BoatBuilder
