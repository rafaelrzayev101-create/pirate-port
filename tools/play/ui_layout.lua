-- Play check through Studio's MCP (execute_luau on the Client): the toast
-- zone against everything that could cover it or be covered by it, and the
-- egg row's pity line against its buttons. Read-only: it measures
-- AbsolutePosition/AbsoluteSize (computed for hidden objects too).
--   python3 tools/mcp_call.py --wait-studio 20 -- tools/studio_mcp.sh --stdio \
--     ::: execute_luau '{"datamodel_type": "Client", "code": <this file>}'
local gui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
local lines, failures = {}, 0

local function rect(obj)
	local p, s = obj.AbsolutePosition, obj.AbsoluteSize
	return { x = p.X, y = p.Y, w = s.X, h = s.Y }
end
local function overlaps(a, b)
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end
local function name(obj)
	return (obj:GetFullName():gsub("^.-PlayerGui%.", ""))
end
local function check(label, ok, detail)
	if not ok then
		failures += 1
	end
	table.insert(lines, string.format("| %s | %s | %s |", label, detail, if ok then "PASS" else "FAIL"))
end

local overlay = gui:WaitForChild("Overlay")
local zoneFrame = overlay:FindFirstChild("ToastZone", true)
local zone = rect(zoneFrame)
local toast = rect(zoneFrame:FindFirstChild("Toast"))
-- The toast label is at most maxWidth wide, centred in the zone.
local screen = overlay.AbsoluteSize
table.insert(
	lines,
	string.format(
		"Screen %dx%d (safe area). Toast zone %d,%d %dx%d; toast %d..%d.",
		screen.X,
		screen.Y,
		zone.x,
		zone.y,
		zone.w,
		zone.h,
		toast.x,
		toast.x + toast.w
	)
)
table.insert(lines, "")
table.insert(lines, "| Check | Rect | OK |")
table.insert(lines, "| --- | --- | --- |")

local subjects = {}
for _, window in gui:WaitForChild("Windows"):GetChildren() do
	if window:IsA("Frame") then
		table.insert(subjects, window)
	end
end
for _, path in
	{
		"EggWindow.Content.Card",
		"EggWindow.Content.Card.NewBadge",
		"EggWindow.Content.Card.Equip",
		"EggWindow.Content.Card.Ok",
		"EggWindow.Content.Egg",
		"EggWindow.Content.Skip",
		"ChestArea.ChestReveal",
	}
do
	local obj = overlay
	for part in string.gmatch(path, "[^%.]+") do
		obj = obj and obj:FindFirstChild(part)
	end
	if obj then
		table.insert(subjects, obj)
	else
		check(path, false, "missing")
	end
end
local hud = gui:WaitForChild("Hud")
for _, path in { "Coins", "LeftColumn", "LeftColumn.Warehouse", "LeftColumn.Boosts", "Menu" } do
	local obj = hud
	for part in string.gmatch(path, "[^%.]+") do
		obj = obj and obj:FindFirstChild(part)
	end
	if obj then
		table.insert(subjects, obj)
	end
end
local dev = gui:FindFirstChild("DevPanel")
if dev then
	for _, child in dev:GetChildren() do
		table.insert(subjects, child)
	end
end
for _, popup in (overlay:FindFirstChild("Popups") or overlay):GetChildren() do
	if popup:IsA("TextLabel") then
		table.insert(subjects, popup)
	end
end
for _, obj in subjects do
	local r = rect(obj)
	-- The coin panel shares the row (left of the zone); everything else
	-- must stay out of the toast's own rectangle.
	check(name(obj) .. " clear of the toast", not overlaps(r, toast), string.format("%d,%d %dx%d", r.x, r.y, r.w, r.h))
end

-- Card buttons at least 44 px tall on screen (UIScale included).
local card = overlay:FindFirstChild("Card", true)
for _, buttonName in { "Equip", "Ok" } do
	local button = card and card:FindFirstChild(buttonName)
	if button then
		check(
			"card " .. buttonName .. " >= 44 px",
			button.AbsoluteSize.Y >= 44 - 1e-6,
			string.format("%.1f px", button.AbsoluteSize.Y)
		)
		local b = rect(button)
		check(
			"card " .. buttonName .. " on screen",
			b.y + b.h <= screen.Y + 1e-6,
			string.format("bottom %d of %d", b.y + b.h, screen.Y)
		)
	end
end

-- The egg row's pity line (only when the Eggs window was built).
local row = gui.Windows:FindFirstChild("BasicEgg", true)
if row then
	local pity = row:FindFirstChild("Pity")
	for _, buttonName in { "Odds", "Open" } do
		local button = row:FindFirstChild(buttonName)
		if pity and button then
			check("pity line clear of " .. buttonName, not overlaps(rect(pity), rect(button)), "")
		end
	end
	if pity then
		check(
			"pity line fits, >= 14 px",
			pity.TextFits and pity.TextBounds.Y >= 14,
			string.format("fits=%s text %d px", tostring(pity.TextFits), pity.TextBounds.Y)
		)
	end
end
table.insert(lines, "")
table.insert(lines, string.format("Failures: %d", failures))
return table.concat(lines, "\n")
