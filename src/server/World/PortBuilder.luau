-- Builds the port in code (CLAUDE.md rule 5): terrain for sea and shore,
-- then eight player plots along the shore. Land is at z < 0, the sea at
-- z > 0, and every plot faces +Z. Named invisible anchor parts mark the
-- spots other code needs (dock slots, conveyor ends, spawn, boss spot),
-- so the client can find them by name instead of repeating the layout.

local PortBuilder = {}

PortBuilder.PLOT_COUNT = 8
local PLOT_SPACING = 85
local WATER_LEVEL = -2

local WOOD = Color3.fromRGB(130, 92, 58)
local DARK_WOOD = Color3.fromRGB(92, 64, 40)
local PLANKS = Color3.fromRGB(168, 124, 80)
local STONE = Color3.fromRGB(150, 146, 136)
local ROOF = Color3.fromRGB(160, 60, 45)
local BELT = Color3.fromRGB(45, 45, 50)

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

-- A board with text on its Front face (-Z of `cframe`). Signs read from
-- the sea side are turned by pi around Y.
local function sign(text: string, cframe: CFrame, size: Vector2, parent: Instance): BasePart
	local board = part({
		Name = "Sign",
		Size = Vector3.new(size.X, size.Y, 0.3),
		CFrame = cframe,
		Color = DARK_WOOD,
		Material = Enum.Material.Wood,
		CanCollide = false,
	}, parent)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.PixelsPerStud = 40
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.fromRGB(255, 236, 190)
	label.Text = text
	label.Parent = gui
	-- Keep the text off the board's edges (and off anything framing it).
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0.05, 0)
	padding.PaddingRight = UDim.new(0.05, 0)
	padding.PaddingTop = UDim.new(0.1, 0)
	padding.PaddingBottom = UDim.new(0.1, 0)
	padding.Parent = label
	return board
end

local function buildTerrain()
	local terrain = workspace.Terrain
	local width = PLOT_SPACING * PortBuilder.PLOT_COUNT + 200
	terrain:FillBlock(CFrame.new(0, WATER_LEVEL - 14, 240), Vector3.new(width + 600, 28, 480), Enum.Material.Water)
	terrain:FillBlock(CFrame.new(0, WATER_LEVEL - 34, 240), Vector3.new(width + 600, 12, 480), Enum.Material.Sand)
	terrain:FillBlock(CFrame.new(0, -7, 3), Vector3.new(width, 10, 6), Enum.Material.Sand)
	terrain:FillBlock(CFrame.new(0, -6, -55), Vector3.new(width, 12, 110), Enum.Material.Grass)
end

-- Grass decoration grows blades up through parts that sit just above the
-- terrain (the plot's plank ground is 0.1 stud higher), so under a plot
-- the grass becomes Ground, which has no blades.
local function clearGrassUnder(cframe: CFrame, size: Vector3)
	local half = size / 2
	local center = cframe.Position
	local region = Region3.new(center - Vector3.new(half.X, 4, half.Z), center + Vector3.new(half.X, 4, half.Z))
	workspace.Terrain:ReplaceMaterial(region:ExpandToGrid(4), 4, Enum.Material.Grass, Enum.Material.Ground)
end

local function buildPier(folder: Folder, origin: CFrame)
	local pier = Instance.new("Model")
	pier.Name = "Pier"
	part({
		Name = "Deck",
		Size = Vector3.new(6, 0.6, 40),
		CFrame = origin * CFrame.new(0, 0.7, 18),
		Color = PLANKS,
		Material = Enum.Material.WoodPlanks,
	}, pier)
	for z = 2, 38, 9 do
		for _, x in { -2.6, 2.6 } do
			part({
				Name = "Post",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(14, 0.8, 0.8),
				CFrame = origin * CFrame.new(x, -6, z) * CFrame.Angles(0, 0, math.rad(90)),
				Color = DARK_WOOD,
				Material = Enum.Material.Wood,
			}, pier)
		end
	end
	-- Dock 1 arm, to the left of the pier.
	part({
		Name = "Dock1Arm",
		Size = Vector3.new(5, 0.5, 12),
		CFrame = origin * CFrame.new(-5.5, 0.65, 26),
		Color = PLANKS,
		Material = Enum.Material.WoodPlanks,
	}, pier)
	pier.Parent = folder
end

local function buildWarehouse(folder: Folder, origin: CFrame)
	local warehouse = Instance.new("Model")
	warehouse.Name = "Warehouse"
	local base = origin * CFrame.new(0, 0, -32)
	part({
		Name = "Floor",
		Size = Vector3.new(18, 1, 16),
		CFrame = base * CFrame.new(0, 0, 0),
		Color = STONE,
		Material = Enum.Material.Cobblestone,
	}, warehouse)
	local wallProps = { Color = WOOD, Material = Enum.Material.WoodPlanks }
	local function wall(name: string, size: Vector3, offset: CFrame)
		local props = table.clone(wallProps)
		props.Name = name
		props.Size = size
		props.CFrame = base * offset
		part(props, warehouse)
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
	sign("СКЛАД", base * CFrame.new(0, 8, 8.2) * CFrame.Angles(0, math.pi, 0), Vector2.new(7, 2), warehouse)
	anchor("CratePile", base * CFrame.new(0, 1.5, -2), warehouse)
	warehouse.Parent = folder
end

local function buildConveyor(folder: Folder, origin: CFrame)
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
			Color = Color3.fromRGB(110, 110, 115),
			Material = Enum.Material.Metal,
		}, conveyor)
	end
	anchor("ConveyorStart", origin * CFrame.new(0, 1.7, -2), conveyor)
	anchor("ConveyorEnd", origin * CFrame.new(0, 1.7, -23), conveyor)
	conveyor.Parent = folder
