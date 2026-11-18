-- Pets follow their player (stage 3 plan, commit 5.3; GAME_DESIGN §12):
-- the server writes each player's worn pets into the "Pets" attribute
-- ("itemId:variant,..."), and every client builds, for every player,
-- small models from parts -- the species by its shape (and its colours),
-- the variant by its colour (gold metal, a rainbow's hue going round) --
-- and walks them behind the character. Nothing physical on the server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local items = require(Shared.data.items)
local Theme = require(script.Parent.Theme)

local PetView = {}

local SIZE = 1.4
-- Where the pets walk: behind the character, side by side.
local BEHIND, SPREAD, HEIGHT = 3.2, 2.4, 0.6

local folder: Folder
local byPlayer: { [Player]: { models: { Model }, key: string } } = {}

-- A species' shape (stage 3 plan, commit 5.3: the species by its shape,
-- the variant by its colour): the body, then parts fixed to it -- size,
-- offset from the body, accent (the species' second colour) or body.
local BALL, BLOCK, CYLINDER = Enum.PartType.Ball, Enum.PartType.Block, Enum.PartType.Cylinder
local SHAPES = {
	-- Parrot: a ball, a beak and a tail.
	[3] = {
		body = { BALL, Vector3.new(1.3, 1.4, 1.3) },
		parts = {
			{ BLOCK, Vector3.new(0.3, 0.3, 0.5), CFrame.new(0, 0, -0.8), true },
			{ BLOCK, Vector3.new(0.5, 0.15, 0.9), CFrame.new(0, -0.2, 0.9) * CFrame.Angles(0.5, 0, 0), false },
		},
	},
	-- Monkey: a ball, a face and two ears.
	[4] = {
		body = { BALL, Vector3.new(1.4, 1.4, 1.4) },
		parts = {
			{ BALL, Vector3.new(0.9, 0.8, 0.4), CFrame.new(0, -0.1, -0.55), true },
			{ BALL, Vector3.new(0.45, 0.45, 0.25), CFrame.new(-0.75, 0.25, 0), true },
			{ BALL, Vector3.new(0.45, 0.45, 0.25), CFrame.new(0.75, 0.25, 0), true },
		},
	},
	-- Crab: a flat wide body and two claws.
	[5] = {
		body = { BALL, Vector3.new(1.8, 0.8, 1.3) },
		parts = {
			{ BALL, Vector3.new(0.5, 0.4, 0.5), CFrame.new(-1.05, 0.15, -0.5), true },
			{ BALL, Vector3.new(0.5, 0.4, 0.5), CFrame.new(1.05, 0.15, -0.5), true },
		},
	},
	-- Turtle: a flat shell and a head (the eyes on the head).
	[6] = {
		eyes = Vector3.new(0.12, 0.05, -1.3),
		body = { CYLINDER, Vector3.new(0.6, 1.7, 1.7), CFrame.Angles(0, 0, math.pi / 2) },
		parts = {
			{ BALL, Vector3.new(0.6, 0.55, 0.6), CFrame.new(0, -0.05, -1.05), true },
		},
	},
	-- Seahorse: an upright body, a head and a snout (the eyes on the head).
	[7] = {
		eyes = Vector3.new(0.15, 0.95, -0.35),
		body = { CYLINDER, Vector3.new(1.4, 0.7, 0.7), CFrame.Angles(0, 0, math.pi / 2) },
		parts = {
			{ BALL, Vector3.new(0.8, 0.8, 0.8), CFrame.new(0, 0.85, 0), false },
			{
				CYLINDER,
				Vector3.new(0.5, 0.25, 0.25),
				CFrame.new(0, 0.85, -0.55) * CFrame.Angles(0, math.pi / 2, 0),
				true,
			},
		},
	},
}
local DEFAULT_SHAPE = { body = { BALL, Vector3.new(SIZE, SIZE, SIZE) }, parts = {} }
-- The eyes on a round body's front, unless the shape says where.
local DEFAULT_EYES = Vector3.new(0.3, 0.3, -0.6)

local function part(name: string, shape: Enum.PartType, size: Vector3, color: Color3, material: Enum.Material): Part
	local each = Instance.new("Part")
	each.Name = name
	each.Shape = shape
	each.Size = size
	each.Color = color
	each.Material = material
	each.Anchored = true
	each.CanCollide = false
	each.CanQuery = false
	each.CanTouch = false
	each.CastShadow = false
	return each
end

local function buildPet(itemId: string, variant: string): Model
	local def = items[itemId]
	local seaId = if def ~= nil then def.seaId else 0
	local color = Theme.pet.bySea[seaId] or Theme.pet.other
	local accent = Theme.pet.accentBySea[seaId] or Theme.pet.other
	local material = Enum.Material.SmoothPlastic
	-- The variant by its colour: gold metal, a rainbow's hue going round.
	if variant == "gold" then
		color, material = Theme.pet.gold, Enum.Material.Metal
	end
	local shape = SHAPES[seaId] or DEFAULT_SHAPE
	local model = Instance.new("Model")
	model.Name = itemId
	local body = part("Body", shape.body[1], shape.body[2], color, material)
	body:SetAttribute("Turn", shape.body[3] or CFrame.new())
	body.Parent = model
	for index, spec in shape.parts do
		local piece = part(`Part{index}`, spec[1], spec[2], if spec[4] then accent else color, material)
		piece:SetAttribute("Offset", spec[3])
		piece:SetAttribute("Accent", spec[4] == true)
		piece.Parent = model
	end
	local eyes = shape.eyes or DEFAULT_EYES
	for side = -1, 1, 2 do
		local eye = part("Eye", BALL, Vector3.new(0.25, 0.25, 0.25), Theme.pet.eye, Enum.Material.SmoothPlastic)
		eye:SetAttribute("Offset", CFrame.new(side * eyes.X, eyes.Y, eyes.Z))
		eye.Parent = model
	end
	model:SetAttribute("Rainbow", variant == "rainbow")
	model.PrimaryPart = body
	model.Parent = folder
	return model
end

local function rebuild(player: Player)
	local entry = byPlayer[player]
	local key = player:GetAttribute("Pets")
	key = if type(key) == "string" then key else ""
	if entry ~= nil and entry.key == key then
		return
	end
	if entry ~= nil then
		for _, model in entry.models do
			model:Destroy()
		end
	end
	local models = {}
	for worn in string.gmatch(key, "[^,]+") do
		local itemId, variant = string.match(worn, "^([%w_]+):(%a+)$")
		if itemId ~= nil then
			table.insert(models, buildPet(itemId, variant :: string))
		end
	end
	byPlayer[player] = { models = models, key = key }
end

local function watch(player: Player)
	rebuild(player)
	player:GetAttributeChangedSignal("Pets"):Connect(function()
		rebuild(player)
	end)
end

local function step()
	local now = os.clock()
	for player, entry in byPlayer do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		for index, model in entry.models do
			local body = model.PrimaryPart
			if body ~= nil then
				-- The pet's own frame (its body's turn applied on top).
				local frame = model:GetAttribute("Frame") :: CFrame?
				if root ~= nil then
					local count = #entry.models
					local offset = (index - (count + 1) / 2) * SPREAD
					local bob = math.sin(now * 3 + index) * 0.25
					local target = root.CFrame * CFrame.new(offset, HEIGHT + bob - 2, BEHIND)
					frame = if frame ~= nil then frame:Lerp(target, 0.15) else target
					model:SetAttribute("Frame", frame)
				end
				local hidden = root == nil or frame == nil
				local rainbow = if model:GetAttribute("Rainbow")
					then Theme.rainbowAt(now / Theme.rainbowPeriod + index * 0.2)
					else nil
				body.Transparency = if hidden then 1 else 0
				if frame ~= nil then
					body.CFrame = frame * (body:GetAttribute("Turn") or CFrame.new())
				end
				if rainbow ~= nil then
					body.Color = rainbow
				end
				for _, piece in model:GetChildren() do
					if piece ~= body and piece:IsA("BasePart") then
						piece.Transparency = body.Transparency
						if frame ~= nil then
							piece.CFrame = frame * (piece:GetAttribute("Offset") or CFrame.new())
						end
						if rainbow ~= nil and piece:GetAttribute("Accent") == false then
							piece.Color = rainbow
						end
					end
				end
			end
		end
	end
end

function PetView.init()
	folder = Instance.new("Folder")
	folder.Name = "LocalPets"
	folder.Parent = workspace
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(player)
		local entry = byPlayer[player]
		if entry ~= nil then
			for _, model in entry.models do
				model:Destroy()
			end
		end
		byPlayer[player] = nil
	end)
	RunService.RenderStepped:Connect(step)
end

return PetView
