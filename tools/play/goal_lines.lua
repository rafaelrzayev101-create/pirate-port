-- Play check through Studio's MCP (execute_luau on the Client), stage 3
-- part 1 commit 3: do the longest rebuild goals still read on the goal bar?
-- Part 3 commit 1 adds the level goal after sea 7 ("Улучши скорость · …").
-- The bar's text is TextScaled, so a long line shrinks instead of being
-- cut. This clones the bar's own text and value labels, sizes them as the
-- bar lays them out (GoalBar: frame 0.5 of the screen width, 0.46 on a
-- touch screen; the text is the frame less 24 px, less 128 more with an
-- action button) for the Studio window sizes of the plan and the phone,
-- sets the longest texts and finds the font size as TextScaled does (the
-- largest whose wrapped text fits; a wrapped line would read as one tall
-- line in TextBounds.Y -- commit E). The clones are removed again; nothing
-- in the game changes.
--   python3 tools/play/run_goal_lines.py
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Strings = require(ReplicatedStorage:WaitForChild("Shared").data.strings)
local gui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")

local TextService = game:GetService("TextService")

local MIN_TEXT = 14

-- The size TextScaled gives the label's text, and its line count.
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
local bar = gui:FindFirstChild("GoalBar", true)
if bar == nil then
	return "FAIL: no goal bar"
end
local label = bar:FindFirstChild("Text") :: TextLabel
local value = bar:FindFirstChild("Value", true) :: TextLabel
if label == nil or value == nil then
	return "FAIL: goal bar without its Text or Value label"
end

-- The longest class name in its in-sentence form.
local longest = ""
for _, name in Strings.shipClassesLower do
	if utf8.len(name) > utf8.len(longest) then
		longest = name
	end
end
-- The longest "into" form ("во флагман") for the action goal.
local longestInto = ""
for _, text in Strings.shipClassesInto do
	if utf8.len(text) > utf8.len(longestInto) then
		longestInto = text
	end
end
local cases = {
	{ text = string.format(Strings.goals.save_for_rebuild_waiting, longest), action = false },
	{ text = string.format(Strings.goals.save_for_rebuild, longest), action = false },
	{ text = string.format(Strings.goals.rebuild, longestInto), action = true },
	{ text = string.format(Strings.goals.level_speed, longest), action = true },
	{ text = string.format(Strings.goals.level_speed, longest), action = false },
}
local widths = {
	{ name = "1437x561", frame = 0.5 * 1437 },
	{ name = "1272x383", frame = 0.5 * 1272 },
	{ name = "phone 667x375", frame = 0.46 * 667 },
}

local lines =
	{ "| Window | Text | Label width, px | Font size, px | Lines | OK |", "| --- | --- | --- | --- | --- | --- |" }
local failures = 0
local clones = {}
for _, window in widths do
	for _, case in cases do
		local width = math.floor(window.frame - 24 - (if case.action then 128 else 0))
		local clone = label:Clone()
		clone.Size = UDim2.fromOffset(width, 24)
		clone.Text = case.text
		clone.Parent = label.Parent
		table.insert(clones, { clone = clone, window = window.name, width = width })
	end
	-- The value line under the text: "1.2M / 20M" for the longest price.
	local valueClone = value:Clone()
	valueClone.Size = UDim2.fromOffset(math.floor(window.frame - 24), 18)
	valueClone.Text = "1.2M / 20M"
	valueClone.Parent = value.Parent
	table.insert(clones, { clone = valueClone, window = window.name, width = math.floor(window.frame - 24) })
end
task.wait(0.3)
for _, entry in clones do
	do
		local height, count = scaledSize(entry.clone)
		local ok = height >= MIN_TEXT and count == 1
		-- The phone width too (DECISIONS 2026-11-08: phone measurements
		-- through MCP); a width substitution, not the device emulator.
		if not ok then
			failures += 1
		end
		table.insert(
			lines,
			string.format(
				"| %s | %s | %d | %d | %d | %s |",
				entry.window,
				entry.clone.Text,
				entry.width,
				height,
				count,
				if ok then "PASS" else "FAIL"
			)
		)
	end
end
for _, entry in clones do
	entry.clone:Destroy()
end
table.insert(lines, "")
table.insert(lines, string.format("Failures: %d (the phone rows: a width substitution, not the emulator)", failures))
return table.concat(lines, "\n")
