-- The world's light, sky and water from docs/STYLE.md (Style.luau; stage 4
-- plan, part 10, L1): one fixed morning -- ClockTime is set here once and
-- nothing else changes it -- a warm white sun, cold blue-violet shadows, a
-- light haze at the horizon, clouds, turquoise water, and the terrain's
-- sand and grass -- in colours that show the sheet's on the snapshot
-- (Style.calibration; owner's answer 32). The shore's foam is PortBuilder's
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
	Lighting.EnvironmentDiffuseScale = light.environmentDiffuseScale
	Lighting.EnvironmentSpecularScale = light.environmentSpecularScale
	Lighting.ExposureCompensation = light.exposureCompensation
	-- The place template's post effects are off (stage 4 plan, L2): Bloom
	-- whitens the bright under a strong sun, sun rays and depth of field
	-- aren't the sheet's. The snapshot then shows the sheet's colours.
	for _, effect in Lighting:GetChildren() do
		if effect:IsA("PostEffect") then
			effect.Enabled = false
		end
	end

	local sky = Style.sky
	local atmosphere = child(Lighting, "Atmosphere") :: Atmosphere
	atmosphere.Density = sky.hazeDensity
	atmosphere.Offset = sky.hazeOffset
	atmosphere.Haze = sky.haze
	atmosphere.Glare = sky.hazeGlare
	atmosphere.Color = color(sky.hazeColor)
	atmosphere.Decay = color(sky.hazeDecay)

	local skybox = child(Lighting, "Sky") :: Sky
	skybox.SunAngularSize = sky.sunAngularSize

	local terrain = workspace.Terrain
	local clouds = child(terrain, "Clouds") :: Clouds
	clouds.Cover = sky.cloudCover
	clouds.Density = sky.cloudDensity
	clouds.Color = color(sky.cloudColor)

	-- The engine's colours that show the sheet's on the snapshot (owner's
	-- answer 32; Style.calibration).
	local water, engine = Style.water, Style.calibration
	terrain.WaterColor = color(engine.engineWater)
	terrain.WaterTransparency = water.waterTransparency
	terrain.WaterReflectance = water.waterReflectance
	terrain.WaterWaveSize = water.waterWaveSize
	terrain.WaterWaveSpeed = water.waterWaveSpeed
	terrain:SetMaterialColor(Enum.Material.Sand, color(engine.engineSand))
	terrain:SetMaterialColor(Enum.Material.Grass, color(engine.engineGrass))
	terrain:SetMaterialColor(Enum.Material.Ground, color(engine.engineGrass))
end

return LightingService
