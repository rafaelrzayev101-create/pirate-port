-- Barrels and wreckage in the harbour (SPEC_SYSTEMS §8; GAME_DESIGN §12;
-- stage 4 plan, S3, reading 7). Barrels (pure) decides; this is the thin
-- layer: the clock, the world's parts, the click, the server's record of
-- every character's path, the reward.
--
-- Every Barrels.nextDelay seconds a barrel or a wreck (half and half)
-- comes on the water before the dock of a random player with 10:00 of play
-- and a ship at sea -- no such player, no barrel -- at most maxAlive at
-- once, each for lifeSeconds. It is Anchored: the server keeps its spot,
-- the client only bobs it (BarrelView). Its attributes are only its id and
-- look; the reward is rolled at the click (Barrels.roll) and granted
-- through RewardService with no key -- the barrel's "taken" stops a repeat.
--
-- The click is a ClickDetector (a tap on a phone); MouseClick goes through
-- the Remotes' bucket as "Barrel_Click". Every refusal is without a strike:
-- gone or taken, before 10:00, too far, a path walking can't make
-- (Barrels.claim). The path is the character's HumanoidRootPart, recorded
-- every Heartbeat; our own teleport (the spawn on the plot) starts the
-- record again (PlotService.onCharacterPlaced).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Barrels = require(Shared.logic.Barrels)
local Ships = require(Shared.logic.Ships)
local config = require(Shared.data.config)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local RewardService = require(script.Parent.RewardService)
local PlotService = require(script.Parent.Parent.World.PlotService)
local Style = require(script.Parent.Parent.World.Style)
local PortBuilder = require(script.Parent.Parent.World.PortBuilder)

local BarrelService = {}

local rng = Random.new()
local rngLike = {
	NextNumber = function()
		return rng:NextNumber()
	end,
}
local state = Barrels.newState()
local rings: { [Player]: Barrels.Ring } = {}
local models: { [number]: Model } = {}
local folder: Folder
-- Where the barrel floats: a little over the water's top.
local FLOAT_Y = PortBuilder.WATER_LEVEL + 0.3
-- How long a taken or expired barrel stays while it fades, seconds.
local FADE_SECONDS = 0.8
local STUDIO = RunService:IsStudio()

local function now(): number
	return os.clock()
end

local function point(v: Vector3): Barrels.Point
	return { x = v.X, y = v.Y, z = v.Z }
end

local function quietOver(data): boolean
	return data ~= nil and data.stats.playSeconds >= config.ftue.quietEvents.untilSeconds
end

local function shipAtSea(data, at: number): boolean
	for _, ship in data.ships do
		if Ships.state(ship, at) == "AtSea" then
			return true
		end
	end
	return false
end

-- Players a barrel may come to now: 10:00 of play, a ship at sea, a plot.
function BarrelService.eligible(): { Player }
	local list = {}
	local at = os.time()
	for _, player in Players:GetPlayers() do
		local data = PlayerData.get(player)
		if quietOver(data) and shipAtSea(data, at) and PlotService.getPlot(player) ~= nil then
			table.insert(list, player)
		end
	end
	return list
end

local function color(hex: string): Color3
	return Style.color(hex)
end

local function piece(model: Model, name: string, size: Vector3, cframe: CFrame, hex: string, shape: Enum.PartType?)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = cframe
	p.Color = color(hex)
	p.Material = if hex == Style.accents.iron then Enum.Material.Metal else Enum.Material.Wood
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape ~= nil then
		p.Shape = shape
	end
	p.Parent = model
	return p
end

-- The placeholder of a look, from simple parts in the sheet's colours
-- (docs/STYLE.md: dark wood, plank, iron) until the builder's pack (stage 4
-- plan, part 12: after K4).
local function build(barrel: Barrels.Barrel): Model
	local model = Instance.new("Model")
	model.Name = `Barrel_{barrel.id}`
	local at = CFrame.new(barrel.point.x, barrel.point.y, barrel.point.z)
	local root
	if barrel.look == "barrel" then
		-- Lying on its side, bands across.
		root = piece(model, "Body", Vector3.new(3, 2.4, 2.4), at, Style.palette.darkWood, Enum.PartType.Cylinder)
		for _, x in { -0.9, 0.9 } do
			piece(
				model,
				"Band",
				Vector3.new(0.25, 2.55, 2.55),
				at * CFrame.new(x, 0, 0),
				Style.accents.iron,
				Enum.PartType.Cylinder
			)
		end
	else
		-- A raft of planks with a crate on it.
		root = piece(model, "Raft", Vector3.new(5, 0.4, 3.2), at, Style.palette.plank)
		piece(model, "Plank", Vector3.new(5.4, 0.3, 0.8), at * CFrame.new(0, 0.3, -0.9), Style.palette.darkWood)
		piece(model, "Crate", Vector3.new(1.8, 1.8, 1.8), at * CFrame.new(0.8, 1.1, 0.3), Style.palette.darkWood)
	end
	model.PrimaryPart = root
	model:SetAttribute("BarrelId", barrel.id)
	model:SetAttribute("Look", barrel.look)
	local detector = Instance.new("ClickDetector")
	detector.MaxActivationDistance = config.barrels.maxDistance
	detector.Parent = model
	detector.MouseClick:Connect(function(player)
		BarrelService.click(player, barrel.id)
	end)
	model.Parent = folder
	return model
