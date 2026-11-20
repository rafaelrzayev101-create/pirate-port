-- Play check through Studio's MCP (execute_luau on the Client), stage 4
-- plan, part 10, L1 (docs/STYLE.md), by steps (run_look_check.py compares
-- with the sheet):
--   "light"  the sun's elevation and the Lighting, Atmosphere, Clouds,
--            water and terrain material values, "key=value" a line, and
--            Lighting's children;
--   "colors" every visible part of the port's placeholders (workspace.Port
--            without the boats and the foam): "hex count" a line, then
--            "off <hex> <path>" for a part outside %ALLOWED%;
--   "ground" rays down over the port (stage 4 plan, L1b): every hit a part
--            of Port in %ALLOWED% or Terrain's Sand, Grass, Ground or Water
--            ("off ..." otherwise, "other ..." for a hit outside Port); the
--            land's surface at y 0 +/- 0.5 ("high ..."); a plot's yard is
--            its planks, never terrain ("yard ..."); the sand strip (z 1-5)
--            sand at 0 +/- 0.5 over the water; Water at -2 under each foam
--            strip; counts on the first line;
--   "foam"   the foam parts: their count, z, and transparency over 2 s;
--   "grant"  Dev_GrantItem of %ITEM% normal, gold and rainbow and of
--            %SECRET% gold and rainbow (for the hold);
--   "names"  the open hold's rows of %ITEM% and %SECRET% (stage 4 plan, V2),
--            one a line: "text|gradient=|rainbow=|mark=none/gold/rainbow|
--            px=" -- the gold name has the gradient, the rainbow one turns,
--            the mark shows the variant without words;
--   "scroll" the open hold scrolled to the gold row (for the capture);
--   "windows" the open window %WINDOW% (Pets, Catalog): its painted names
--            ("Title", "Name") -- how many carry a gold or rainbow mark and
--            how many still have a variant word;
--   "reuse"  a card and its centred title as the egg card's (340 wide, the
--            title 48 in from each side), %ITEM% painted gold and then
--            normal by ItemView.paintVariant (two eggs in a row): the gold
--            mark sits just before the text and on the card, the normal one
--            has neither mark nor gradient.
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
	put("environmentDiffuseScale", Lighting.EnvironmentDiffuseScale)
	put("environmentSpecularScale", Lighting.EnvironmentSpecularScale)
	put("exposureCompensation", Lighting.ExposureCompensation)
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky ~= nil then
		put("sunAngularSize", sky.SunAngularSize)
	end
	local effectsOn = {}
	for _, effect in Lighting:GetChildren() do
		if effect:IsA("PostEffect") and effect.Enabled then
			table.insert(effectsOn, effect.ClassName)
		end
	end
	put("effectsOn", if #effectsOn == 0 then "none" else table.concat(effectsOn, ","))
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
	put("ground", hex(terrain:GetMaterialColor(Enum.Material.Ground)))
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

if STEP == "ground" then
	local allowed = {}
	for hexText in string.gmatch("%ALLOWED%", "[^,]+") do
		allowed[hexText:upper()] = true
	end
	local port = workspace:FindFirstChild("Port")
	if port == nil then
		return "no Port"
	end
	-- Boats are models (their sheet comes next), characters aren't the
	-- world, and an invisible part (the arrival spawn) shows nothing.
	local exclude = {}
	for _, item in port:GetDescendants() do
		if item.Name == "Boats" or (item:IsA("BasePart") and item.Transparency >= 1) then
			table.insert(exclude, item)
		end
	end
	for _, player in game:GetService("Players"):GetPlayers() do
		if player.Character ~= nil then
			table.insert(exclude, player.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	-- Rock and Slate: the backdrop's (K1) -- beyond this grid, allowed all the same.
	local TERRAIN = { Sand = true, Grass = true, Ground = true, Water = true, Rock = true, Slate = true }
	local counts, issues = {}, {}
	local function issue(text: string)
		if #issues < 30 then
			table.insert(issues, text)
		end
	end
	local function cast(x: number, z: number): RaycastResult?
		return workspace:Raycast(Vector3.new(x, 80, z), Vector3.new(0, -160, 0), params)
	end
	local function check(x: number, z: number, hit: RaycastResult?)
		if hit == nil then
			return
		end
		local where = string.format("%.0f %.2f y=%.2f", x, z, hit.Position.Y)
		if hit.Instance == workspace.Terrain then
			local name = hit.Material.Name
			counts[name] = (counts[name] or 0) + 1
			if not TERRAIN[name] then
				issue(`off terrain {name} at {where}`)
			elseif
				(name == "Grass" or name == "Ground")
				and z <= -1
				and z >= -100
				and math.abs(hit.Position.Y) > 0.5
			then
				issue(`high {name} at {where}`)
			end
		elseif hit.Instance:IsDescendantOf(port) then
			counts.parts = (counts.parts or 0) + 1
			local hexText = "#" .. (hit.Instance :: BasePart).Color:ToHex():upper()
			if not allowed[hexText] then
				issue(`off {hexText} {hit.Instance:GetFullName()} at {where}`)
			end
		else
			issue(`other {hit.Instance:GetFullName()} at {where}`)
		end
	end
	for x = -400, 400, 5 do
		for z = -120, 15, 5 do
			check(x, z, cast(x, z))
		end
	end
	-- The plots' yards: x = (i - 4.5) * 85, the yard 80 x 50 behind z = 0.
	local plots = port:FindFirstChild("Plots")
	local plotCount = if plots then #plots:GetChildren() else 0
	for index = 1, plotCount do
		local center = (index - (plotCount + 1) / 2) * 85
		for dx = -30, 30, 10 do
			for z = -45, -5, 10 do
				local hit = cast(center + dx, z)
				if hit ~= nil and hit.Instance == workspace.Terrain then
					issue(
						string.format(
							"yard %d: terrain %s at %.0f %d y=%.2f",
							index,
							hit.Material.Name,
							center + dx,
							z,
							hit.Position.Y
						)
					)
				end
			end
		end
	end
	-- The sand strip (its edge with the grass wanders by a voxel, so z 3-4)
	-- and the water under each foam strip's inner edge and middle, between
	-- the docks. The sand's slope (z 5-7, down to the water) has no height
	-- check of its own: the water at the foam's inner edge is what keeps the
	-- shore off the foam.
	local sand, foamWater = 0, 0
	for x = -400, 400, 5 do
		for _, z in { 3, 4 } do
			local hit = cast(x, z)
			if hit ~= nil and hit.Instance == workspace.Terrain then
				if hit.Material ~= Enum.Material.Sand or math.abs(hit.Position.Y) > 0.5 then
					issue(string.format("shore: %s at %d %d y=%.2f", hit.Material.Name, x, z, hit.Position.Y))
				else
					sand += 1
				end
			end
		end
		for _, foam in CollectionService:GetTagged("ShoreFoam") do
			for _, z in { foam.Position.Z - foam.Size.Z / 2 + 0.1, foam.Position.Z } do
				local hit = cast(x, z)
				if hit ~= nil and hit.Instance == workspace.Terrain then
					if hit.Material ~= Enum.Material.Water or math.abs(hit.Position.Y + 2) > 0.15 then
						issue(string.format("foam: %s at %d %.2f y=%.2f", hit.Material.Name, x, z, hit.Position.Y))
					else
						foamWater += 1
					end
				end
			end
		end
	end
	local parts = {}
	for name, count in counts do
		table.insert(parts, `{name}={count}`)
	end
	table.sort(parts)
	local lines = { `counts {table.concat(parts, ",")} sand={sand} foamWater={foamWater} plots={plotCount}` }
	for _, text in issues do
		table.insert(lines, text)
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
	for _, variant in { "normal", "gold", "rainbow" } do
		dev.Dev_GrantItem:FireServer("%ITEM%", variant)
	end
	dev.Dev_GrantItem:FireServer("%SECRET%", "gold")
	dev.Dev_GrantItem:FireServer("%SECRET%", "rainbow")
	return "ok"
end

if STEP == "names" then
	local gui = game:GetService("Players").LocalPlayer.PlayerGui
	local window = gui:FindFirstChild("Windows") and gui.Windows:FindFirstChild("Inventory")
	if window == nil or not window.Visible then
		return "closed"
	end
	local items = require(ReplicatedStorage.Shared.data.items)
	local lines = { `view {workspace.CurrentCamera.ViewportSize.X}x{workspace.CurrentCamera.ViewportSize.Y}` }
	for _, itemId in { "%ITEM%", "%SECRET%" } do
		local name = items[itemId].name
		for _, label in window:GetDescendants() do
			if label:IsA("TextLabel") and label.Name == "Title" and string.find(label.Text, name, 1, true) then
				local gradient = label:FindFirstChild("VariantGradient")
				local turning = label:HasTag("RainbowCosmetic")
				local mark = label:FindFirstChild("VariantMark")
				local kind = if mark == nil
					then "none"
					elseif mark:FindFirstChildOfClass("UIGradient") ~= nil then "gold"
					elseif mark:HasTag("RainbowCosmetic") then "rainbow"
					else "plain"
				table.insert(
					lines,
					string.format(
						"%s|%s|gradient=%s|rainbow=%s|mark=%s|px=%d|w=%d",
						itemId,
						label.Text,
						tostring(gradient ~= nil),
						tostring(turning),
						kind,
						label.TextBounds.Y,
						label.AbsoluteSize.X
					)
				)
			end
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

if STEP == "windows" then
	local gui = game:GetService("Players").LocalPlayer.PlayerGui
	local window = gui:FindFirstChild("Windows") and gui.Windows:FindFirstChild("%WINDOW%")
	if window == nil or not window.Visible then
		return "closed"
	end
	local rows, gold, rainbow, worded = 0, 0, 0, {}
	for _, label in window:GetDescendants() do
		if label:IsA("TextLabel") and (label.Name == "Title" or label.Name == "Name") then
			rows += 1
			local mark = label:FindFirstChild("VariantMark")
			if mark ~= nil and mark:FindFirstChildOfClass("UIGradient") ~= nil then
				gold += 1
			elseif mark ~= nil and mark:HasTag("RainbowCosmetic") then
				rainbow += 1
			end
			for _, word in { "версия", "золотая", "радужная" } do
				if string.find(label.Text, word, 1, true) and #worded < 5 then
					table.insert(worded, label.Text)
				end
			end
		end
	end
	return string.format("rows=%d gold=%d rainbow=%d words=%s", rows, gold, rainbow, table.concat(worded, " / "))
end

if STEP == "reuse" then
	local player = game:GetService("Players").LocalPlayer
	local ItemView = require(player.PlayerScripts.Client.UI.ItemView)
	local screen = Instance.new("ScreenGui")
	screen.Name = "LookCheckReuse"
	local card = Instance.new("Frame")
	card.Size = UDim2.fromOffset(340, 264)
	card.Position = UDim2.fromOffset(100, 100)
	card.Parent = screen
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -96, 0, 56)
	label.Position = UDim2.fromOffset(48, 70)
	label.TextScaled = true
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.Text = ItemView.name("%ITEM%")
	label.Parent = card
	screen.Parent = player.PlayerGui
	ItemView.paintVariant(label, "%ITEM%", "gold")
	task.wait(0.2)
	local mark = label:FindFirstChild("VariantMark") :: Frame?
	local textLeft = label.AbsolutePosition.X + (label.AbsoluteSize.X - label.TextBounds.X) / 2
	local goldLine = if mark == nil
		then "gold: no mark"
		else string.format(
			"gold: mark=%s gradient=%s markRight=%.1f textLeft=%.1f markLeft=%.1f cardLeft=%.1f",
			tostring(mark:FindFirstChildOfClass("UIGradient") ~= nil),
			tostring(label:FindFirstChild("VariantGradient") ~= nil),
			mark.AbsolutePosition.X + mark.AbsoluteSize.X,
			textLeft,
			mark.AbsolutePosition.X,
			card.AbsolutePosition.X
		)
	ItemView.paintVariant(label, "%ITEM%", "normal")
	local normalLine = string.format(
		"normal: mark=%s gradient=%s",
		tostring(label:FindFirstChild("VariantMark") ~= nil),
		tostring(label:FindFirstChild("VariantGradient") ~= nil)
	)
	screen:Destroy()
	return goldLine .. "\n" .. normalLine
end

return "unknown step " .. STEP
