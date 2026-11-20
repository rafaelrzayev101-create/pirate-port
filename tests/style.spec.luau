-- docs/STYLE.md, the owner's style sheet (stage 4 plan, part 10, L1), is
-- the look's acceptance criterion: every key of the world's look
-- (src/server/World/Style.luau) and of the interface's rarity, gold and
-- rainbow numbers (src/client/UI/Theme.luau, read as text: it needs
-- Roblox to load) equals the sheet's table row, and every row of the
-- sheet is in the code.
local fs = require("@lune/fs")
local Testkit = require("./testkit")
local Style = require("../src/server/World/Style")

local t = Testkit.new("Style")

-- The sheet's rows "| `key` | value ... |": a "#RRGGBB" (upper case) or the
-- first number of the value cell; "25–35" keeps both ends.
local function sheet(): { [string]: any }
	local rows = {}
	for line in fs.readFile("docs/STYLE.md"):gmatch("[^\n]+") do
		local key, cell = line:match("^| `(%w+)` | ([^|]+) |")
		if key ~= nil then
			local hex = cell:match("`(#%x%x%x%x%x%x)`")
			if hex ~= nil then
				rows[key] = hex:upper()
			else
				local low, high = cell:match("^(%d+)–(%d+)")
				if low ~= nil then
					rows[key] = { tonumber(low), tonumber(high) }
				else
					rows[key] = tonumber(cell:match("^([%d.]+)"))
				end
			end
		end
	end
	return rows
end

local SECTIONS = { "light", "sky", "water", "palette", "accents", "calibration" }

local function same(actual: any, expected: any): boolean
	if type(actual) == "string" then
		return type(expected) == "string" and actual:upper() == expected
	end
	return type(expected) == "number" and math.abs(actual - expected) < 1e-9
end

t:test("Style.luau: every key equals the sheet's row", function()
	local rows = sheet()
	for _, section in SECTIONS do
		for key, value in (Style :: any)[section] do
			if key == "sunElevationMin" or key == "sunElevationMax" then
				local range = rows.sunElevation
				Testkit.expectTrue(type(range) == "table", "the sheet's sunElevation is a range")
				Testkit.expectEqual(value, if key == "sunElevationMin" then range[1] else range[2], key)
			else
				Testkit.expectTrue(rows[key] ~= nil, `{section}.{key} is not in docs/STYLE.md`)
				Testkit.expectTrue(same(value, rows[key]), `{section}.{key}: {value} against the sheet's {rows[key]}`)
			end
		end
	end
end)

-- The snapshot's guard (owner's answer 32: "so that the next change of
-- the light doesn't throw the colours off silently"; stage 4 plan, L2):
-- tools/build/palette.py, after three passing runs in Play with the live
-- light equal to Style, writes reports/look_palette.md with every number
-- of Style it passed with. A change of the light, the water or the
-- calibration without a new run fails here.
t:test("reports/look_palette.md: a PASS made with today's Style", function()
	local ok, text = pcall(fs.readFile, "reports/look_palette.md")
	Testkit.expectTrue(ok, "reports/look_palette.md is missing: run python3 tools/build/palette.py <label>")
	if not ok then
		return
	end
	Testkit.expectTrue(text:find("\nResult: PASS", 1, true) ~= nil, "the report's result is not PASS")
	local reported: { [string]: string } = {}
	for section, key, value in text:gmatch("\n%- `(%w+)%.(%w+)` = ([^\n]+)") do
		reported[`{section}.{key}`] = value
	end
	local seen = 0
	for _, section in SECTIONS do
		for key, value in (Style :: any)[section] do
			local name = `{section}.{key}`
			local got = reported[name]
			seen += 1
			Testkit.expectTrue(got ~= nil, `{name} is not in reports/look_palette.md: run palette.py again`)
			if got ~= nil then
				local equal = if type(value) == "number"
					then tonumber(got) ~= nil and math.abs((tonumber(got) :: number) - value) < 1e-9
					else got:upper() == tostring(value):upper()
				Testkit.expectTrue(
					equal,
					`{name}: Style has {value}, the snapshot passed with {got} -- run palette.py again`
				)
			end
		end
	end
	local count = 0
	for _ in reported do
		count += 1
	end
	Testkit.expectEqual(count, seen, "the report's numbers are Style's, no more")
end)

