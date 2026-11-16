-- Play check through Studio's MCP (execute_luau on the Server), stage 3
-- commit 5.5: the forge building on the player's plot (from gate 5)
-- against everything else on the port's plots -- the tavern, the dock,
-- the ships at it, the conveyor, the warehouse, the shipyard, the
-- neighbour plots -- but the plot's floor it stands on; its prompt. A copy
-- of tavern_clearance.lua for the forge. Read-only.
--   python3 tools/play/run_forge_check.py
local plots = workspace:WaitForChild("Port"):WaitForChild("Plots")
local plot = nil
for _, candidate in plots:GetChildren() do
	if (candidate:GetAttribute("OwnerUserId") or 0) ~= 0 then
		plot = candidate
		break
	end
end
if plot == nil then
	return "FAIL: no owned plot"
end
local forge = plot:FindFirstChild("Forge")
if forge == nil then
	return "FAIL: no Forge on the owned plot"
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

local lines, failures = { "| Check | Detail | OK |", "| --- | --- | --- |" }, 0
local function check(label, ok, detail)
	if not ok then
		failures += 1
	end
	table.insert(lines, string.format("| %s | %s | %s |", label, detail, if ok then "PASS" else "FAIL"))
end

local others = {}
for _, part in plots:GetDescendants() do
	if
		part:IsA("BasePart")
		and part.Transparency < 1
		and not part:IsDescendantOf(forge)
		and part.Name ~= "Ground"
		and part.Name ~= "Water"
	then
		table.insert(others, part)
	end
end
local hits = {}
local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
for _, part in forge:GetDescendants() do
	if part:IsA("BasePart") then
		local pb = box(part)
		lo, hi = lo:Min(pb.min), hi:Max(pb.max)
		for _, other in others do
			if intersects(pb, box(other)) then
				table.insert(hits, `{part.Name} x {other:GetFullName():gsub("^Workspace%.Port%.Plots%.", "")}`)
			end
		end
	end
end
-- The plot's origin: its floor is centred 25 studs behind it (PortBuilder).
local origin = (plot:FindFirstChild("Ground") :: BasePart).Position + Vector3.new(0, 0, 25)
check(
	`the forge against {#others} parts on the plots`,
	#hits == 0,
	string.format(
		"x %.1f..%.1f, z %.1f..%.1f from the plot's origin; %s",
		lo.X - origin.X,
		hi.X - origin.X,
		lo.Z - origin.Z,
		hi.Z - origin.Z,
		if #hits == 0 then "no overlaps" else table.concat(hits, "; ", 1, math.min(#hits, 6))
	)
)
-- The ships' way to sea: from the docks (x -11 and 11) straight to +z.
local dock1 = plot:FindFirstChild("Dock1", true) :: BasePart
check(
	"behind the docks, off the ships' way to sea",
	hi.Z < dock1.Position.Z - 10,
	string.format("forge z up to %.1f, dock 1 at z %.1f", hi.Z, dock1.Position.Z)
)
local prompt = forge:FindFirstChild("ForgePrompt", true) :: ProximityPrompt?
check(
	"the «Кузница» prompt on the anvil",
	prompt ~= nil
		and prompt.Parent.Name == "Anvil"
		and prompt:GetAttribute("OpensForge") == true
		and prompt.ObjectText == "Кузница"
		and prompt.ActionText == "Войти",
	if prompt then `{prompt.ObjectText} / {prompt.ActionText} on {prompt.Parent.Name}` else "missing"
)
table.insert(lines, "")
table.insert(lines, string.format("Failures: %d", failures))
return table.concat(lines, "\n")
