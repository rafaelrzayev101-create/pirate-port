--# selene: allow(global_usage) -- `shared` carries the check between MCP calls
-- Play check through Studio's MCP (execute_luau on the Client), stage 3
-- commit 5.4: the tavern window. Step "start" keeps the synced profile and
-- events in shared.ppTavern; step "open" walks the character to the
-- tavern's counter and triggers its prompt as a player's key does
-- (InputHoldBegin / InputHoldEnd); step "window" reads the window: the
-- timer against the window's seconds left, three offers of this window
-- (name, price, «Купить» / «Куплено»), every text at 14 px or more, the
-- buttons 44 x 44 or more; step "after" reads the first offer not bought
-- before, after «Купить». The runner (run_tavern_check.py) clicks it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tavern = require(Shared.logic.Tavern)
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local player = game:GetService("Players").LocalPlayer
local STEP = "%STEP%"

if STEP == "start" then
	if shared.ppTavern and shared.ppTavern.connection then
		shared.ppTavern.connection:Disconnect()
	end
	local pp = { data = nil, bought = {}, refused = {} }
	shared.ppTavern = pp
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
			elseif event.kind == "tavern_bought" then
				table.insert(pp.bought, event)
			end
		end
	end)
	ReplicatedStorage:WaitForChild("DevRemotes"):WaitForChild("Dev_Resync"):FireServer()
	return "started"
end

local pp = shared.ppTavern
local data = pp and pp.data
if data == nil or data.tavern == nil then
	return "FAIL: no synced profile"
end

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
local windows = player.PlayerGui:WaitForChild("Windows")
local window = windows:FindFirstChild("Tavern")

if STEP == "open" then
	local plot = nil
	for _, candidate in workspace.Port.Plots:GetChildren() do
		if candidate:GetAttribute("OwnerUserId") == player.UserId then
			plot = candidate
		end
	end
	local prompt = plot and plot:FindFirstChild("TavernPrompt", true) :: ProximityPrompt?
	if prompt == nil then
		return "FAIL: no tavern prompt on the player's plot"
	end
	local counter = prompt.Parent :: BasePart
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil then
		return "FAIL: no character"
	end
	root.CFrame = CFrame.new(counter.Position + Vector3.new(0, 1.5, 5), counter.Position)
	task.wait(1)
	prompt:InputHoldBegin()
	task.wait(0.2)
	prompt:InputHoldEnd()
	task.wait(1)
	check("the prompt opens the window", window ~= nil and window.Visible, tostring(window and window.Visible))
	-- A coin balance for every offer (the Studio-only Dev remote).
	local most = 0
	for _, offer in data.tavern.offers do
		most = math.max(most, Tavern.price(offer.itemId, data, config, items))
	end
	if data.coins < most then
		ReplicatedStorage.DevRemotes.Dev_GrantCoins:FireServer(math.ceil(most - data.coins) + 1)
		task.wait(1)
	end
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
local content = window and window:FindFirstChild("Content")
if content == nil then
	return "FAIL: no tavern window"
end
local now = workspace:GetServerTimeNow()

