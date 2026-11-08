-- Play check through Studio's MCP (execute_luau on the Client): do the
-- warehouse panel's lines still read when a sea's warehouse is full? From
-- stage 3 part 1 a resource holds up to Ships.capacity, three voyages of
-- the sea's class with its k (635 in sea 3, 16 556 in sea 6, 30 996 in sea 7). The panel's labels are TextScaled, so a long line shrinks
-- instead of being cut: this clones the panel's own line, sets the text of
-- a full warehouse of every sea and reads the rendered text height. The
-- clones are removed again; nothing in the game changes.
--   python3 tools/play/run_warehouse_lines.py
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local config = require(Shared.data.config)
local Strings = require(Shared.data.strings)
local Ships = require(Shared.logic.Ships)

-- px of rendered line height (TextBounds.Y, a little above the font size
-- for FredokaOne); the egg row's minimum text is 14 px.
local MIN_TEXT = 14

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
	"| Sea | Line | Line height, px | Fits | OK |",
	"| --- | --- | --- | --- | --- |",
}
local failures = 0
local clones = {}
for seaId, sea in config.seas do
	local capacity = Ships.capacity(sea.resourceId, config)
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
	local height = label.TextBounds.Y
	local fits = label.TextBounds.X <= label.AbsoluteSize.X + 0.5 and label.TextFits
	local ok = fits and height >= MIN_TEXT
	-- Seas 8-10 are closed at launch (stage 3 part 3): info only.
	local counted = entry.seaId <= 7
	if counted and not ok then
		failures += 1
	end
	table.insert(
		lines,
		string.format(
			"| %d | %s | %.0f | %s | %s |",
			entry.seaId,
			label.Text,
			height,
			tostring(fits),
			if not counted then "info" elseif ok then "PASS" else "FAIL"
		)
	)
	label:Destroy()
end
table.insert(lines, string.format("Failed (seas 1-7): %d", failures))
return table.concat(lines, "\n")