end

-- A barrel before `owner`'s dock now, if there is room. Returns its id.
local function spawnFor(owner: Player): number?
	local plot = PlotService.getPlot(owner)
	if plot == nil then
		return nil
	end
	local b = config.barrels
	local spot = plot.origin
		* CFrame.new(
			(rng:NextNumber() * 2 - 1) * b.spawnSpread,
			FLOAT_Y,
			b.spawnAhead[1] + rng:NextNumber() * (b.spawnAhead[2] - b.spawnAhead[1])
		)
	local barrel = Barrels.spawn(state, now(), point(spot.Position), owner.UserId, rngLike, config)
	if barrel == nil then
		return nil
	end
	models[barrel.id] = build(barrel)
	return barrel.id
end

-- Studio's check (DevService, Dev_ForceServerEvent("barrel")): a barrel
-- before this player's dock now, whatever the clock says.
function BarrelService.forceFor(player: Player): number?
	return spawnFor(player)
end

-- Barrels taken or expired leave the state; an expired one fades on the
-- clients (attribute Gone) and goes, a taken one is already going.
local function clear(at: number)
	for _, id in Barrels.expire(state, at, config) do
		local model = models[id]
		models[id] = nil
		if model ~= nil and model:GetAttribute("TakenBy") == nil then
			model:SetAttribute("Gone", true)
			task.delay(FADE_SECONDS, function()
				model:Destroy()
			end)
		end
	end
end

-- A click on barrel `id` (ClickDetector.MouseClick; Studio's check
-- calls it too, past the detector's distance). Returns (ok, reason).
function BarrelService.click(player: Player, id: number): (boolean, string?)
	if not Remotes.input("Barrel_Click", player) then
		return false, "throttled"
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local ring = rings[player]
	local data = PlayerData.get(player)
	if root == nil or humanoid == nil or ring == nil or data == nil then
		return false, "no character"
	end
	local ok, reason = Barrels.claim(state, id, now(), {
		quietOver = quietOver(data),
		point = point(root.Position),
		ring = ring,
		walkSpeed = humanoid.WalkSpeed,
	}, config)
	if not ok then
		if reason == "implausible" then
			Remotes.reject(player, "Barrel_Click", "a path walking can't make")
		end
		return false, reason
	end
	local seaId = data.seaUnlocked
	local reward = Barrels.roll(rngLike, seaId, config)
	local granted, parts = RewardService.grant(player, reward, "barrel", seaId)
	if granted then
		for _, part in parts do
			if part.kind == "coins" then
				PlayerData.pushEvent(player, { kind = "coins", amount = part.amount })
			end
		end
	end
	local model = models[id]
	if model ~= nil then
		model:SetAttribute("TakenBy", player.UserId)
		task.delay(FADE_SECONDS, function()
			model:Destroy()
		end)
	end
	if STUDIO then
		print(`[BarrelService] {player.Name} took barrel {id}: {reward.kind}`)
	end
	return true, reward.kind
end

function BarrelService.init()
	folder = Instance.new("Folder")
	folder.Name = "Barrels"
	folder.Parent = workspace

	PlotService.onCharacterPlaced(function(player, character)
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root ~= nil then
			rings[player] = Barrels.newRing(now(), point(root.Position))
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		rings[player] = nil
	end)
	RunService.Heartbeat:Connect(function()
		local at = now()
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root ~= nil then
				local ring = rings[player]
				if ring == nil then
					rings[player] = Barrels.newRing(at, point(root.Position))
				else
					Barrels.record(ring, at, point(root.Position), config)
				end
			end
		end
		clear(at)
	end)
	task.spawn(function()
		while true do
			task.wait(Barrels.nextDelay(rngLike, config))
			local candidates = BarrelService.eligible()
			if #candidates > 0 then
				spawnFor(candidates[rng:NextInteger(1, #candidates)])
			end
		end
	end)
end

return BarrelService