-- Theme.luau's "<key> = Color3.fromHex("#..."), and Theme.<key> = <number>.
local function themeNumbers(): { [string]: any }
	local source = fs.readFile("src/client/UI/Theme.luau")
	local found = {}
	for key, hex in source:gmatch('(%w+) = Color3%.fromHex%("(#%x+)"%)') do
		found[key] = hex:upper()
	end
	for key, number in source:gmatch("Theme%.(%w+) = ([%d.]+)\n") do
		found[key] = tonumber(number)
	end
	return found
end

local THEME_KEYS = {
	"common",
	"uncommon",
	"rare",
	"epic",
	"legendary",
	"mythic",
	"gold",
	"goldDark",
	"goldShine",
	"rainbowPeriod",
	"rainbowSaturation",
}

t:test("Theme.luau: the rarities, gold, its gradient's colours and the rainbow equal the sheet", function()
	local rows, theme = sheet(), themeNumbers()
	for _, key in THEME_KEYS do
		Testkit.expectTrue(rows[key] ~= nil, `{key} is not in docs/STYLE.md`)
		Testkit.expectTrue(theme[key] ~= nil, `{key} is not in Theme.luau`)
		Testkit.expectTrue(same(theme[key], rows[key]), `{key}: {theme[key]} against the sheet's {rows[key]}`)
	end
	-- The owner's 3-4 s and 75%.
	Testkit.expectTrue(theme.rainbowPeriod >= 3 and theme.rainbowPeriod <= 4, "a round of the hues in 3-4 s")
	Testkit.expectEqual(theme.rainbowSaturation, 0.75)
end)

-- WCAG's relative luminance of "#RRGGBB" or { r, g, b } (0-255).
local function luminance(rgb: { number }): number
	local sum = 0
	for index, weight in { 0.2126, 0.7152, 0.0722 } do
		local c = rgb[index] / 255
		local linear = if c <= 0.03928 then c / 12.92 else ((c + 0.055) / 1.055) ^ 2.4
		sum += weight * linear
	end
	return sum
end

local function fromHex(hex: string): { number }
	return { tonumber(hex:sub(2, 3), 16), tonumber(hex:sub(4, 5), 16), tonumber(hex:sub(6, 7), 16) } :: { number }
end

t:test("the rarity colours read on the panel: contrast at least 3 : 1 (names are large bold text)", function()
	local source = fs.readFile("src/client/UI/Theme.luau")
	local r, g, b = source:match("Theme%.panel = Color3%.fromRGB%((%d+), (%d+), (%d+)%)")
	Testkit.expectTrue(r ~= nil, "Theme.panel is an RGB colour")
	local panel = luminance({ tonumber(r) :: number, tonumber(g) :: number, tonumber(b) :: number })
	local theme = themeNumbers()
	for _, key in { "common", "uncommon", "rare", "epic", "legendary", "mythic", "gold" } do
		local light = luminance(fromHex(theme[key]))
		local ratio = (light + 0.05) / (panel + 0.05)
		Testkit.expectTrue(ratio >= 3, `{key} {theme[key]} on the panel: {ratio}`)
	end
end)

t:test("the sheet has no row the code doesn't use", function()
	local used = { sunElevation = true }
	for _, section in SECTIONS do
		for key in (Style :: any)[section] do
			used[key] = true
		end
	end
	for _, key in THEME_KEYS do
		used[key] = true
	end
	for key in sheet() do
		Testkit.expectTrue(used[key] == true, `docs/STYLE.md's {key} is in neither Style.luau nor Theme.luau`)
	end
end)

t:test("the light: the morning sun at 25-35 degrees with Roblox's 23.5-degree declination", function()
	-- sin(elevation) = sin(lat) sin(dec) + cos(lat) cos(dec) cos(hour angle).
	local light = Style.light
	local lat, dec = math.rad(light.geographicLatitude), math.rad(23.5)
	local hourAngle = math.rad((light.clockTime - 12) * 15)
	local elevation =
		math.deg(math.asin(math.sin(lat) * math.sin(dec) + math.cos(lat) * math.cos(dec) * math.cos(hourAngle)))
	Testkit.expectTrue(
		elevation >= light.sunElevationMin and elevation <= light.sunElevationMax,
		`the sun at {elevation} degrees`
	)
	Testkit.expectTrue(light.clockTime < 12, "a morning")
end)

return t
