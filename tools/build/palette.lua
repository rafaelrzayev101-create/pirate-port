-- What each node of a grid over the viewport shows, seen from a given
-- camera (stage 4 plan, part 12, B1; tools/build/palette.py). Client code
-- for execute_luau; palette.py fills in %POS% and %AT% ("x,y,z"), %STEP%,
-- %FAR%, %DEEP% and %COLORS% ("RRGGBB,RRGGBB").
--
-- One letter a node (rows of text):
--   S / s  Terrain Sand facing up, in sun / in shadow
--   G / g  Terrain Grass facing up
--   D / d  Terrain Ground facing up
--   W / w  Terrain Water, deep (%DEEP% studs or more) / shallow
--   1..9   a part of the sheet's colour number n (%COLORS%), in sun;
--          a, b, c, e, f, h, i, j, k the same in shadow
--   A..Z   (after the letters above) a part of the asset model number k
--          (attribute AssetSlot), in sun -- listed after the grid
--   .      anything else, or farther than %FAR% studs
-- The rays are the camera's own: position %POS% looking at %AT%, the
-- client camera's field of view and viewport, so the grid matches a
-- capture taken from that camera.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")

local camera = workspace.CurrentCamera
local function vector(text: string): Vector3
	local parts = string.split(text, ",")
	return Vector3.new(tonumber(parts[1]) :: number, tonumber(parts[2]) :: number, tonumber(parts[3]) :: number)
end
local STEP, FAR, DEEP = tonumber("%STEP%") :: number, tonumber("%FAR%") :: number, tonumber("%DEEP%") :: number
local COLORS = string.split("%COLORS%", ",")
local position, at = vector("%POS%"), vector("%AT%")
local view = CFrame.lookAt(position, at)
local size = camera.ViewportSize
local tanY = math.tan(math.rad(camera.FieldOfView) / 2)
local tanX = tanY * size.X / size.Y
local sun = Lighting:GetSunDirection()

local exclude = {}
local character = Players.LocalPlayer.Character
if character then
	table.insert(exclude, character)
end
local wet = RaycastParams.new()
wet.FilterType = Enum.RaycastFilterType.Exclude
wet.FilterDescendantsInstances = exclude
wet.IgnoreWater = false
local dry = RaycastParams.new()
dry.FilterType = Enum.RaycastFilterType.Exclude
dry.FilterDescendantsInstances = exclude
dry.IgnoreWater = true

local function lit(point: Vector3, normal: Vector3): boolean
	if normal:Dot(sun) <= 0.05 then
		return false
	end
	return workspace:Raycast(point + normal * 0.1, sun * 600, dry) == nil
end

local colorIndex = {}
for index, hex in COLORS do
	colorIndex[hex] = index
end
local SHADE = "abcefhijk" -- no d, g, s, w: they're Terrain in shadow
local MODEL = "ABCEFHIJKLMNOPQRTUVXYZ" -- no D, G, S, W: they're Terrain
local models, modelIndex = {}, {}

local function assetModel(part: Instance): Instance?
	local node = part.Parent
	while node and node ~= workspace do
		if node:GetAttribute("AssetSlot") ~= nil then
			return node
		end
		node = node.Parent
	end
	return nil
end

local rows = {}
for y = STEP // 2, size.Y - 1, STEP do
	local row = table.create(math.ceil(size.X / STEP))
	for x = STEP // 2, size.X - 1, STEP do
		local nx, ny = 2 * x / size.X - 1, 1 - 2 * y / size.Y
		local direction = (view.LookVector + view.RightVector * nx * tanX + view.UpVector * ny * tanY).Unit
		local hit = workspace:Raycast(position, direction * FAR, wet)
		local letter = "."
		if hit then
			local part, normal, point = hit.Instance, hit.Normal, hit.Position
			if part:IsA("Terrain") then
				local material = hit.Material
				if material == Enum.Material.Water then
					local bottom = workspace:Raycast(point + Vector3.new(0, 0.05, 0), Vector3.new(0, -40, 0), dry)
					local depth = if bottom then point.Y - bottom.Position.Y else 40
					letter = if depth >= DEEP then "W" else "w"
				elseif normal.Y > 0.9 then
					local sunny = lit(point, normal)
					if material == Enum.Material.Sand then
						letter = if sunny then "S" else "s"
					elseif material == Enum.Material.Grass then
						letter = if sunny then "G" else "g"
					elseif material == Enum.Material.Ground then
						letter = if sunny then "D" else "d"
					end
				end
			elseif part:IsA("BasePart") then
				local model = assetModel(part)
				if model then
					if lit(point, normal) then
						if modelIndex[model] == nil and #models < #MODEL then
							table.insert(models, model:GetAttribute("AssetSlot") .. "@" .. model:GetFullName())
							modelIndex[model] = #models
						end
						local k = modelIndex[model]
						if k then
							letter = MODEL:sub(k, k)
						end
					end
				else
					local n = colorIndex[part.Color:ToHex():upper()]
					if n then
						letter = if lit(point, normal) then tostring(n) else SHADE:sub(n, n)
					end
				end
			end
		end
		table.insert(row, letter)
	end
	table.insert(rows, table.concat(row))
end
return STEP .. "\n" .. table.concat(models, "|") .. "\n" .. table.concat(rows, "\n")
