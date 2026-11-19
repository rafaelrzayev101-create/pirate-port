-- The world's look in one place (docs/STYLE.md, the owner's style sheet of
-- 2026-11-18, part 1: light and water; stage 4 plan, part 10, L1): the
-- light, the sky, the water and its foam, and the palette the code-built
-- placeholders are painted in. Colours are "#RRGGBB" strings as the sheet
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
	ambient = "#3C4270",
	outdoorAmbient = "#7A82B8",
	shadowColor = "#6C74B8",
	brightness = 2.5,
}

Style.sky = {
	hazeDensity = 0.28,
	hazeOffset = 0.25,
	haze = 1.6,
	hazeGlare = 0.15,
	hazeColor = "#CADCEB",
	hazeDecay = "#9DB3CC",
	cloudCover = 0.55,
	cloudDensity = 0.55,
	cloudColor = "#FFFFFF",
}

Style.water = {
	waterColor = "#2FB5B0",
	waterTransparency = 0.35,
	waterReflectance = 0.35,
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

-- "#RRGGBB" -> Color3 (Roblox only).
function Style.color(hex: string): Color3
	return Color3.fromHex(hex)
end

return Style