if STEP == "window" then
	check(
		"the window's offers",
		data.tavern.window == Tavern.window(now, config) and #data.tavern.offers == config.tavern.offers,
		`window {data.tavern.window}, {#data.tavern.offers} offers`
	)
	local timer = content:FindFirstChild("Timer") :: TextLabel?
	local minutes, seconds = string.match(timer and timer.Text or "", "(%d+):(%d%d)")
	local shown = if minutes then tonumber(minutes) * 60 + tonumber(seconds) else -1
	local left = Tavern.secondsLeft(now, config)
	check("the timer", math.abs(shown - left) <= 2, `«{timer and timer.Text or "none"}», {math.floor(left)} s left`)
	for slot, offer in data.tavern.offers do
		local row = content:FindFirstChild(`Offer_{slot}`)
		local title = row and row:FindFirstChild("Title") :: TextLabel?
		local buy = row and row:FindFirstChild("Buy") :: TextButton?
		local def = items[offer.itemId]
		check(
			`offer {slot}`,
			title ~= nil
				and buy ~= nil
				and string.find(title.Text, def.name, 1, true) ~= nil
				and def.kind == "captain"
				and table.find(config.tavern.rarities, def.rarity) ~= nil,
			`{offer.itemId}: «{title and title.Text or "?"}», «{buy and buy.Text or "?"}», {Tavern.price(
				offer.itemId,
				data,
				config,
				items
			)}`
		)
		if buy ~= nil then
			check(
				`offer {slot}'s button at least 44 x 44`,
				buy.AbsoluteSize.X >= 44 and buy.AbsoluteSize.Y >= 44,
				`{buy.AbsoluteSize.X} x {buy.AbsoluteSize.Y}`
			)
		end
	end
	local small, labels = {}, 0
	for _, obj in window:GetDescendants() do
		if (obj:IsA("TextLabel") or obj:IsA("TextButton")) and obj.Text ~= "" and obj.Visible then
			labels += 1
			if not fitsAt14(obj) then
				table.insert(small, `{obj.Name} «{(string.gsub(obj.Text, "\n", " / "))}»`)
			end
		end
	end
	check(
		`every text at 14 px ({labels} labels)`,
		#small == 0,
		if #small == 0 then "all" else table.concat(small, "; ")
	)
	-- Nothing for Robux in the window (reading 10): its only buttons are
	-- the offers' and «Закрыть».
	local stray = {}
	for _, obj in window:GetDescendants() do
		if obj:IsA("GuiButton") and obj.Name ~= "Buy" and obj.Name ~= "Close" then
			table.insert(stray, obj.Name)
		end
	end
	check("no other buttons", #stray == 0, if #stray == 0 then "Buy x3, Close" else table.concat(stray, ", "))
	table.insert(lines, `| info: window | {window.AbsoluteSize.X} x {window.AbsoluteSize.Y} px | -- |`)
	-- The first offer not bought yet (an earlier run may have bought one in
	-- this window): the runner presses its «Купить».
	local slot = nil
	for index, offer in data.tavern.offers do
		if not offer.bought and slot == nil then
			slot = index
		end
	end
	pp.before = if slot then { slot = slot, itemId = data.tavern.offers[slot].itemId } else nil
	-- Scroll its row into view for the click (the window is short on a phone).
	local target = slot and content:FindFirstChild(`Offer_{slot}`) :: GuiObject?
	if target ~= nil then
		local top = target.AbsolutePosition.Y - content.AbsolutePosition.Y + content.CanvasPosition.Y
		content.CanvasPosition = Vector2.new(0, math.max(0, top - 4))
		task.wait(0.3)
	end
	return finish() .. `\nSLOT={slot or 0}`
end

if STEP == "after" then
	local before = pp.before
	if before == nil then
		return "FAIL: every offer of this window was bought already"
	end
	local offer = data.tavern.offers[before.slot]
	local row = content:FindFirstChild(`Offer_{before.slot}`)
	local buy = row and row:FindFirstChild("Buy") :: TextButton?
	local event = pp.bought[#pp.bought]
	local price = Tavern.price(before.itemId, data, config, items)
	check(
		"«Купить»: the offer bought, the captain in the hold",
		offer.bought == true
			and event ~= nil
			and event.itemId == before.itemId
			and event.price == price
			and (data.inventory[before.itemId] or {}).normal ~= nil,
		`bought {tostring(offer.bought)}, event {event and event.itemId or "none"} at {event and event.price or 0}, price {price}`
	)
	check(
		"the button says «Куплено»",
		buy ~= nil and buy.Text == "Куплено",
		`«{buy and buy.Text or "?"}»`
	)
	-- The same offer once more, and a past window: refused, no strike.
	ReplicatedStorage.Remotes.Tavern_Buy:FireServer(data.tavern.window, before.slot)
	ReplicatedStorage.Remotes.Tavern_Buy:FireServer(data.tavern.window - 1, 1)
	task.wait(1.5)
	local refused = table.concat(pp.refused, ",")
	check(
		"bought again / a past window",
		string.find(refused, "offer_bought", 1, true) ~= nil and string.find(refused, "offer_expired", 1, true) ~= nil,
		refused
	)
	return finish()
end
return "unknown step"
