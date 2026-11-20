-- Builds the port (CLAUDE.md rule 5): terrain for sea and shore, eight
-- player plots along the shore and a town behind them. Land is at z < 0,
-- the sea at z > 0, every plot faces +Z.
--
-- World slots (docs/WORLD_SLOTS.md, src/shared/data/worldSlots.luau): each
-- plot is a Dock, a Warehouse, a Conveyor and a Shipyard. A hand-made model
-- of that name in assets/ (ServerStorage.Assets) fills the slot; without
-- one, the code builds a placeholder from simple parts. Code finds what it
-- needs by part name inside the models (Dock1, CratePile, Counter, ...),
-- never by coordinates, so a model can be redrawn freely as long as those
-- parts keep their names. The town is built once: every House_* asset at
-- its own position, or placeholder houses.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldSlots = require(Shared.logic.WorldSlots)
local worldSlots = require(Shared.data.worldSlots)
local config = require(Shared.data.config)
local Strings = require(Shared.data.strings)
local Parts = require(Shared.util.Parts)
local Assets = require(script.Parent.Assets)
local Style = require(script.Parent.Style)
local Backdrop = require(script.Parent.Backdrop)
local Tags = require(Shared.util.Tags)

local PortBuilder = {}

PortBuilder.PLOT_COUNT = 8
local PLOT_SPACING = 85
local WATER_LEVEL = -2
-- The water's top, for what floats on it (BarrelService).
PortBuilder.WATER_LEVEL = WATER_LEVEL
local WATERLINE = WATER_LEVEL + 0.4

-- The placeholders' colours: docs/STYLE.md's palette (Style.luau; stage 4
-- plan, L1). The old middle wood -- the board walls of the warehouse and
-- the houses, the counter -- went into the light plank (the sheet has no
-- middle wood), and what the sheet doesn't name stays an accent.
local DARK_WOOD = Style.color(Style.palette.darkWood)
local PLANKS = Style.color(Style.palette.plank)
local WOOD = PLANKS
local STONE = Style.color(Style.palette.stone)
local ROOF = Style.color(Style.palette.roof)
local BELT = Style.color(Style.accents.belt)
local IRON = Style.color(Style.accents.iron)
local ROLLER = Style.color(Style.accents.roller)
local AWNING = Style.color(Style.accents.awning)
local STRIPE = Style.color(Style.accents.stripe)
local STRIPE_DARK = Style.color(Style.accents.stripeDark)
local SIGN_SIZE = Vector2.new(10, 2)

-- Where each required part sits, relative to the plot origin. Placeholders
-- are built at these spots, and a hand-made model missing one of them gets
-- an invisible stand-in here (with a Studio warning).
local SPOTS: { [string]: CFrame } = {
	Dock1 = CFrame.new(-11, WATERLINE, 26),
	Dock2 = CFrame.new(11, WATERLINE, 26),
	Dock2Site = CFrame.new(5.5, 0.65, 26),
	NameSign = CFrame.new(0, 7, -1),
	CratePile = CFrame.new(0, 1.5, -34),
	ConveyorStart = CFrame.new(0, 1.7, -2),
	ConveyorEnd = CFrame.new(0, 1.7, -23),
	Counter = CFrame.new(-24, 2, -11),
}

export type Plot = {
	index: number,
	folder: Folder,
	origin: CFrame,
	anchors: { [string]: BasePart },
	boats: Folder,
}

local function part(props: { [string]: any }, parent: Instance): BasePart
	local instance = Instance.new(props.ClassName or "Part") :: BasePart
	instance.Anchored = true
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

-- An invisible, non-colliding marker part.
local function anchor(name: string, cframe: CFrame, parent: Instance): BasePart
	return part({
		Name = name,
		Size = Vector3.new(1, 1, 1),
		CFrame = cframe,
		Transparency = 1,
		CanCollide = false,
		CanTouch = false,
		CanQuery = false,
	}, parent)
end

