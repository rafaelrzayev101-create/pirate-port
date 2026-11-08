-- Play check through Studio's MCP (execute_luau on the Server), stage 3
-- part 3 commit 1: the closed gate past the launch's last sea against the
-- ships. A ship on a voyage sails from its dock straight out to its plot's
-- SeaExit and waits there (VoyageView), facing out and, on the way back,
-- turned round. Every class (its hand-made model or the placeholder,
-- BoatBuilder.build) is put at every dock's SeaExit in both poses, and its
-- lane from the dock is swept; none may touch the gate. Also reads the
-- sign. The test models are built in a folder of their own and removed
-- again; nothing else changes.
--   python3 tools/play/run_gate_clearance.py
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local config = require(ReplicatedStorage:WaitForChild("Shared").data.config)
local BoatBuilder = require(ServerScriptService.Server.World.BoatBuilder) :: any

local port = workspace:WaitForChild("Port")
local gate = port:FindFirstChild("ClosedGate")
if gate == nil then
	return "FAIL: no ClosedGate in the port"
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
local function union(parts: { BasePart })
	local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, part in parts do
		local b = box(part)
		lo, hi = lo:Min(b.min), hi:Max(b.max)
	end
	return { min = lo, max = hi }
end
local function intersects(a, b): boolean
	return a.min.X < b.max.X
		and b.min.X < a.max.X
		and a.min.Y < b.max.Y
		and b.min.Y < a.max.Y
		and a.min.Z < b.max.Z
		and b.min.Z < a.max.Z
end
local function partsOf(model: Instance): { BasePart }
	local list = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			table.insert(list, part)
		end
	end
	return list
end

local gateParts = partsOf(gate)
local gateBox = union(gateParts)

local ids = {}
for classId, def in config.shipClasses do
	if not def.future then
		table.insert(ids, classId)
	end
end
table.sort(ids, function(a, b)
	return config.shipClasses[a].seaId < config.shipClasses[b].seaId
end)

local folder = Instance.new("Folder")
folder.Name = "GateClearanceTest"
folder.Parent = workspace
local hits, checked, furthest = {}, 0, -math.huge
for _, plot in port.Plots:GetChildren() do
	local exit = plot:FindFirstChild("SeaExit", true) :: BasePart?
	for _, dockName in { "Dock1", "Dock2" } do
		local dock = plot:FindFirstChild(dockName, true) :: BasePart?
		if dock ~= nil and exit ~= nil then
			local dockCf = dock.CFrame
			local out = CFrame.new(dockCf.X, dockCf.Y, exit.Position.Z) * dockCf.Rotation
			for _, classId in ids do
				for _, pose in { out, out * CFrame.Angles(0, math.pi, 0) } do
					local ship = BoatBuilder.build("gate_test", pose, classId)
					ship.Parent = folder
					local shipBox = union(partsOf(ship))
					local atDock = BoatBuilder.build("gate_test_dock", dockCf, classId)
					atDock.Parent = folder
					local dockBox = union(partsOf(atDock))
					local lane = { min = shipBox.min:Min(dockBox.min), max = shipBox.max:Max(dockBox.max) }
					furthest = math.max(furthest, shipBox.max.Z)
					checked += 1
					if intersects(lane, gateBox) then
						for _, part in partsOf(ship) do
							for _, gatePart in gateParts do
								if intersects(box(part), box(gatePart)) then
									table.insert(hits, `{plot.Name}.{dockName} {classId}.{part.Name} x {gatePart.Name}`)
								end
							end
						end
						if #hits == 0 then
							table.insert(hits, `{plot.Name}.{dockName} {classId}: the lane's box reaches the gate`)
						end
					end
					ship:Destroy()
					atDock:Destroy()
				end
			end
		end
	end
end
folder:Destroy()

local sign = gate:FindFirstChild("Sign")
local label = sign and sign:FindFirstChildWhichIsA("TextLabel", true)
local lines = {
	string.format(
		"Gate: x %.1f..%.1f, y %.1f..%.1f, z %.1f..%.1f; sea %s",
		gateBox.min.X,
		gateBox.max.X,
		gateBox.min.Y,
		gateBox.max.Y,
		gateBox.min.Z,
		gateBox.max.Z,
		tostring(gate:GetAttribute("SeaId"))
	),
	string.format(
		"Ships checked: %d (classes x docks x 2 poses); the furthest hull at SeaExit reaches z %.1f, %.1f studs short of the gate",
		checked,
		furthest,
		gateBox.min.Z - furthest
	),
	"Sign: " .. (if label then string.gsub(label.Text, "\n", " / ") else "none"),
	if #hits == 0 then "Overlaps: none" else "Overlaps: " .. table.concat(hits, "; ", 1, math.min(#hits, 8)),
	if #hits == 0 and label ~= nil then "PASS" else "FAIL",
}
return table.concat(lines, "\n")
