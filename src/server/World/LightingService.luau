-- The world's light, sky and water from docs/STYLE.md (Style.luau; stage 4
-- plan, part 10, L1): one fixed morning -- ClockTime is set here once and
-- nothing else changes it -- a warm white sun, cold blue-violet shadows, a
-- light haze at the horizon, clouds, turquoise water, and the terrain's
-- sand and grass in the sheet's palette. The shore's foam is PortBuilder's
-- (it knows where the shore is). Runs once at the server's start, before
-- the port is built.

local Lighting = game:GetService("Lighting")

local Style = require(script.Parent.Style)

local LightingService = {}

local color = Style.color

-- The first child of `className` under `parent`, or a new one.
local function child(parent: Instance, className: string): Instance
	local found = parent:FindFirstChildOfClass(className)
	if found ~= nil then
		return found
	end
	local created = Instance.new(className)
	created.Parent = parent
	return created
end

function LightingService.init()
	local light = Style.light
	Lighting.ClockTime = light.clockTime
	Lighting.GeographicLatitude = light.geographicLatitude
	Lighting.Brightness = light.brightness
	Lighting.ColorShift_Top = color(light.sunColor)
	Lighting.ColorShift_Bottom = color(light.shadowColor)
	Lighting.Ambient = color(light.ambient)
	Lighting.OutdoorAmbient = color(light.outdoorAmbient)

	local sky = Style.sky
	local atmosphere = child(Lighting, "Atmosphere") :: Atmosphere
	atmosphere.Density = sky.hazeDensity
	atmosphere.Offset = sky.hazeOffset
	atmosphere.Haze = sky.haze
	atmosphere.Glare = sky.hazeGlare
	atmosphere.Color = color(sky.hazeColor)
	atmosphere.Decay = color(sky.hazeDecay)

	local terrain = workspace.Terrain
	local clouds = child(terrain, "Clouds") :: Clouds
	clouds.Cover = sky.cloudCover
	clouds.Density = sky.cloudDensity
	clouds.Color = color(sky.cloudColor)

	local water = Style.water
	terrain.WaterColor = color(water.waterColor)
	terrain.WaterTransparency = water.waterTransparency
	terrain.WaterReflectance = water.waterReflectance
	terrain.WaterWaveSize = water.waterWaveSize
	terrain.WaterWaveSpeed = water.waterWaveSpeed
	terrain:SetMaterialColor(Enum.Material.Sand, color(Style.palette.sand))
	terrain:SetMaterialColor(Enum.Material.Grass, color(Style.palette.grass))
	terrain:SetMaterialColor(Enum.Material.Ground, color(Style.palette.ground))
end

return LightingService
