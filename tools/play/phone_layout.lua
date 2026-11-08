-- Play check through Studio's MCP (execute_luau on the Client), meant for
-- the 667x375 device emulator (stage 2 plan, «Проверки в Play», пункт В;
-- SPEC_ENGAGEMENT §6.6): what ui_layout.lua does not measure. Read-only:
-- AbsolutePosition/AbsoluteSize are computed for hidden objects too.
--   * every button of the game's UI is at least 44x44 on screen;
--   * text is at least 14 px (TextSize, or the rendered line for TextScaled);
--   * the find card and the chest card fit the screen;
--   * the menu column is above the jump button and does not cover it;
--   * the "Верфь" window does not cover the goal bar;
--   * the Studio panel is folded into its "Dev" button, clear of the coins;
--   * popup numbers live on the HUD layer, under the windows.
--   python3 tools/play/run_phone_layout.py
local UIS = game:GetService("UserInputService")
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

local hud = gui:WaitForChild("Hud")
local windows = gui:WaitForChild("Windows")
local overlay = gui:WaitForChild("Overlay")
local screen = hud.AbsoluteSize
table.insert(
	lines,
	string.format("Screen %dx%d (safe area), touch %s.", screen.X, screen.Y, tostring(UIS.TouchEnabled))
)
table.insert(lines, "")
table.insert(lines, "| Check | Detail | OK |")
table.insert(lines, "| --- | --- | --- |")
-- Without the emulator this would pass on a PC window and be called a phone.
check(
	"phone emulator on (touch, at most 700x400)",
	UIS.TouchEnabled and screen.X <= 700 and screen.Y <= 400,
	string.format("touch %s, %dx%d", tostring(UIS.TouchEnabled), screen.X, screen.Y)
)

-- Shown in a hidden branch? TextBounds of TextScaled text is only current
-- for what is on screen.
local function shown(obj): boolean
	local node = obj
	while node ~= nil and not node:IsA("LayerCollector") do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		end
		node = node.Parent
	end
	return node ~= nil and (node :: any).Enabled ~= false
end

-- Buttons and text of the game's own UI (not Roblox's TouchGui, not the
-- Studio-only panel).
local small, tiny = {}, {}
local buttons, texts = 0, 0
for _, root in { hud, windows, overlay } do
	for _, obj in root:GetDescendants() do
		if obj:IsA("GuiButton") then
			buttons += 1
			local s = obj.AbsoluteSize
			if s.X < 44 - 1e-6 or s.Y < 44 - 1e-6 then
				table.insert(small, string.format("%s %dx%d", name(obj), s.X, s.Y))
			end
		end
		if
			(obj:IsA("TextLabel") or obj:IsA("TextButton"))
			and obj.Text ~= ""
			and (not obj.TextScaled or shown(obj))
		then
			texts += 1
			local size = if obj.TextScaled then obj.TextBounds.Y else obj.TextSize
			if size < 14 - 1e-6 then
				table.insert(tiny, string.format("%s %.0f px «%s»", name(obj), size, string.sub(obj.Text, 1, 24)))
			end
		end
	end