end

local function buildShipyard(folder: Folder, origin: CFrame)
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
	local counter = part({
		Name = "Counter",
		Size = Vector3.new(10, 3, 2),
		CFrame = base * CFrame.new(0, 2, 3),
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
		Color = Color3.fromRGB(40, 90, 150),
		Material = Enum.Material.Fabric,
	}, shipyard)
	sign("ВЕРФЬ", base * CFrame.new(0, 10.3, 6.2) * CFrame.Angles(0, math.pi, 0), Vector2.new(7, 2), shipyard)
	-- The shop prompt hangs off the counter; the shipyard commit wires it.
	counter:SetAttribute("ShopCounter", true)
	shipyard.Parent = folder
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
		Color = Color3.fromRGB(196, 170, 120),
		Material = Enum.Material.WoodPlanks,
	}, folder)
	clearGrassUnder(ground.CFrame, ground.Size)

	buildPier(folder, origin)
	buildWarehouse(folder, origin)
	buildConveyor(folder, origin)
	buildShipyard(folder, origin)

	local signWidth = 10
	local nameSign =
		sign("Свободный причал", origin * CFrame.new(0, 7, -1), Vector2.new(signWidth, 2), folder)
	nameSign.Name = "NameSign"
	-- Posts flank the board, outside its edges and in its own plane, so
	-- they never cover the text or cut through the board.
	for _, side in { -1, 1 } do
		part({
			Name = "SignPost",
			Size = Vector3.new(0.6, 8, 0.6),
			CFrame = origin * CFrame.new(side * (signWidth / 2 + 0.3), 4, -1),
			Color = DARK_WOOD,
			Material = Enum.Material.Wood,
		}, folder)
	end

	local anchors = Instance.new("Folder")
	anchors.Name = "Anchors"
	anchors.Parent = folder
	local waterline = WATER_LEVEL + 0.4
	local byName = {
		Dock1 = anchor("Dock1", origin * CFrame.new(-11, waterline, 26), anchors),
		Dock2 = anchor("Dock2", origin * CFrame.new(11, waterline, 26), anchors),
		SeaExit = anchor("SeaExit", origin * CFrame.new(0, waterline, 260), anchors),
		Spawn = anchor("Spawn", origin * CFrame.new(10, 3.5, -10), anchors),
		BossSpot = anchor("BossSpot", origin * CFrame.new(0, WATER_LEVEL, 60), anchors),
		Dock2Site = anchor("Dock2Site", origin * CFrame.new(5.5, 0.65, 26), anchors),
	}
	for _, name in { "ConveyorStart", "ConveyorEnd" } do
		byName[name] = (folder:FindFirstChild("Conveyor") :: Model):FindFirstChild(name) :: BasePart
	end
	byName.CratePile = (folder:FindFirstChild("Warehouse") :: Model):FindFirstChild("CratePile") :: BasePart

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

-- Builds terrain and all plots once. Returns the plots in index order.
function PortBuilder.build(): { Plot }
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

	local plots = {}
	for index = 1, PortBuilder.PLOT_COUNT do
		table.insert(plots, buildPlot(index, plotsFolder))
	end
	port.Parent = workspace
	return plots
end

-- Shows or hides the second dock arm.
function PortBuilder.setDock2(plot: Plot, built: boolean)
	local pier = plot.folder:FindFirstChild("Pier") :: Model
	local arm = pier:FindFirstChild("Dock2Arm") :: BasePart?
	if built and arm == nil then
		part({
			Name = "Dock2Arm",
			Size = Vector3.new(5, 0.5, 12),
			CFrame = plot.anchors.Dock2Site.CFrame,
			Color = PLANKS,
			Material = Enum.Material.WoodPlanks,
		}, pier)
	elseif not built and arm ~= nil then
		arm:Destroy()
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
			Color = if index % 2 == 1 then Color3.fromRGB(240, 196, 40) else Color3.fromRGB(40, 40, 40),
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
			Color = Color3.fromRGB(240, 196, 40),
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
	text.TextColor3 = Color3.fromRGB(255, 220, 90)
	text.Text = ""
	text.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Parent = text
	site:SetAttribute("ReadyAt", readyAt)
	site.Parent = plot.folder
end

function PortBuilder.setOwnerName(plot: Plot, name: string?)
	local nameSign = plot.folder:FindFirstChild("NameSign") :: BasePart
	local label = (nameSign:FindFirstChildOfClass("SurfaceGui") :: SurfaceGui):FindFirstChild("Text") :: TextLabel
	label.Text = if name then `Причал {name}` else "Свободный причал"
end

return PortBuilder
