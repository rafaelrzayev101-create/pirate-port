-- Play check through Studio's MCP (execute_luau on the Client): do the
-- warehouse panel's lines still read when a sea's warehouse is full? From
-- commit F a resource holds up to Ships.capacity of the furthest sea (the
-- table config.warehouse.capacityBySea, 170 000 in seas 7-10); each sea's
-- line is set full at its own sea's capacity. The panel's labels are TextScaled, so a long line shrinks
-- instead of being cut: this clones the panel's own line, sets the text of
-- a full warehouse of every sea and reads the rendered text height. The
-- clones are removed again; nothing in the game changes.
--   python3 tools/play/run_warehouse_lines.py
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local config = require(Shared.data.config)
local Strings = require(Shared.data.strings)
local Ships = require(Shared.logic.Ships)

-- The font size TextScaled gives a line, found as TextScaled finds it: a
-- wrapped line would read as one tall line in TextBounds.Y (commit E). The
-- egg row's minimum text is 14 px.
local MIN_TEXT = 14
local TextService = game:GetService("TextService")
local function scaledSize(label: TextLabel): (number, number)
	local width, height = label.AbsoluteSize.X, label.AbsoluteSize.Y
	local size = 1
	for s = 100, 1, -1 do
		local bounds = TextService:GetTextSize(label.Text, s, label.Font, Vector2.new(width, 1e5))
		if bounds.Y <= height + 0.5 and bounds.X <= width + 0.5 then
			size = s
			break
		end
	end
	local bounds = TextService:GetTextSize(label.Text, size, label.Font, Vector2.new(width, 1e5))
	return size, math.max(1, math.floor(bounds.Y / size + 0.5))
end

local gui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
local function findSample()
	for _, object in gui:GetDescendants() do
		-- The panel's own line: a TextLabel in its "Lines" list (WarehousePanel).
		if
			object:IsA("TextLabel")
			and object.Parent ~= nil
			and object.Parent.Name == "Lines"
			and string.find(object.Text, " / %d+$")
			and object.TextScaled
		then
			return object
		end
	end
	return nil
end
-- The HUD builds the panel after the first State_Sync: wait up to 10 s.
local sample = findSample()
local deadline = os.clock() + 10
while sample == nil and os.clock() < deadline do
	task.wait(0.25)
	sample = findSample()
end
if sample == nil then
	return "FAIL: no warehouse line on screen (is the HUD up?)"
end

local screen = sample:FindFirstAncestorWhichIsA("ScreenGui") :: ScreenGui
local lines = {
	string.format(
		"Screen %dx%d. Warehouse line %dx%d px (TextScaled, font %s).",
		screen.AbsoluteSize.X,
		screen.AbsoluteSize.Y,
		sample.AbsoluteSize.X,
		sample.AbsoluteSize.Y,
		tostring(sample.Font)
	),
	"| Sea | Line | Font size, px | Lines | Fits | OK |",
	"| --- | --- | --- | --- | --- | --- |",
}
local failures = 0
local clones = {}
for seaId, sea in config.seas do
	local capacity = Ships.capacity(seaId, config)
	local name = Strings.resources[sea.resourceId] or sea.resourceId
	local clone = sample:Clone()
	clone.Name = "WarehouseLineProbe"
	clone.Text = string.format(Strings.voyage.warehouseLine, name, capacity, capacity)
	clone.Parent = sample.Parent
	table.insert(clones, { seaId = seaId, label = clone })
end
task.wait(0.2)
for _, entry in clones do
	local label = entry.label
	local height, count = scaledSize(label)
	local fits = label.TextBounds.X <= label.AbsoluteSize.X + 0.5 and label.TextFits
	local ok = fits and height >= MIN_TEXT and count == 1
	-- Seas 8-10 are closed at launch (stage 3 part 3): info only.
	local counted = entry.seaId <= 7
	if counted and not ok then
		failures += 1
	end
	table.insert(
		lines,
		string.format(
			"| %d | %s | %d | %d | %s | %s |",
			entry.seaId,
			label.Text,
			height,
			count,
			tostring(fits),
			if not counted then "info" elseif ok then "PASS" else "FAIL"
		)
	)
	label:Destroy()
end
table.insert(lines, string.format("Failed (seas 1-7): %d", failures))
return table.concat(lines, "\n")
