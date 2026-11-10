--# selene: allow(global_usage) -- `shared` carries the check between MCP calls
-- Play check through Studio's MCP (execute_luau on the Client), stage 3
-- commit 5.3, by steps (the runner run_pets_check.py presses the buttons):
--   "start"   keeps the synced profile and events in shared.ppPets;
--   "count"   the hold's normal copies of the pet;
--   "menu"    with «Питомцы» shown: no two menu buttons overlap, all
--             inside the safe area and above the jump button, every one
--             44 x 44 or more; «Питомцы» hidden for a moment (on this
--             client only) moves no other;
--   "window"  the «Питомцы» window: every text at 14 px, buttons 44 x 44;
--   "worn"    the pet worn (slot, the event, its model behind the player);
--   "merged"  after a merge of the worn pet's tier: it stays worn, gold,
--             its model gold, the toast «… — уже с тобой!»;
--   "time"    times an egg's ceremony (the egg shown -> the card shown).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Strings = require(Shared.data.strings)
local player = game:GetService("Players").LocalPlayer
local gui = player:WaitForChild("PlayerGui")
local STEP = "%STEP%"
local PET = "%PET%"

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
local menu = gui:WaitForChild("Hud"):WaitForChild("Menu")
local function shownButtons()
	local list = {}
	for _, child in menu:GetChildren() do
		if child:IsA("GuiButton") and child.Visible then
			table.insert(list, child)
		end
	end
	table.sort(list, function(a, b)
		return a.AbsolutePosition.Y < b.AbsolutePosition.Y
	end)
	return list
end

if STEP == "start" then
	if shared.ppPets and shared.ppPets.connection then
		shared.ppPets.connection:Disconnect()
	end
	local pp = { data = nil, events = {}, refused = {} }
	shared.ppPets = pp
	pp.connection = ReplicatedStorage.Remotes.State_Sync.OnClientEvent:Connect(function(payload)
		if payload.full or pp.data == nil then
			pp.data = {}
		end
		for key, value in payload.changed do
			pp.data[key] = value
		end
		for _, event in payload.events do
			if event.kind == "refused" then
				table.insert(pp.refused, tostring(event.reason))
			else
				table.insert(pp.events, event)
			end
		end
	end)
	ReplicatedStorage.DevRemotes.Dev_Resync:FireServer()
	return "started"
end

local pp = shared.ppPets
local data = pp and pp.data
if data == nil then
	return "FAIL: no synced profile"
end

if STEP == "count" then
	local held = data.inventory and data.inventory[PET]
	return tostring(held and held.normal or 0)
end

