-- Play check through Studio's MCP (execute_luau on the Server): do the
-- boats at their docks cut into the dock's own parts? Read-only: bounding
-- boxes of every BasePart of each boat against every BasePart of its plot's
-- Dock model (plots are not rotated, so boxes from CFrame and Size are
-- exact for unrotated parts and a safe bound for rotated ones).
local plots = workspace:WaitForChild("Port"):WaitForChild("Plots")
local lines, overlaps = {}, 0

local function box(part)
	local cf, size = part.CFrame, part.Size
	-- World-axis extent of a rotated box.
	local r = cf - cf.Position
	local ex = math.abs(r.RightVector.X) * size.X + math.abs(r.UpVector.X) * size.Y + math.abs(r.LookVector.X) * size.Z
	local ey = math.abs(r.RightVector.Y) * size.X + math.abs(r.UpVector.Y) * size.Y + math.abs(r.LookVector.Y) * size.Z
	local ez = math.abs(r.RightVector.Z) * size.X + math.abs(r.UpVector.Z) * size.Y + math.abs(r.LookVector.Z) * size.Z
	local p = cf.Position
	return { min = p - Vector3.new(ex, ey, ez) / 2, max = p + Vector3.new(ex, ey, ez) / 2 }
end

local function intersects(a, b)
	return a.min.X < b.max.X
		and b.min.X < a.max.X
		and a.min.Y < b.max.Y
		and b.min.Y < a.max.Y
		and a.min.Z < b.max.Z
		and b.min.Z < a.max.Z
end

for _, plot in plots:GetChildren() do
	local owner = plot:GetAttribute("OwnerUserId")
	local dock = plot:FindFirstChild("Dock", true)
	local boats = plot:FindFirstChild("Boats", true)
	if owner and dock and boats then
		local dockParts = {}
		for _, d in dock:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 then
				table.insert(dockParts, d)
			end
		end
		for _, boat in boats:GetChildren() do
			for _, part in boat:GetDescendants() do
				if part:IsA("BasePart") and part.Transparency < 1 then
					local a = box(part)
					for _, d in dockParts do
						if intersects(a, box(d)) then
							overlaps += 1
							table.insert(
								lines,
								string.format(
									"OVERLAP %s.%s with Dock.%s (boat y %.2f..%.2f, dock y %.2f..%.2f)",
									boat.Name,
									part.Name,
									d.Name,
									a.min.Y,
									a.max.Y,
									box(d).min.Y,
									box(d).max.Y
								)
							)
						end
					end
				end
			end
			local hull = boat:FindFirstChild("Hull", true)
			if hull then
				local h = box(hull)
				table.insert(
					lines,
					string.format(
						"%s hull x %.1f..%.1f y %.2f..%.2f z %.1f..%.1f",
						boat.Name,
						h.min.X,
						h.max.X,
						h.min.Y,
						h.max.Y,
						h.min.Z,
						h.max.Z
					)
				)
			end
		end
		table.insert(
			lines,
			string.format(
				"plot of %s: %d visible dock parts, %d boats",
				tostring(owner),
				#dockParts,
				#boats:GetChildren()
			)
		)
	end
end
table.insert(lines, string.format("Overlaps: %d", overlaps))
return table.concat(lines, "\n")