-- The text label of a sign board: the first TextLabel of the board's own
-- SurfaceGui if a hand-made NameSign has one, else one created on its
-- Front face (-Z).
local function signLabel(board: BasePart): TextLabel
	local gui = board:FindFirstChildOfClass("SurfaceGui")
	if gui == nil then
		local created = Instance.new("SurfaceGui")
		created.Name = "SignGui"
		created.Face = Enum.NormalId.Front
		created.PixelsPerStud = 40
		created.Parent = board
		gui = created
	end
	local label = (gui :: SurfaceGui):FindFirstChildWhichIsA("TextLabel", true)
	if label ~= nil then
		return label
	end
	local text = Instance.new("TextLabel")
	text.Name = "Text"
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.TextScaled = true
	text.Font = Enum.Font.FredokaOne
	text.TextColor3 = Style.color(Style.accents.signText)
	-- Keep the text off the board's edges (and off anything framing it).
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0.05, 0)
	padding.PaddingRight = UDim.new(0.05, 0)
	padding.PaddingTop = UDim.new(0.1, 0)
	padding.PaddingBottom = UDim.new(0.1, 0)
	padding.Parent = text
	text.Parent = gui
	return text
end

-- A board with text on its Front face (-Z of `cframe`). Signs read from
-- the sea side are turned by pi around Y.
local function sign(name: string, text: string, cframe: CFrame, size: Vector2, parent: Instance): BasePart
	local board = part({
		Name = name,
		Size = Vector3.new(size.X, size.Y, 0.3),
		CFrame = cframe,
		Color = DARK_WOOD,
		Material = Enum.Material.Wood,
		CanCollide = false,
	}, parent)
	signLabel(board).Text = text
	return board
end

