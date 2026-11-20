-- The world's look in one place (docs/STYLE.md, the owner's style sheet of
-- 2026-11-18, part 1: light and water; stage 4 plan, part 10, L1): the
-- light, the sky, the water and its foam, and the palette the code-built
-- placeholders are painted in, and the engine's colours that show the
-- sheet's on the snapshot. Colours are "#RRGGBB" strings as the sheet
-- writes them (Style.color makes a Color3); tests/style.spec.luau keeps
-- every key here equal to the sheet's tables. No Roblox API at load, so
-- Lune reads it too.

local Style = {}

Style.light = {
	-- The owner's 25-35 degrees over the horizon, aimed at 30: Roblox's sun
	-- has a declination of 23.5 degrees, so at latitude 0 an elevation of
	-- 30 is 3.8 hours before noon.
	sunElevationMin = 25,
	sunElevationMax = 35,
	clockTime = 8.2,
	geographicLatitude = 0,
	sunColor = "#FFF1D6",
	-- The cold diffuse light, weaker (owner's answer 30: the lever; stage 4
	-- plan, L2): it greyed the sheet's warm colours on the snapshot.
	ambient = "#16182A",
	outdoorAmbient = "#2A2D44",
	shadowColor = "#484D7A",
	environmentDiffuseScale = 0.25,
	environmentSpecularScale = 0.6,
	brightness = 5,
	exposureCompensation = 0.15,
}

Style.sky = {
	hazeDensity = 0.1,
	hazeOffset = 0.25,
	haze = 0.8,
	hazeGlare = 0.15,
	hazeColor = "#E6E2D8",
	hazeDecay = "#B8C2CC",
	cloudCover = 0.55,
	cloudDensity = 0.55,
	cloudColor = "#FFFFFF",
	-- The Sky's sun, as the place's template has it (L2: the code makes the
	-- Sky if there is none -- Roblox's default sky).
	sunAngularSize = 11,
}

Style.water = {
	-- The sheet's colour on the snapshot; the engine gets
	-- Style.calibration.engineWater (owner's answer 32).
	waterColor = "#2FB5B0",
	waterTransparency = 0,
	waterReflectance = 0.05,
	waterWaveSize = 0.12,
	waterWaveSpeed = 8,
	foamColor = "#FFFFFF",
	foamTransparencyMin = 0.3,
	foamTransparencyMax = 0.6,
	foamPeriod = 4,
	-- The outer foam strip is fainter by this much (both ends).
	foamOuterFade = 0.2,
}

-- The sheet's palette, then the accents it doesn't name (until the
-- models' sheet).
Style.palette = {
	roof = "#C8643C",
	darkWood = "#6B4530",
	plank = "#D9A066",
	stone = "#E8DCC4",
	sand = "#F0D9A0",
	grass = "#7DB855",
	-- Mine: Terrain's Ground (grass without blades under the plots and in
	-- the 4-stud grid's gaps round them) in the grass's green.
	ground = "#7DB855",
	-- Mine: Terrain's Rock of the backdrop -- the cape, the hills' outcrops,
	-- the mountains in haze (stage 4 plan, K1): a warm grey stone.
	rock = "#B3AA9C",
	-- Mine: Terrain's Limestone, only the far mountains (K1): a muted
	-- blue-grey -- in the sun it lights to the haze's colour on stone.
	mountain = "#8C96A3",
}

Style.accents = {
	iron = "#3A3A40",
	belt = "#2D2D32",
	roller = "#6E6E73",
	ember = "#E66E28",
	awning = "#285A96",
	stripe = "#F0C428",
	stripeDark = "#282828",
	signText = "#FFECBE",
	gateText = "#FFDC5A",
}

-- What the engine gets so that the snapshot shows the sheet's colours
-- (owner's answer 32 (а); stage 4 plan, L2): the sheet's water, sand and
-- grass are the targets on the snapshot, and a texture -- the terrain's
-- sand, or none on the water -- lights a colour differently, so these are
-- fitted by tools/build/palette.py until each lit colour is within 10% of
-- the sheet (reports/look_palette.md). Ground takes the grass's.
Style.calibration = {
	engineWater = "#1E676A",
	engineSand = "#FFF5A8",
	engineGrass = "#6FB95A",
}

-- "#RRGGBB" -> Color3 (Roblox only).
function Style.color(hex: string): Color3
	return Color3.fromHex(hex)
end

return Style