end
check(`buttons >= 44x44 ({buttons})`, #small == 0, if #small == 0 then "all" else table.concat(small, "; "))
check(`text >= 14 px ({texts} labels)`, #tiny == 0, if #tiny == 0 then "all" else table.concat(tiny, "; "))

-- Cards fit the screen (UIScale is in AbsoluteSize).
for _, path in { "EggWindow.Content.Card", "ChestArea.ChestReveal" } do
	local obj = overlay
	for part in string.gmatch(path, "[^%.]+") do
		obj = obj and obj:FindFirstChild(part)
	end
	if obj then
		local r = rect(obj)
		check(
			path .. " fits the screen",
			r.x >= -1e-6 and r.y >= -1e-6 and r.x + r.w <= screen.X + 1e-6 and r.y + r.h <= screen.Y + 1e-6,
			string.format("%d,%d %dx%d", r.x, r.y, r.w, r.h)
		)
	else
		check(path, false, "missing")
	end
end

-- The menu column against Roblox's jump button. The two live in different
-- ScreenGuis (Hud on the safe-area insets, Roblox's TouchGui): their rects
-- are compared only when both ScreenGuis cover the same area, else FAIL.
local menu = hud:FindFirstChild("Menu")
local touchGui = gui:FindFirstChild("TouchGui") :: ScreenGui?
local jump = touchGui and touchGui:FindFirstChild("JumpButton", true)
if menu and touchGui and jump then
	local m, j = rect(menu), rect(jump)
	local sameSpace = touchGui.AbsoluteSize == hud.AbsoluteSize and touchGui.AbsolutePosition == hud.AbsolutePosition
	check(
		"Hud and TouchGui in one coordinate space",
		sameSpace,
		string.format(
			"Hud %d,%d %dx%d (%s); TouchGui %d,%d %dx%d (%s); jump visible %s",
			hud.AbsolutePosition.X,
			hud.AbsolutePosition.Y,
			hud.AbsoluteSize.X,
			hud.AbsoluteSize.Y,
			tostring(hud.ScreenInsets),
			touchGui.AbsolutePosition.X,
			touchGui.AbsolutePosition.Y,
			touchGui.AbsoluteSize.X,
			touchGui.AbsoluteSize.Y,
			tostring(touchGui.ScreenInsets),
			tostring((jump :: GuiObject).Visible)
		)
	)
	if sameSpace then
		check(
			"menu column clear of the jump button",
			not overlaps(m, j),
			string.format("menu %d,%d %dx%d; jump %d,%d %dx%d", m.x, m.y, m.w, m.h, j.x, j.y, j.w, j.h)
		)
		check(
			"menu column above the jump button",
			m.y + m.h <= j.y + 1e-6,
			string.format("menu bottom %d, jump top %d", m.y + m.h, j.y)
		)
	end
else
	check("menu and jump button", false, string.format("menu %s, jump %s", tostring(menu), tostring(jump)))
end

-- The shipyard window against the goal bar.
local shipyard = windows:FindFirstChild("Shipyard")
local goal = hud:FindFirstChild("GoalBar", true)
if shipyard and goal then
	local s, g = rect(shipyard), rect(goal)
	check(
		"Верфь clear of the goal bar",
		not overlaps(s, g),
		string.format("window %d,%d %dx%d; goal %d,%d %dx%d", s.x, s.y, s.w, s.h, g.x, g.y, g.w, g.h)
	)
else
	check("Верфь and goal bar", false, string.format("window %s, goal %s", tostring(shipyard), tostring(goal)))
end

-- The egg row's "Открыть" is on screen inside the list, or the list scrolls.
local eggs = windows:FindFirstChild("Eggs")
local row = eggs and eggs:FindFirstChild("BasicEgg", true)
local open = row and row:FindFirstChild("Open")
local pity = row and row:FindFirstChild("Pity")
local list = eggs and eggs:FindFirstChild("Content")
if open and pity and list then
	local o, p, l = rect(open), rect(pity), rect(list)
	local function within(r)
		return r.y >= l.y - 1e-6 and r.y + r.h <= l.y + l.h + 1e-6
	end
	local scrolls = list:IsA("ScrollingFrame") and list.AbsoluteCanvasSize.Y > list.AbsoluteWindowSize.Y + 1e-6
	check(
		"egg row's Открыть and pity line inside the list, or the list scrolls",
		(within(o) and within(p)) or scrolls,
		string.format(
			"Открыть y %d..%d, pity y %d..%d, list y %d..%d, scrolls %s",
			o.y,
			o.y + o.h,
			p.y,
			p.y + p.h,
			l.y,
			l.y + l.h,
			tostring(scrolls)
		)
	)
else
	-- EggPanel builds its rows when the window first opens.
	check("egg row (built when «Яйца» first opens)", false, "missing")
end

-- The Studio panel: folded into "Dev" on a small screen, clear of the coins.
local dev = gui:FindFirstChild("DevPanel")
if dev then
	local toggle = dev:FindFirstChild("DevToggle", true)
	local column = dev:FindFirstChild("Column", true)
	local coins = hud:FindFirstChild("Coins")
	check(
		"Studio panel folded",
		toggle ~= nil and toggle.Visible and column ~= nil and not column.Visible,
		string.format(
			"toggle %s, column visible %s",
			tostring(toggle and toggle.Visible),
			tostring(column and column.Visible)
		)
	)
	if toggle and coins then
		check("Dev button clear of the coins", not overlaps(rect(toggle), rect(coins)), "")
	end
end

-- Popup numbers: on the HUD layer, under the windows.
local popups = hud:FindFirstChild("Popups", true)
check(
	"popup numbers under the windows",
	popups ~= nil and hud.DisplayOrder < windows.DisplayOrder,
	string.format(
		"popups in %s, HUD %d < windows %d",
		if popups then "Hud" else "?",
		hud.DisplayOrder,
		windows.DisplayOrder
	)
)

table.insert(lines, "")
table.insert(lines, string.format("Failures: %d", failures))
return table.concat(lines, "\n")