-- Smooth terrain draws a full voxel's edge half a voxel (2 studs) above
-- the fill: grass filled to y = 0 stood at y = 2 and buried the plots'
-- plank yards and the buildings (the owner's harbour shots, 2026-11-19;
-- stage 4 plan, L1b). The land is filled to y = -2, so the voxel y -4..0 is
-- half full and its surface lies about y = 0, where the plots stand -- as
-- the sand strip, filled to the same top, always did (lower, the sand would
-- sink under the first fill's water and the shore would leave the foam).
local LAND_FILL_TOP = -2
local function buildTerrain()
	local terrain = workspace.Terrain
	local width = PLOT_SPACING * PortBuilder.PLOT_COUNT + 200
	-- The sea to the horizon first (stage 4 plan, K1: the backdrop), then
	-- the shore and the land over it.
	Backdrop.sea(terrain, WATER_LEVEL)
	terrain:FillBlock(CFrame.new(0, LAND_FILL_TOP - 5, 3), Vector3.new(width, 10, 6), Enum.Material.Sand)
	terrain:FillBlock(CFrame.new(0, LAND_FILL_TOP - 6, -55), Vector3.new(width, 12, 110), Enum.Material.Grass)
	Backdrop.land(terrain, LAND_FILL_TOP, width / 2)
	Backdrop.paint(terrain)
end

-- The shore's foam (docs/STYLE.md, water): Terrain water has no foam of
-- its own, so two thin white strips lie on the water along the sand's
-- edge, the outer one fainter. They neither collide nor touch; the client
-- sways their transparency (Tags.FOAM, the Foam* attributes). The sand is
-- filled to z = 6, but smooth terrain runs its edge down a slope to the
-- water at z = 8 (rays in Play, stage 4 plan, L1b: sand -0.7 at z 6, -1.0
-- at z 7, water from z 8): the foam starts there, not under the sand.
local SHORE_EDGE_Z = 8
local function buildFoam(port: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "ShoreFoam"
	local water = Style.water
	local width = PLOT_SPACING * PortBuilder.PLOT_COUNT + 200
	for index, strip in { { depth = 1.5, fade = 0 }, { depth = 1.2, fade = water.foamOuterFade } } do
		local z = SHORE_EDGE_Z + (index - 1) * 1.5 + strip.depth / 2
		local foam = part({
			Name = `Foam{index}`,
			Size = Vector3.new(width, 0.1, strip.depth),
			CFrame = CFrame.new(0, WATER_LEVEL + 0.05, z),
			Color = Style.color(water.foamColor),
			Material = Enum.Material.SmoothPlastic,
			Transparency = water.foamTransparencyMin + strip.fade,
			CanCollide = false,
			CanTouch = false,
			CanQuery = false,
			CastShadow = false,
		}, folder)
		foam:SetAttribute("FoamMin", math.min(1, water.foamTransparencyMin + strip.fade))
		foam:SetAttribute("FoamMax", math.min(1, water.foamTransparencyMax + strip.fade))
		foam:SetAttribute("FoamPeriod", water.foamPeriod)
		foam:AddTag(Tags.FOAM)
	end
	folder.Parent = port
end

-- Grass decoration grows blades up through parts that sit just above the
-- terrain (the plot's plank ground is 0.1 stud higher), so under buildings
-- the grass becomes Ground, which has no blades. The region snaps to the
-- 4-stud grid, so Ground shows in the gaps between yards and round the
-- town's houses: LightingService paints it the grass's green
-- (docs/STYLE.md, `ground`).
local function clearGrassUnder(cframe: CFrame, size: Vector3)
	local half = size / 2
	local center = cframe.Position
	local region = Region3.new(center - Vector3.new(half.X, 4, half.Z), center + Vector3.new(half.X, 4, half.Z))
	workspace.Terrain:ReplaceMaterial(region:ExpandToGrid(4), 4, Enum.Material.Grass, Enum.Material.Ground)
end

local function clearGrassUnderModel(model: Model)
	local cframe, size = model:GetBoundingBox()
	clearGrassUnder(cframe, size)
end

-- Placeholders: the slot's model from simple parts, at the plot origin.

local function placeholderDock(origin: CFrame): Model
	local dock = Instance.new("Model")
	dock.Name = "Dock"
	part({
		Name = "Deck",
		Size = Vector3.new(6, 0.6, 40),
		CFrame = origin * CFrame.new(0, 0.7, 18),
		Color = PLANKS,
		Material = Enum.Material.WoodPlanks,
	}, dock)
	for z = 2, 38, 9 do
		for _, x in { -2.6, 2.6 } do
			part({
				Name = "Post",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(14, 0.8, 0.8),
				CFrame = origin * CFrame.new(x, -6, z) * CFrame.Angles(0, 0, math.rad(90)),
				Color = DARK_WOOD,
				Material = Enum.Material.Wood,
			}, dock)
		end
	end
	-- Dock 1 arm, to the left of the pier.
	part({
		Name = "Dock1Arm",
		Size = Vector3.new(5, 0.5, 12),
		CFrame = origin * CFrame.new(-5.5, 0.65, 26),
		Color = PLANKS,
		Material = Enum.Material.WoodPlanks,
	}, dock)
	-- The arch with the owner's name. Posts flank the board, outside its
	-- edges and in its own plane, so they never cover the text.
	sign("NameSign", "Свободный причал", origin * SPOTS.NameSign, SIGN_SIZE, dock)
	for _, side in { -1, 1 } do
		part({
			Name = "SignPost",
			Size = Vector3.new(0.6, 8, 0.6),
			CFrame = origin * CFrame.new(side * (SIGN_SIZE.X / 2 + 0.3), 4, -1),
			Color = DARK_WOOD,
			Material = Enum.Material.Wood,
		}, dock)
	end
	for _, name in { "Dock1", "Dock2", "Dock2Site" } do
		anchor(name, origin * SPOTS[name], dock)
	end
	return dock
end

local function placeholderWarehouse(origin: CFrame): Model
	local warehouse = Instance.new("Model")
	warehouse.Name = "Warehouse"
	local base = origin * CFrame.new(0, 0, -32)
	part({
		Name = "Floor",
		Size = Vector3.new(18, 1, 16),
		CFrame = base,
		Color = STONE,
		Material = Enum.Material.Cobblestone,
	}, warehouse)
	local function wall(name: string, size: Vector3, offset: CFrame)
		part(
			{ Name = name, Size = size, CFrame = base * offset, Color = WOOD, Material = Enum.Material.WoodPlanks },
			warehouse
		)
	end
	wall("BackWall", Vector3.new(18, 9, 1), CFrame.new(0, 5, -7.5))
	wall("LeftWall", Vector3.new(1, 9, 16), CFrame.new(-8.5, 5, 0))
	wall("RightWall", Vector3.new(1, 9, 16), CFrame.new(8.5, 5, 0))
	wall("FrontLeft", Vector3.new(6.5, 9, 1), CFrame.new(-5.25, 5, 7.5))
	wall("FrontRight", Vector3.new(6.5, 9, 1), CFrame.new(5.25, 5, 7.5))
	wall("FrontTop", Vector3.new(4, 3, 1), CFrame.new(0, 8, 7.5))
	-- Gable roof: a default wedge is tall at +Z, so the front half (+Z) is
	-- turned around to keep the ridge in the middle.
	for _, side in { -1, 1 } do
		part({
			ClassName = "WedgePart",
			Name = "Roof",
			Size = Vector3.new(19, 4, 9),
			CFrame = base * CFrame.new(0, 11.5, side * 4.5) * CFrame.Angles(0, if side > 0 then math.pi else 0, 0),
			Color = ROOF,
			Material = Enum.Material.Slate,
		}, warehouse)
	end
	sign(
		"Sign",
		"СКЛАД",
		base * CFrame.new(0, 8, 8.2) * CFrame.Angles(0, math.pi, 0),
		Vector2.new(7, 2),
		warehouse
	)
	anchor("CratePile", origin * SPOTS.CratePile, warehouse)
	return warehouse
end

local function placeholderConveyor(origin: CFrame): Model
	local conveyor = Instance.new("Model")
	conveyor.Name = "Conveyor"
	part({
		Name = "Belt",
		Size = Vector3.new(3, 0.4, 22),
		CFrame = origin * CFrame.new(0, 0.9, -12.5),
		Color = BELT,
		Material = Enum.Material.Rubber,
	}, conveyor)
	for _, x in { -1.75, 1.75 } do
		part({
			Name = "Rail",
			Size = Vector3.new(0.5, 0.9, 22),
			CFrame = origin * CFrame.new(x, 1.0, -12.5),
			Color = ROLLER,
			Material = Enum.Material.Metal,
		}, conveyor)
	end
	anchor("ConveyorStart", origin * SPOTS.ConveyorStart, conveyor)
	anchor("ConveyorEnd", origin * SPOTS.ConveyorEnd, conveyor)
	return conveyor
end

local function placeholderShipyard(origin: CFrame): Model
	local shipyard = Instance.new("Model")
	shipyard.Name = "Shipyard"
	local base = origin * CFrame.new(-24, 0, -14)
	part({
		Name = "Platform",
		Size = Vector3.new(14, 1, 12),
		CFrame = base,
		Color = PLANKS,
		Material = Enum.Material.WoodPlanks,
	}, shipyard)
	part({
		Name = "Counter",
		Size = Vector3.new(10, 3, 2),
		CFrame = origin * SPOTS.Counter,
		Color = WOOD,
		Material = Enum.Material.Wood,
	}, shipyard)
	for _, x in { -6, 6 } do
		for _, z in { -5, 5 } do
			part({
				Name = "Post",
				Size = Vector3.new(0.8, 8, 0.8),
				CFrame = base * CFrame.new(x, 4.5, z),
				Color = DARK_WOOD,
				Material = Enum.Material.Wood,
			}, shipyard)
		end
	end
	part({
		Name = "Awning",
		Size = Vector3.new(14, 0.6, 12),
		CFrame = base * CFrame.new(0, 8.8, 0),
		Color = AWNING,
		Material = Enum.Material.Fabric,
	}, shipyard)
	sign(
		"Sign",
		"ВЕРФЬ",
		base * CFrame.new(0, 10.3, 6.2) * CFrame.Angles(0, math.pi, 0),
		Vector2.new(7, 2),
		shipyard
	)
	return shipyard
end

local PLACEHOLDERS: { [string]: (origin: CFrame) -> Model } = {
	Dock = placeholderDock,
	Warehouse = placeholderWarehouse,
	Conveyor = placeholderConveyor,
	Shipyard = placeholderShipyard,
}

-- A stand-in for a required part a hand-made model lacks.
local function standIn(name: string, origin: CFrame, model: Model)
	if name == "NameSign" then
		sign("NameSign", "", origin * SPOTS.NameSign, SIGN_SIZE, model)
	elseif name == "Counter" then
		part({
			Name = "Counter",
			Size = Vector3.new(10, 3, 2),
			CFrame = origin * SPOTS.Counter,
			Transparency = 1,
			CanCollide = false,
		}, model)
	else
		anchor(name, origin * (SPOTS[name] or CFrame.new()), model)
	end
end

-- Fills one plot slot: the asset model if there is one, else the
-- placeholder. Returns the model, parented.
local function placeSlot(name: string, origin: CFrame, parent: Instance): Model
	local model = Assets.clone(name)
	if model ~= nil then
		model.Name = name
		-- Built around the scene origin; keep its offset from it.
		model:PivotTo(origin * model:GetPivot())
		local missing = WorldSlots.missing(name, Assets.partNames(model), worldSlots)
		Assets.warnMissing(name, missing)
		for _, partName in missing do
			standIn(partName, origin, model)
		end
	else
		model = PLACEHOLDERS[name](origin)
	end
	local placed = model :: Model
	if name == "Shipyard" then
		-- ShipyardService puts the shop prompt on this part.
		(Parts.find(placed, "Counter") :: BasePart):SetAttribute("ShopCounter", true)
	elseif name == "Dock" then
		signLabel(Parts.find(placed, "NameSign") :: BasePart)
	end
	placed.Parent = parent
	clearGrassUnderModel(placed)
	return placed
end

local function placeholderHouse(index: number, cframe: CFrame, parent: Instance)
	local house = Instance.new("Model")
	house.Name = `House_{index}`
	local body = part({
		Name = "Body",
		Size = Vector3.new(10, 7, 9),
		CFrame = cframe * CFrame.new(0, 3.5, 0),
		Color = if index % 2 == 0 then PLANKS else STONE,
		Material = if index % 2 == 0 then Enum.Material.WoodPlanks else Enum.Material.Cobblestone,
	}, house)
	for _, side in { -1, 1 } do
		part({
			ClassName = "WedgePart",
			Name = "Roof",
			Size = Vector3.new(11, 3, 5),
			CFrame = cframe * CFrame.new(0, 8.5, side * 2.5) * CFrame.Angles(0, if side > 0 then math.pi else 0, 0),
			Color = ROOF,
			Material = Enum.Material.Slate,
		}, house)
	end
	part({
		Name = "Door",
		Size = Vector3.new(2.2, 4, 0.2),
		CFrame = cframe * CFrame.new(0, 2, body.Size.Z / 2 + 0.1),
		Color = DARK_WOOD,
		Material = Enum.Material.Wood,
	}, house)
	house.Parent = parent
	clearGrassUnderModel(house)
end

-- The town, once: hand-made House_* models where they were built, or a
-- few placeholder houses around the arrival point.
local function buildTown(port: Instance)
	local town = Instance.new("Folder")
	town.Name = "Town"
	town.Parent = port
	local names = Assets.ofKind("town")
	if #names > 0 then
		for _, name in names do
			local house = Assets.clone(name) :: Model
			house.Parent = town
			clearGrassUnderModel(house)
		end
		return
	end
	for index, x in { -60, -25, 25, 60 } do
		placeholderHouse(index, CFrame.new(x, 0, -105), town)
	end
end

-- The gate into the sea after the launch's last one (owner's answer 5,
-- stage 3 plan): shut, with the sea's name and "в обновлении", no price.
-- It stands on the horizon in the middle of the port, at the bay's mouth
-- past the cape (stage 4 plan, K1; it stood at z = 320 before the
-- backdrop), far past where ships wait during a voyage (every plot's
-- SeaExit at z = 260, VoyageView), so no ship sails through it;
-- tools/play/gate_clearance.lua checks that against the longest hull.
-- Everyone on the server sees it. The sign is on the gate's face, not a
-- BillboardGui: the first minutes show one goal.
local CLOSED_GATE_Z = 700
local function buildClosedGate(port: Instance)
	local seaName = Strings.seaNames[config.launchLastSea + 1]
	if seaName == nil then
		return
	end
	local gate = Instance.new("Model")
	gate.Name = "ClosedGate"
	gate:SetAttribute("SeaId", config.launchLastSea + 1)
	local function stone(name: string, size: Vector3, position: Vector3)
		part({
			Name = name,
			Size = size,
			CFrame = CFrame.new(position),
			Color = STONE,
			Material = Enum.Material.Slate,
		}, gate)
	end
	-- Pillars from below the water to y = 38, an arch on top.
	for _, x in { -22, 22 } do
		stone("Pillar", Vector3.new(6, 50, 6), Vector3.new(x, 13, CLOSED_GATE_Z))
	end
	stone("Arch", Vector3.new(52, 6, 6), Vector3.new(0, 41, CLOSED_GATE_Z))
	-- The shut grille between the pillars.
	for index = 0, 7 do
		part({
			Name = "Bar",
			Size = Vector3.new(1, 34, 1),
			CFrame = CFrame.new(-17.5 + index * 5, 13, CLOSED_GATE_Z),
			Color = IRON,
			Material = Enum.Material.Metal,
		}, gate)
	end
	for _, y in { 4, 22 } do
		part({
			Name = "Crossbar",
			-- Deeper than the bars, so their faces don't share a plane.
			Size = Vector3.new(38, 1.5, 1.2),
			CFrame = CFrame.new(0, y, CLOSED_GATE_Z),
			Color = IRON,
			Material = Enum.Material.Metal,
		}, gate)
	end
	-- Facing the shore (-Z), in front of the pillars.
	sign(
		"Sign",
		`{seaName}\n{Strings.closedGate.label}`,
		CFrame.new(0, 33, CLOSED_GATE_Z - 3.5),
		Vector2.new(36, 7),
		gate
	)
	gate.Parent = port
end

local function buildPlot(index: number, parent: Instance): Plot
	local x = (index - (PortBuilder.PLOT_COUNT + 1) / 2) * PLOT_SPACING
	local origin = CFrame.new(x, 0, 0)

	local folder = Instance.new("Folder")
	folder.Name = `Plot_{index}`
	folder:SetAttribute("PlotIndex", index)
	folder:SetAttribute("OwnerUserId", 0)

	local ground = part({
		Name = "Ground",
		Size = Vector3.new(PLOT_SPACING - 5, 1, 50),
		CFrame = origin * CFrame.new(0, -0.4, -25),
		Color = PLANKS,
		Material = Enum.Material.WoodPlanks,
	}, folder)
	clearGrassUnder(ground.CFrame, ground.Size)

	local slots: { [string]: Model } = {}
	for _, name in worldSlots.plotOrder do
		slots[name] = placeSlot(name, origin, folder)
	end

	-- Plot anchors that belong to no model.
	local anchors = Instance.new("Folder")
	anchors.Name = "Anchors"
	anchors.Parent = folder
	local byName = {
		SeaExit = anchor("SeaExit", origin * CFrame.new(0, WATERLINE, 260), anchors),
		Spawn = anchor("Spawn", origin * CFrame.new(10, 3.5, -10), anchors),
		BossSpot = anchor("BossSpot", origin * CFrame.new(0, WATER_LEVEL, 60), anchors),
	}
	-- The rest by name inside their own slot model.
	for slot, def in worldSlots.plot do
		for _, name in def.required do
			byName[name] = Parts.find(slots[slot], name) :: BasePart
		end
	end

	local boats = Instance.new("Folder")
	boats.Name = "Boats"
	boats.Parent = folder

	folder.Parent = parent
	return { index = index, folder = folder, origin = origin, anchors = byName, boats = boats }
end

-- The Studio place template ships a Baseplate (top at y = 0) and a
-- SpawnLocation; the baseplate would cover the sea. Rojo doesn't sync
-- Workspace, so they are removed at runtime; deleting them from the place
-- in Studio makes this a no-op.
local function removeTemplateParts()
	for _, name in { "Baseplate", "SpawnLocation" } do
		local template = workspace:FindFirstChild(name)
		if template ~= nil and template:IsA("BasePart") then
			template:Destroy()
			print(`[PortBuilder] removed the place template's {name} at runtime`)
		end
	end
end

-- Builds terrain, the town and all plots once. Returns the plots in order.
function PortBuilder.build(): { Plot }
	if RunService:IsStudio() then
		for _, name in worldSlots.plotOrder do
			assert(PLACEHOLDERS[name] ~= nil, `world slot {name} has no placeholder`)
			for _, partName in worldSlots.plot[name].required do
				assert(SPOTS[partName] ~= nil, `required part {partName} of {name} has no spot in SPOTS`)
			end
		end
	end
	Assets.reportScripts()
	removeTemplateParts()
	buildTerrain()

	local port = Instance.new("Folder")
	port.Name = "Port"
	local plotsFolder = Instance.new("Folder")
	plotsFolder.Name = "Plots"
	plotsFolder.Parent = port

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "ArrivalSpawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.CFrame = CFrame.new(0, 0.5, -80)
	spawn.Transparency = 1
	spawn.CanCollide = true
	spawn.Duration = 0
	spawn.Parent = port

	buildTown(port)
	buildClosedGate(port)
	buildFoam(port)
	local plots = {}
	for index = 1, PortBuilder.PLOT_COUNT do
		table.insert(plots, buildPlot(index, plotsFolder))
	end
	port.Parent = workspace
	return plots
end

-- Shows or hides the second dock arm.
function PortBuilder.setDock2(plot: Plot, built: boolean)
	local dock = plot.folder:FindFirstChild("Dock") :: Model
	local arm = dock:FindFirstChild("Dock2Arm") :: BasePart?
	if built and arm == nil then
		part({
			Name = "Dock2Arm",
			Size = Vector3.new(5, 0.5, 12),
			CFrame = plot.anchors.Dock2Site.CFrame,
			Color = PLANKS,
			Material = Enum.Material.WoodPlanks,
		}, dock)
	elseif not built and arm ~= nil then
		arm:Destroy()
	end
end

-- The tavern (stage 3 plan, commit 5.4): a building on the plot's right,
-- opposite the shipyard, from gate 4, with a «Таверна» prompt on its
-- counter (the client opens the window). Built by code, like the second
-- dock's arm.
local TAVERN_BASE = CFrame.new(24, 0, -14)
function PortBuilder.setTavern(plot: Plot, open: boolean)
	local tavern = plot.folder:FindFirstChild("Tavern") :: Model?
	if open and tavern == nil then
		local model = Instance.new("Model")
		model.Name = "Tavern"
		local base = plot.origin * TAVERN_BASE
		part({
			Name = "Platform",
			Size = Vector3.new(14, 1, 12),
			CFrame = base,
			Color = PLANKS,
			Material = Enum.Material.WoodPlanks,
		}, model)
		part({
			Name = "Walls",
			Size = Vector3.new(12, 7, 8),
			CFrame = base * CFrame.new(0, 4, -1.5),
			Color = WOOD,
			Material = Enum.Material.Wood,
		}, model)
		part({
			Name = "Roof",
			Size = Vector3.new(14, 0.8, 10),
			CFrame = base * CFrame.new(0, 7.9, -1.5),
			Color = DARK_WOOD,
			Material = Enum.Material.Wood,
		}, model)
		local counter = part({
			Name = "Counter",
			Size = Vector3.new(8, 3, 2),
			CFrame = base * CFrame.new(0, 2, 3.5),
			Color = DARK_WOOD,
			Material = Enum.Material.Wood,
		}, model)
		sign(
			"Sign",
			"ТАВЕРНА",
			base * CFrame.new(0, 9.6, 3.6) * CFrame.Angles(0, math.pi, 0),
			Vector2.new(7, 2),
			model
		)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "TavernPrompt"
		prompt.ObjectText = Strings.tavern.title
		prompt.ActionText = Strings.tavern.open
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 14
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("OpensTavern", true)
		prompt.Parent = counter
		model.Parent = plot.folder
		clearGrassUnderModel(model)
	elseif not open and tavern ~= nil then
		tavern:Destroy()
	end
end

-- The forge (stage 3 plan, commit 5.5): a stone smithy at the plot's back
-- right, behind the tavern and clear of the warehouse, from gate 5, with
-- an anvil, a hearth and a chimney, and a «Кузница» prompt on the anvil
-- (the client opens the window). Built by code, like the tavern.
local FORGE_BASE = CFrame.new(24, 0, -36)
local EMBER = Style.color(Style.accents.ember)
function PortBuilder.setForge(plot: Plot, open: boolean)
	local forge = plot.folder:FindFirstChild("Forge") :: Model?
	if open and forge == nil then
		local model = Instance.new("Model")
		model.Name = "Forge"
		local base = plot.origin * FORGE_BASE
		part({
			Name = "Platform",
			Size = Vector3.new(14, 1, 12),
			CFrame = base,
			Color = STONE,
			Material = Enum.Material.Slate,
		}, model)
		part({
			Name = "Walls",
			Size = Vector3.new(12, 6, 7),
			CFrame = base * CFrame.new(0, 3.5, -2),
			Color = STONE,
			Material = Enum.Material.Cobblestone,
		}, model)
		part({
			Name = "Roof",
			Size = Vector3.new(14, 0.8, 9),
			CFrame = base * CFrame.new(0, 6.9, -2),
			Color = ROOF,
			Material = Enum.Material.Slate,
		}, model)
		part({
			Name = "Chimney",
			Size = Vector3.new(2, 6, 2),
			CFrame = base * CFrame.new(4, 9.5, -3.5),
			Color = STONE,
			Material = Enum.Material.Brick,
		}, model)
		part({
			Name = "Hearth",
			Size = Vector3.new(3, 1.2, 2),
			CFrame = base * CFrame.new(-3, 1.1, 2.6),
			Color = EMBER,
			Material = Enum.Material.Neon,
		}, model)
		local anvil = part({
			Name = "Anvil",
			Size = Vector3.new(3, 2, 1.6),
			CFrame = base * CFrame.new(2, 1.5, 3.2),
			Color = IRON,
			Material = Enum.Material.Metal,
		}, model)
		sign(
			"Sign",
			"КУЗНИЦА",
			base * CFrame.new(0, 8.6, 2.6) * CFrame.Angles(0, math.pi, 0),
			Vector2.new(7, 2),
			model
		)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "ForgePrompt"
		prompt.ObjectText = Strings.forge.title
		prompt.ActionText = Strings.forge.open
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 14
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("OpensForge", true)
		prompt.Parent = anvil
		model.Parent = plot.folder
		clearGrassUnderModel(model)
	elseif not open and forge ~= nil then
		forge:Destroy()
	end
end

-- The second dock's building site, shown from its gate until it is done.
-- `readyAt` (os.time) drives the countdown every client draws on it.
function PortBuilder.setDock2Construction(plot: Plot, readyAt: number?)
	local existing = plot.folder:FindFirstChild("Dock2Construction") :: Model?
	if readyAt == nil then
		if existing ~= nil then
			existing:Destroy()
		end
		return
	end
	if existing ~= nil then
		existing:SetAttribute("ReadyAt", readyAt)
		return
	end
	local site = Instance.new("Model")
	site.Name = "Dock2Construction"
	local base = plot.anchors.Dock2Site.CFrame
	for index, z in { -5, 0, 5 } do
		part({
			Name = "Beam",
			Size = Vector3.new(5, 0.4, 0.6),
			CFrame = base * CFrame.new(0, 0.3, z),
			Color = if index % 2 == 1 then STRIPE else STRIPE_DARK,
			Material = Enum.Material.WoodPlanks,
		}, site)
	end
	for _, offset in
		{ Vector3.new(-2.2, 2, -5.5), Vector3.new(2.2, 2, -5.5), Vector3.new(-2.2, 2, 5.5), Vector3.new(2.2, 2, 5.5) }
	do
		part({
			Name = "Post",
			Size = Vector3.new(0.5, 4, 0.5),
			CFrame = base * CFrame.new(offset),
			Color = STRIPE,
			Material = Enum.Material.Wood,
		}, site)
	end
	part({
		Name = "Planks",
		Size = Vector3.new(2, 0.8, 3),
		CFrame = base * CFrame.new(0, 0.8, 0),
		Color = PLANKS,
		Material = Enum.Material.WoodPlanks,
	}, site)
	local label = part({
		Name = "Label",
		Size = Vector3.new(1, 1, 1),
		CFrame = base * CFrame.new(0, 6, 0),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	}, site)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Countdown"
	gui.Size = UDim2.fromOffset(220, 50)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 250
	gui.Parent = label
	local text = Instance.new("TextLabel")
	text.Name = "Text"
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.TextScaled = true
	text.Font = Enum.Font.FredokaOne
	text.TextColor3 = Style.color(Style.accents.gateText)
	text.Text = ""
	text.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Parent = text
	site:SetAttribute("ReadyAt", readyAt)
	site.Parent = plot.folder
end

function PortBuilder.setOwnerName(plot: Plot, name: string?)
	local nameSign = plot.anchors.NameSign
	signLabel(nameSign).Text = if name then `Причал {name}` else "Свободный причал"
end

return PortBuilder