if STEP == "menu" then
	local buttons = shownButtons()
	local hits, small, outside = {}, {}, {}
	local hud = gui.Hud
	local touchGui = gui:FindFirstChild("TouchGui")
	local jump = touchGui and touchGui:FindFirstChild("JumpButton", true) :: GuiObject?
	for i, a in buttons do
		local ra = rect(a)
		if ra.w < 44 or ra.h < 44 then
			table.insert(small, `{a.Name} {ra.w}x{ra.h}`)
		end
		for j = i + 1, #buttons do
			if overlap(ra, rect(buttons[j])) then
				table.insert(hits, `{a.Name} x {buttons[j].Name}`)
			end
		end
		if jump ~= nil and jump.Visible and overlap(ra, rect(jump)) then
			table.insert(hits, `{a.Name} x the jump button`)
		end
		if ra.y < 0 or ra.x < 0 or ra.y + ra.h > hud.AbsoluteSize.Y or ra.x + ra.w > hud.AbsoluteSize.X then
			table.insert(outside, `{a.Name} {ra.x},{ra.y} {ra.w}x{ra.h}`)
		end
	end
	local pets = menu:FindFirstChild("Pets") :: GuiButton?
	check(
		"«Питомцы» shown with a pet in the hold",
		pets ~= nil and pets.Visible,
		tostring(pets and pets.Visible)
	)
	check(
		`no two of {#buttons} menu buttons overlap, none over the jump button`,
		#hits == 0,
		if #hits > 0 then table.concat(hits, "; ") elseif jump then "none" else "none (no jump button)"
	)
	check(
		"inside the safe area",
		#outside == 0,
		if #outside == 0 then `{hud.AbsoluteSize.X}x{hud.AbsoluteSize.Y}` else table.concat(outside, "; ")
	)
	check("every menu button 44 x 44 or more", #small == 0, if #small == 0 then "all" else table.concat(small, "; "))
	local before = {}
	for _, button in buttons do
		before[button.Name] = rect(button)
	end
	local moved = {}
	if pets ~= nil then
		pets.Visible = false
		task.wait(0.2)
		for _, button in shownButtons() do
			local was, now = before[button.Name], rect(button)
			if was.x ~= now.x or was.y ~= now.y then
				table.insert(moved, `{button.Name} ({was.x},{was.y}) -> ({now.x},{now.y})`)
			end
		end
		pets.Visible = true
		task.wait(0.2)
	end
	check(
		"«Питомцы» hidden moves no other button",
		pets ~= nil and #moved == 0,
		if #moved == 0 then "none moved" else table.concat(moved, "; ")
	)
	local hudLine = {}
	for _, button in buttons do
		local r = rect(button)
		table.insert(hudLine, `{button.Name} {r.x},{r.y} {r.w}x{r.h}`)
	end
	local view = workspace.CurrentCamera.ViewportSize
	table.insert(lines, `| info: menu | {table.concat(hudLine, "; ")}; viewport {view.X}x{view.Y} | -- |`)
	return finish()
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

if STEP == "window" then
	local window = gui.Windows:FindFirstChild("Pets")
	check("the window opens", window ~= nil and window.Visible, tostring(window and window.Visible))
	local small, labels, buttons = {}, 0, {}
	for _, obj in (window or Instance.new("Folder")):GetDescendants() do
		if (obj:IsA("TextLabel") or obj:IsA("TextButton")) and obj.Text ~= "" and obj.Visible then
			labels += 1
			if not fitsAt14(obj) then
				table.insert(small, `{obj.Name} «{(string.gsub(obj.Text, "\n", " / "))}»`)
			end
		end
		if obj:IsA("GuiButton") and obj.Visible and (obj.AbsoluteSize.X < 44 or obj.AbsoluteSize.Y < 44) then
			table.insert(buttons, `{obj.Name} {obj.AbsoluteSize.X}x{obj.AbsoluteSize.Y}`)
		end
	end
	check(
		`every text at 14 px ({labels} labels)`,
		#small == 0,
		if #small == 0 then "all" else table.concat(small, "; ")
	)
	check("buttons 44 x 44 or more", #buttons == 0, if #buttons == 0 then "all" else table.concat(buttons, "; "))
	local hold = window and window:FindFirstChild(`Hold_{PET}_normal`, true) :: GuiObject?
	check(
		"the hold's pet with «Надеть»",
		hold ~= nil and hold:FindFirstChild("Equip") ~= nil,
		tostring(hold and hold.Name)
	)
	-- Scroll its row into view for the runner's click.
	local content = window and window:FindFirstChild("Content") :: ScrollingFrame?
	if hold ~= nil and content ~= nil then
		local top = hold.AbsolutePosition.Y - content.AbsolutePosition.Y + content.CanvasPosition.Y
		content.CanvasPosition = Vector2.new(0, math.max(0, top - 4))
		task.wait(0.3)
	end
	return finish()
end

local function petModels()
	local folder = workspace:FindFirstChild("LocalPets")
	local list = {}
	for _, model in (folder or Instance.new("Folder")):GetChildren() do
		if model.Name == PET then
			table.insert(list, model)
		end
	end
	return list
end
local function wornSlot()
	for slotId, worn in (data.pets and data.pets.equipped) or {} do
		if worn.id == PET then
			return slotId, worn
		end
	end
	return nil, nil
end

if STEP == "worn" then
	local slotId, worn = wornSlot()
	local equipped = false
	for _, event in pp.events do
		if event.kind == "pet_equipped" and event.itemId == PET then
			equipped = true
		end
	end
	check(
		"«Надеть»: the pet worn",
		slotId ~= nil and equipped,
		`{tostring(slotId)} {worn and worn.variant or "-"}`
	)
	local models = petModels()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local body = models[1] and models[1].PrimaryPart
	local distance = if root and body then (body.Position - root.Position).Magnitude else math.huge
	check(
		"its model follows the player",
		#models == 1 and distance < 12 and body.Transparency == 0,
		`{#models} model(s), {string.format("%.1f", distance)} studs`
	)
	pp.bodyColor = body and body.Color
	return finish()
end

if STEP == "merged" then
	local slotId, worn = wornSlot()
	local merged = nil
	for _, event in pp.events do
		if event.kind == "merged" and event.itemId == PET then
			merged = event
		end
	end
	check(
		"the merge took the worn pet: still worn, gold",
		slotId ~= nil and worn.variant == "gold" and merged ~= nil and merged.to == "gold",
		`{tostring(slotId)} {worn and worn.variant or "-"}, event to {merged and merged.to or "none"}`
	)
	local models = petModels()
	local body = models[1] and models[1].PrimaryPart
	check(
		"its model rebuilt in gold",
		#models == 1 and body ~= nil and body.Color ~= pp.bodyColor,
		`{#models} model(s), body {body and tostring(body.Color) or "-"} (was {tostring(pp.bodyColor)})`
	)
	local toast = gui:FindFirstChild("Toast", true) :: TextLabel?
	local want = string.format(Strings.merge.doneOnPlayer, "")
	check(
		"the toast «… — уже с тобой!»",
		toast ~= nil and string.find(toast.Text, want, 1, true) ~= nil,
		`«{toast and toast.Text or "none"}»`
	)
	return finish()
end

if STEP == "time" then
	local overlay = gui:FindFirstChild("Overlay")
	local window = overlay and overlay:FindFirstChild("EggWindow", true)
	local card = window and window:FindFirstChild("Card", true) :: GuiObject?
	if window == nil or card == nil then
		return "FAIL: no egg window"
	end
	local shownAt, cardAt = nil, nil
	local a = window:GetPropertyChangedSignal("Visible"):Connect(function()
		if window.Visible and shownAt == nil then
			shownAt = os.clock()
		end
	end)
	local b = card:GetPropertyChangedSignal("Visible"):Connect(function()
		if card.Visible and shownAt ~= nil and cardAt == nil then
			cardAt = os.clock()
		end
	end)
	ReplicatedStorage.Remotes.Egg_Open:FireServer(`egg_s{data.seaUnlocked}_basic`, 1)
	local deadline = os.clock() + 15
	while cardAt == nil and os.clock() < deadline do
		task.wait(0.05)
	end
	a:Disconnect()
	b:Disconnect()
	-- Let the card go (the «Ок» button) for the next step.
	local ok = window:FindFirstChild("Ok", true) :: GuiButton?
	return string.format(
		"%s|%s",
		if shownAt and cardAt then string.format("%.2f", cardAt - shownAt) else "none",
		if ok then ok:GetFullName() else "none"
	)
end
return "unknown step"
