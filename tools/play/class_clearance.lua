-- Play check through Studio's MCP (execute_luau on the Server), stage 3
-- part 1 commit 3: the placeholder ship of every class at both docks of the
-- player's plot (BoatBuilder.placeholder) against everything else on the
-- port's plots -- the dock and its arms, the conveyor, the warehouse, the
-- shipyard, the neighbour plots -- and against the ship at the other dock.
-- The ships the plot already shows are left out. The test models are
-- built in a folder of their own and removed again; nothing else changes.
--   python3 tools/play/run_class_clearance.py
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local config = require(ReplicatedStorage:WaitForChild("Shared").data.config)
local BoatBuilder = require(ServerScriptService.Server.World.BoatBuilder) :: any

local plots = workspace:WaitForChild("Port"):WaitForChild("Plots")
local plot = nil
for _, candidate in plots:GetChildren() do
	if candidate:GetAttribute("OwnerUserId") then
		plot = candidate
		break
	end
end
if plot == nil then
	return "FAIL: no owned plot"
end

local function box(part: BasePart)
	local cf, size = part.CFrame, part.Size
	local r = cf - cf.Position
	local ex = math.abs(r.RightVector.X) * size.X + math.abs(r.UpVector.X) * size.Y + math.abs(r.LookVector.X) * size.Z
	local ey = math.abs(r.RightVector.Y) * size.X + math.abs(r.UpVector.Y) * size.Y + math.abs(r.LookVector.Y) * size.Z
	local ez = math.abs(r.RightVector.Z) * size.X + math.abs(r.UpVector.Z) * size.Y + math.abs(r.LookVector.Z) * size.Z
	local p = cf.Position
	return { min = p - Vector3.new(ex, ey, ez) / 2, max = p + Vector3.new(ex, ey, ez) / 2 }
end
local function intersects(a, b): boolean
	return a.min.X < b.max.X
		and b.min.X < a.max.X
		and a.min.Y < b.max.Y
		and b.min.Y < a.max.Y
		and a.min.Z < b.max.Z
		and b.min.Z < a.max.Z
end

local ownBoats = plot:FindFirstChild("Boats", true)
local dock1 = plot:FindFirstChild("Dock1", true) :: BasePart
local dock2 = plot:FindFirstChild("Dock2", true) :: BasePart
-- Everything visible on the plots but the ships: water and ground are not
-- on the plots' models (the plot base is a floor under the land, z < 0).
local others = {}
for _, part in plots:GetDescendants() do
	if
		part:IsA("BasePart")
		and part.Transparency < 1
		and not (ownBoats ~= nil and part:IsDescendantOf(ownBoats))
		and part.Name ~= "Water"
	then
		local isBoat = false
		local node = part.Parent
		while node ~= nil and node ~= plots do
			if node.Name == "Boats" then
				isBoat = true
				break
			end
			node = node.Parent
		end
		if not isBoat then
			table.insert(others, part)
		end
	end
end

local folder = Instance.new("Folder")
folder.Name = "ClassClearanceTest"
folder.Parent = workspace
local lines = { "| Class | Hull (dock 1) | Overlaps | OK |", "| --- | --- | --- | --- |" }
local failures = 0
local ids = {}
for classId, def in config.shipClasses do
	if not def.future then
		table.insert(ids, classId)
	end
end
table.sort(ids, function(a, b)
	return config.shipClasses[a].seaId < config.shipClasses[b].seaId
end)
for _, classId in ids do
	local a = BoatBuilder.placeholder("test_1", dock1.CFrame, classId)
	local b = BoatBuilder.placeholder("test_2", dock2.CFrame, classId)
	a.Parent, b.Parent = folder, folder
	local hits = {}
	for _, pair in { { a, b }, { b, a } } do
		local ship, other = pair[1], pair[2]
		for _, part in ship:GetDescendants() do
			if part:IsA("BasePart") then
				local pb = box(part)
				for _, o in others do
					if intersects(pb, box(o)) then
						table.insert(
							hits,
							`{ship.Name}.{part.Name} x {o:GetFullName():gsub("^Workspace%.Port%.Plots%.", "")}`
						)
					end
				end
				for _, o in other:GetDescendants() do
					if o:IsA("BasePart") and intersects(pb, box(o)) then
						table.insert(hits, `{ship.Name}.{part.Name} x {other.Name}.{o.Name}`)
					end
				end
			end
		end
	end
	local h = box(a.PrimaryPart)
	local ok = #hits == 0
	if not ok then
		failures += 1
	end
	table.insert(
		lines,
		string.format(
			"| %s | x %.1f..%.1f, z %.1f..%.1f | %s | %s |",
			classId,
			h.min.X,
			h.max.X,
			h.min.Z,
			h.max.Z,
			if ok then "none" else table.concat(hits, "; ", 1, math.min(#hits, 6)),
			if ok then "PASS" else "FAIL"
		)
	)
	a:Destroy()
	b:Destroy()
end
folder:Destroy()
table.insert(lines, "")
table.insert(lines, string.format("Checked against %d parts on the plots. Failures: %d", #others, failures))
return table.concat(lines, "\n")
