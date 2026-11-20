-- Play check through Studio's MCP (execute_luau on the Server), stage 4
-- plan, K1: the backdrop (src/server/World/Backdrop.luau) against what it
-- must keep clear. Rays down against Terrain only:
--   - the boats' lanes: from each plot's two docks (x = plot +/- 11, a hull
--     4 wide, 2 to spare each side) straight out to SeaExit and past the
--     closed gate (z 8 .. 330) -- nothing over the water but water;
--   - the regatta pier's water (x 362 .. 378, z 8 .. 50);
--   - the town's flat land: x -440 .. 440, z -170 .. -10, the land at
--     y 0 +/- 1, grass, ground or sand;
--   - the routes of docs/WORLD_SLOTS.md from the Spawn of plots 1 and 8
--     (back to the lane z = -55, along it, on to each building): flat land
--     the whole way, no rock, no water.
-- Prints one line a failed sample (at most 20) and a summary. Changes
-- nothing.
--   python3 tools/play/run_backdrop_clearance.py
local WATER_LEVEL = -2
local LANE_Z = -55
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { workspace.Terrain }
params.IgnoreWater = true

local issues, samples = {}, 0
local function issue(text: string)
	if #issues < 20 then
		table.insert(issues, text)
	end
end
local function down(x: number, z: number): RaycastResult?
	samples += 1
	return workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -500, 0), params)
end

-- Open water: no terrain over the sea floor near the surface.
local function water(x: number, z: number, what: string)
	local hit = down(x, z)
	if hit ~= nil and hit.Position.Y > WATER_LEVEL - 3 then
		issue(string.format("%s: %s at %.0f, %.0f (y %.1f)", what, hit.Material.Name, x, z, hit.Position.Y))
	end
end

-- Flat land at y 0 +/- 1.
local FLAT = { Grass = true, Ground = true, Sand = true }
local function flat(x: number, z: number, what: string)
	local hit = down(x, z)
	if hit == nil then
		issue(string.format("%s: no land at %.0f, %.0f", what, x, z))
	elseif not FLAT[hit.Material.Name] or math.abs(hit.Position.Y) > 1 then
		issue(string.format("%s: %s at %.0f, %.0f (y %.1f)", what, hit.Material.Name, x, z, hit.Position.Y))
	end
end

-- 1. The boats' lanes, 8 plots of 85, two docks each.
for index = 1, 8 do
	local plotX = (index - 4.5) * 85
	for _, dockX in { plotX - 11, plotX + 11 } do
		for dx = -4, 4, 2 do
			for z = 8, 330, 4 do
				water(dockX + dx, z, `lane of plot {index}`)
			end
		end
	end
end

-- 2. The regatta pier's water.
for x = 362, 378, 4 do
	for z = 8, 50, 4 do
		water(x, z, "regatta pier")
	end
end

-- 3. The town's flat land.
for x = -440, 440, 20 do
	for z = -170, -10, 10 do
		flat(x, z, "town land")
	end
end

-- 4. The routes from the Spawn of plots 1 and 8 to each building.
local BUILDINGS = {
	Treasury = Vector2.new(0, -125),
	Market = Vector2.new(-55, -95),
	Tavern = Vector2.new(55, -90),
	Forge = Vector2.new(80, -125),
	RegattaPier = Vector2.new(370, -4),
}
local function leg(from: Vector2, to: Vector2, what: string)
	local length = (to - from).Magnitude
	local steps = math.max(1, math.ceil(length / 4))
	for step = 0, steps do
		local p = from:Lerp(to, step / steps)
		flat(p.X, p.Y, what)
	end
	return length
end
local longest = 0
for _, plot in { 1, 8 } do
	local spawnX = (plot - 4.5) * 85 + 10
	for name, at in BUILDINGS do
		local what = `route plot {plot} -> {name}`
		local a = Vector2.new(spawnX + 4, LANE_Z)
		local b = Vector2.new(at.X, LANE_Z)
		local length = leg(Vector2.new(spawnX, -10), a, what) + leg(a, b, what) + leg(b, at, what)
		longest = math.max(longest, length)
	end
end

local lines = {}
for _, text in issues do
	table.insert(lines, text)
end
table.insert(
	lines,
	string.format(
		"%s: %d samples, %d issues; the longest route %.0f studs (%.0f s at 16 studs/s)",
		if #issues == 0 then "PASS" else "FAIL",
		samples,
		#issues,
		longest,
		longest / 16
	)
)
return table.concat(lines, "\n")
