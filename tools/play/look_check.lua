-- Play check through Studio's MCP (execute_luau on the Client), stage 4
-- plan, part 10, L1 (docs/STYLE.md), by steps (run_look_check.py compares
-- with the sheet):
--   "light"  the sun's elevation and the Lighting, Atmosphere, Clouds,
--            water and terrain material values, "key=value" a line, and
--            Lighting's children;
--   "colors" every visible part of the port's placeholders (workspace.Port
--            without the boats and the foam): "hex count" a line, then
--            "off <hex> <path>" for a part outside %ALLOWED%;
--   "foam"   the foam parts: their count, z, and transparency over 2 s;
--   "grant"  Dev_GrantItem of %ITEM% gold and rainbow (for the hold);
--   "names"  the open hold's rows of %ITEM%: the gold one has the gradient,
--            the rainbow one turns, each name 14 px or more;
--   "scroll" the open hold scrolled to the gold row (for the capture).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local STEP = "%STEP%"

if STEP == "light" then
	local lines = {}
	local function put(key, value)
		table.insert(lines, `{key}={value}`)
	end
	local function hex(color: Color3): string
		return "#" .. color:ToHex():upper()
	end
	put("sunElevation", string.format("%.2f", math.deg(math.asin(Lighting:GetSunDirection().Y))))
	put("clockTime", Lighting.ClockTime)
	put("geographicLatitude", Lighting.GeographicLatitude)
	put("brightness", Lighting.Brightness)
	put("sunColor", hex(Lighting.ColorShift_Top))
	put("shadowColor", hex(Lighting.ColorShift_Bottom))
	put("ambient", hex(Lighting.Ambient))
	put("outdoorAmbient", hex(Lighting.OutdoorAmbient))
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere ~= nil then
		put("hazeDensity", atmosphere.Density)
		put("hazeOffset", atmosphere.Offset)
		put("haze", atmosphere.Haze)
		put("hazeGlare", atmosphere.Glare)
		put("hazeColor", hex(atmosphere.Color))
		put("hazeDecay", hex(atmosphere.Decay))
	end
	local terrain = workspace.Terrain
	local clouds = terrain:FindFirstChildOfClass("Clouds")
	if clouds ~= nil then
		put("cloudCover", clouds.Cover)
		put("cloudDensity", clouds.Density)
		put("cloudColor", hex(clouds.Color))
	end
	put("waterColor", hex(terrain.WaterColor))
	put("waterTransparency", terrain.WaterTransparency)
	put("waterReflectance", terrain.WaterReflectance)
	put("waterWaveSize", terrain.WaterWaveSize)
	put("waterWaveSpeed", terrain.WaterWaveSpeed)
	put("sand", hex(terrain:GetMaterialColor(Enum.Material.Sand)))
	put("grass", hex(terrain:GetMaterialColor(Enum.Material.Grass)))
	local children = {}
	for _, child in Lighting:GetChildren() do
		table.insert(children, child.ClassName)
	end
	table.sort(children)
	put("children", table.concat(children, ","))
	return table.concat(lines, "\n")
end

if STEP == "colors" then
	local allowed = {}
	for hexText in string.gmatch("%ALLOWED%", "[^,]+") do
		allowed[hexText:upper()] = true
	end
	local port = workspace:FindFirstChild("Port")
	if port == nil then
		return "no Port"
	end
	local counts, off = {}, {}
	for _, item in port:GetDescendants() do
		if item:IsA("BasePart") and item.Transparency < 1 then
			-- Boats are models (their sheet comes next); the foam is water's.
			if item:FindFirstAncestor("Boats") == nil and item:FindFirstAncestor("ShoreFoam") == nil then
				local hexText = "#" .. item.Color:ToHex():upper()
				counts[hexText] = (counts[hexText] or 0) + 1
				if not allowed[hexText] and #off < 20 then
					table.insert(off, `off {hexText} {item:GetFullName()}`)
				end
			end
		end
	end
	local lines = {}
	for hexText, count in counts do
		table.insert(lines, `{hexText} {count}`)
	end
	table.sort(lines)
	for _, line in off do
		table.insert(lines, line)
	end
	return table.concat(lines, "\n")
end

if STEP == "foam" then
	local parts = CollectionService:GetTagged("ShoreFoam")
	local low, high, zs = math.huge, -math.huge, {}
	for _ = 1, 20 do
		for _, part in parts do
			if part:IsA("BasePart") then
				low = math.min(low, part.Transparency)
				high = math.max(high, part.Transparency)
			end
		end
		task.wait(0.1)
	end
	for _, part in parts do
		if part:IsA("BasePart") then
			table.insert(zs, string.format("%.2f/%.2f", part.Position.Z, part.Position.Y))
		end
	end
	return string.format("%d|%.3f|%.3f|%s", #parts, low, high, table.concat(zs, ","))
end

if STEP == "grant" then
	local dev = ReplicatedStorage:WaitForChild("DevRemotes")
	dev.Dev_GrantItem:FireServer("%ITEM%", "gold")
	dev.Dev_GrantItem:FireServer("%ITEM%", "rainbow")
	return "ok"
end

if STEP == "names" then
	local gui = game:GetService("Players").LocalPlayer.PlayerGui
	local window = gui:FindFirstChild("Windows") and gui.Windows:FindFirstChild("Inventory")
	if window == nil or not window.Visible then
		return "closed"
	end
	local items = require(ReplicatedStorage.Shared.data.items)
	local name = items["%ITEM%"].name
	local lines = {}
	for _, label in window:GetDescendants() do
		if label:IsA("TextLabel") and label.Name == "Title" and string.find(label.Text, name, 1, true) then
			local gradient = label:FindFirstChild("VariantGradient")
			local turning = label:HasTag("RainbowCosmetic")
			table.insert(
				lines,
				string.format(
					"%s|gradient=%s|rainbow=%s|px=%d",
					label.Text,
					tostring(gradient ~= nil),
					tostring(turning),
					label.TextBounds.Y
				)
			)
		end
	end
	return table.concat(lines, "\n")
end

if STEP == "scroll" then
	-- The open hold scrolled so the gold row of %ITEM% is near the top.
	local gui = game:GetService("Players").LocalPlayer.PlayerGui
	local window = gui:FindFirstChild("Windows") and gui.Windows:FindFirstChild("Inventory")
	local frame = window and window:FindFirstChildWhichIsA("ScrollingFrame", true)
	if frame == nil then
		return "no list"
	end
	for _, label in frame:GetDescendants() do
		if label:IsA("TextLabel") and label.Name == "Title" and label:FindFirstChild("VariantGradient") ~= nil then
			local y = label.AbsolutePosition.Y - frame.AbsolutePosition.Y + frame.CanvasPosition.Y - 40
			frame.CanvasPosition = Vector2.new(0, math.max(0, y))
			return "ok"
		end
	end
	return "no gold row"
end

return "unknown step " .. STEP
