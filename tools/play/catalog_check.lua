--# selene: allow(global_usage) -- `shared` carries the check between MCP calls
-- Play check through Studio's MCP (execute_luau on the Client), stage 3
-- commit G, by steps (the runner run_catalog_check.py presses the buttons):
--   "start"   keeps the synced profile in shared.ppBook;
--   "menu"    four menu buttons -- «Верфь», «Яйца», «Инвентарь»,
--             «Каталог» -- none hidden, inside the safe area, none over
--             another or the jump button, each 44 x 44 or more;
--   "window"  the book: its tab, every text at 14 px, the tabs 44 x 44;
--             with %ITEM% (granted new) its row «NEW» on tab %SEA%;
--   "seen"    the row's NEW key cleared on the server (Catalog_Seen);
--   "again"   the book reopened: no «NEW» on the row;
--   "goal"    the goal bar's text and action;
--   "price"   the cheapest level's price of the furthest class;
--   "marks"   the book's rows found and NEW keys (after a reset).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared.logic.Catalog)
local Onboarding = require(Shared.logic.Onboarding)
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local player = game:GetService("Players").LocalPlayer
local ItemView = require(player:WaitForChild("PlayerScripts"):FindFirstChild("ItemView", true)) :: any
local gui = player:WaitForChild("PlayerGui")
local STEP = "%STEP%"
local ITEM = "%ITEM%"
local SEA = tonumber("%SEA%") or 1

local lines, failures = { "| Check | Detail | OK |", "| --- | --- | --- |" }, 0
local function check(label, ok, detail)
	if not ok then
		failures += 1
	end
	table.insert(lines, string.format("| %s | %s | %s |", label, detail, if ok then "PASS" else "FAIL"))
end
local function finish()
	table.insert(lines, "")
	table.insert(lines, string.format("Failures: %d", failures))
	return table.concat(lines, "\n")
end
local function rect(obj: GuiObject)
	return { x = obj.AbsolutePosition.X, y = obj.AbsolutePosition.Y, w = obj.AbsoluteSize.X, h = obj.AbsoluteSize.Y }
end
local function overlap(a, b): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end
local function fitsAt14(label: any): boolean
	local probe = label:Clone()
	for _, child in probe:GetChildren() do
		child:Destroy()
	end
	probe.TextScaled = false
	probe.TextWrapped = true
	probe.TextSize = 14
	probe.Parent = label.Parent
	task.wait()
	local fits = probe.TextFits
	probe:Destroy()
	return fits
end

if STEP == "start" then
	if shared.ppBook and shared.ppBook.connection then
		shared.ppBook.connection:Disconnect()
	end
	local pp = { data = nil }
	shared.ppBook = pp
	pp.connection = ReplicatedStorage.Remotes.State_Sync.OnClientEvent:Connect(function(payload)
		if payload.full or pp.data == nil then
			pp.data = {}
		end
		for key, value in payload.changed do
			pp.data[key] = value
		end
	end)
	ReplicatedStorage.DevRemotes.Dev_Resync:FireServer()
	return "started"
end

local pp = shared.ppBook
local data = pp and pp.data
if data == nil then
	return "FAIL: no synced profile"
end

if STEP == "menu" then
	local menu = gui.Hud.Menu
	local buttons, names = {}, {}
	for _, child in menu:GetChildren() do
		if child:IsA("GuiButton") then
			table.insert(buttons, child)
		end
	end
	table.sort(buttons, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	local hits, small, outside, hidden = {}, {}, {}, {}
	local jump = gui:FindFirstChild("TouchGui") and gui.TouchGui:FindFirstChild("JumpButton", true) :: GuiObject?
	for i, a in buttons do
		table.insert(names, a.Name)
		local ra = rect(a)
		if not a.Visible then
			table.insert(hidden, a.Name)
		end
		if ra.w < 44 or ra.h < 44 then
			table.insert(small, a.Name)
		end
		for j = i + 1, #buttons do
			if overlap(ra, rect(buttons[j])) then
				table.insert(hits, `{a.Name} x {buttons[j].Name}`)
			end
		end
		if jump ~= nil and jump.Visible and overlap(ra, rect(jump)) then
			table.insert(hits, `{a.Name} x the jump button`)
		end
		if ra.y < 0 or ra.y + ra.h > gui.Hud.AbsoluteSize.Y then
			table.insert(outside, `{a.Name} y {ra.y}`)
		end
	end
	check(
		"the menu: «Верфь», «Яйца», «Инвентарь», «Каталог»",
		table.concat(names, ",") == "Shipyard,Eggs,Inventory,Catalog" and #hidden == 0,
		table.concat(names, ", ") .. (if #hidden > 0 then `; hidden {table.concat(hidden, ", ")}` else "")
	)
	check("none over another or the jump button", #hits == 0, if #hits == 0 then "none" else table.concat(hits, "; "))
	check("inside the safe area", #outside == 0, if #outside == 0 then "all" else table.concat(outside, "; "))
	check("each 44 x 44 or more", #small == 0, if #small == 0 then "all" else table.concat(small, ", "))
	local parts = {}
	for _, button in buttons do
		local r = rect(button)
		table.insert(parts, `{button.Name} {r.x},{r.y} {r.w}x{r.h}`)
	end
	table.insert(lines, `| info: menu | {table.concat(parts, "; ")} | -- |`)
	return finish()
end

local window = gui.Windows:FindFirstChild("Catalog")
local content = window and window:FindFirstChild("Content") :: ScrollingFrame?

if STEP == "window" or STEP == "again" then
	check("the book opens", window ~= nil and window.Visible, tostring(window and window.Visible))
	if content == nil then
		return finish()
	end
	local tab = content:FindFirstChild("Tabs")
	local selected = tab and tab:FindFirstChild(`Tab_{SEA}`) :: TextButton?
	local section = content:FindFirstChild("Section") :: TextLabel?
	check(
		`on tab {SEA}`,
		section ~= nil and string.find(section.Text, require(Shared.data.strings).seaNames[SEA], 1, true) ~= nil,
		`«{section and section.Text or "?"}»`
	)
	local row = content:FindFirstChild(`Row_{ITEM}.normal`)
	local newLabel = row and row:FindFirstChild("New")
	if STEP == "window" then
		check(`{ITEM}: found, «NEW»`, row ~= nil and newLabel ~= nil, tostring(row and row.Name))
		local small, labels = {}, 0
		for _, obj in window:GetDescendants() do
			if (obj:IsA("TextLabel") or obj:IsA("TextButton")) and obj.Text ~= "" and obj.Visible then
				labels += 1
				if not fitsAt14(obj) then
					table.insert(small, `{obj.Name} «{obj.Text}»`)
				end
			end
		end
		check(
			`every text at 14 px ({labels} labels)`,
			#small == 0,
			if #small == 0 then "all" else table.concat(small, "; ", 1, math.min(#small, 6))
		)
		local tabsSmall = {}
		for _, button in (tab or Instance.new("Folder")):GetChildren() do
			if button:IsA("GuiButton") and (button.AbsoluteSize.X < 44 or button.AbsoluteSize.Y < 44) then
				table.insert(tabsSmall, button.Name)
			end
		end
		check(
			"the tabs 44 x 44 or more",
			#tabsSmall == 0 and selected ~= nil,
			if #tabsSmall == 0
				then `{selected and selected.AbsoluteSize.X or 0}x{selected and selected.AbsoluteSize.Y or 0}`
				else table.concat(tabsSmall, ", ")
		)
		-- The longest name of every section's rows, in a row's own label
		-- (review of G: tab 1 shows mostly «???»).
		local longest = ""
		for _, seaId in Catalog.sections(config) do
			for _, each in Catalog.rows(seaId, items, config) do
				local title = ItemView.title(each.itemId, each.variant)
				if (utf8.len(title) or 0) > (utf8.len(longest) or 0) then
					longest = title
				end
			end
		end
		local nameLabel = row and row:FindFirstChild("Name") :: TextLabel?
		if nameLabel ~= nil then
			local probe = nameLabel:Clone()
			probe.Text = longest
			probe.Parent = nameLabel.Parent
			local fits = fitsAt14(probe)
			probe:Destroy()
			check(
				`the longest name at 14 px in a row ({utf8.len(longest)} chars)`,
				fits,
				`«{longest}» in {nameLabel.AbsoluteSize.X}x{nameLabel.AbsoluteSize.Y}`
			)
		end
		local found, total = Catalog.progress(data, SEA, items, config)
		table.insert(
			lines,
			`| info: section {SEA} | {found} of {total}; book {string.format(
				"%.2f",
				Catalog.bookPercent(data, items, config) * 100
			)}% | -- |`
		)
	elseif ITEM ~= "" then
		check(`{ITEM}: no «NEW» when shown again`, row ~= nil and newLabel == nil, tostring(row and row.Name))
	end
	return finish()
end

if STEP == "seen" then
	local key = Catalog.key(ITEM, "normal")
	check(
		"Catalog_Seen cleared the row's NEW on the server",
		data.catalogNew ~= nil and data.catalogNew[key] == nil and Catalog.has(data, ITEM, "normal"),
		`catalogNew[{key}] = {tostring(data.catalogNew and data.catalogNew[key])}`
	)
	return finish()
end

if STEP == "goal" then
	local bar = gui.Hud:FindFirstChild("GoalBar")
	local textLabel = bar and bar:FindFirstChild("Text", true) :: TextLabel?
	local action = bar and bar:FindFirstChild("Action", true) :: TextButton?
	local goal = Onboarding.goal(data, config, items, { now = workspace:GetServerTimeNow() })
	return string.format(
		"%s|%s|%s|%s|%d",
		goal and goal.id or "none",
		textLabel and textLabel.Text or "",
		action and action.Visible and action.Text or "",
		tostring(goal and goal.action and goal.action.kind),
		data.coins
	)
end

if STEP == "price" then
	local Shipyard = require(Shared.logic.Shipyard)
	local class = data.ships.ship_1.class
	local cargo = Shipyard.upgradePrice(data, class, "cargo", config)
	local speed = Shipyard.upgradePrice(data, class, "speed", config)
	return string.format("%s|%d|%d|%d", class, math.min(cargo, speed), if speed < cargo then 1 else 0, data.coins)
end

if STEP == "marks" then
	local marked, fresh = {}, 0
	for itemId, entry in data.catalog or {} do
		for _, variant in Catalog.VARIANTS do
			if entry[variant] then
				table.insert(marked, `{itemId}.{variant}`)
			end
		end
	end
	for _ in data.catalogNew or {} do
		fresh += 1
	end
	table.sort(marked)
	local held = 0
	for _, entry in data.inventory or {} do
		held += (entry.normal or 0) + (entry.gold or 0) + (entry.rainbow or 0)
	end
	check(
		"after the reset: the 4 start marks, no NEW, an empty hold",
		#marked == 4 and fresh == 0 and held == 0 and data.seaUnlocked == 1,
		`{table.concat(marked, ", ")}; NEW {fresh}; held {held}; sea {data.seaUnlocked}`
	)
	local found, total = Catalog.progress(data, 1, items, config)
	table.insert(lines, `| info: section 1 | {found} of {total} | -- |`)
	return finish()
end
return "unknown step"
