--# selene: allow(global_usage) -- `shared` carries the check between MCP calls
-- Play check through Studio's MCP (execute_luau on the Client), stage 3
-- commit 5.5: the forge window, by steps (run_forge_check.py presses the
-- buttons through user_mouse_input):
--   "start"   keeps the synced profile and events in shared.ppForge and
--             gives the hold a common board of the furthest sea and three
--             rare cannons of it, and coins for the board's step (the
--             Studio-only Dev remotes);
--   "open"    walks to the anvil and triggers the «Кузница» prompt;
--   "rarity"  the «Редкость» tab: the board's row, its price against
--             Forge.rarityPrice, every text at 14 px, buttons 44 x 44;
--   "upped"   after its button: one board one rarity up, coins down by
--             the price;
--   "kind"    the «Вид» tab: the rare cannons' group row, texts at 14 px;
--   "targets" the group open: its targets (no captain), texts at 14 px;
--   "changed" after a target's button: three copies gone, one target in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Forge = require(Shared.logic.Forge)
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local player = game:GetService("Players").LocalPlayer
local STEP = "%STEP%"

local function count(data, itemId: string, variant: string): number
	local entry = data.inventory and data.inventory[itemId]
	return if entry then entry[variant] or 0 else 0
end

if STEP == "start" then
	if shared.ppForge and shared.ppForge.connection then
		shared.ppForge.connection:Disconnect()
	end
	local pp = { data = nil, events = {}, refused = {} }
	shared.ppForge = pp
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
			elseif event.kind == "forge_rarity" or event.kind == "forge_kind" then
				table.insert(pp.events, event)
			end
		end
	end)
	local dev = ReplicatedStorage:WaitForChild("DevRemotes")
	dev:WaitForChild("Dev_Resync"):FireServer()
	task.wait(1)
	local sea = pp.data and pp.data.seaUnlocked or 0
	if sea < config.forge.opensAtSea then
		return `FAIL: the Studio profile is at sea {sea}, the forge opens at {config.forge.opensAtSea}`
	end
	pp.board, pp.cannon = `plank_s{sea}_common`, `cannon_s{sea}_rare`
	dev.Dev_GrantItem:FireServer(pp.board, "normal")
	for _ = 1, 3 do
		dev.Dev_GrantItem:FireServer(pp.cannon, "normal")
	end
	task.wait(1)
	local price = Forge.rarityPrice(pp.board, "normal", pp.data, config, items) :: number
	if pp.data.coins < price then
		dev.Dev_GrantCoins:FireServer(math.ceil(price - pp.data.coins) + 1)
	end
	task.wait(1)
	return `started: sea {sea}, {pp.board} x{count(pp.data, pp.board, "normal")}, {pp.cannon} x{count(
		pp.data,
		pp.cannon,
		"normal"
	)}`
end

local pp = shared.ppForge
local data = pp and pp.data
if data == nil then
	return "FAIL: no synced profile"
end

local lines, failures = { "| Check | Detail | OK |", "| --- | --- | --- |" }, 0
local function check(label, ok, detail)
	if not ok then
		failures += 1
	end
	table.insert(lines, string.format("| %s | %s | %s |", label, detail, if ok then "PASS" else "FAIL"))
end
local function finish(extra: string?)
	table.insert(lines, "")
	table.insert(lines, string.format("Failures: %d", failures))
	return table.concat(lines, "\n") .. (extra or "")
end
local window = player.PlayerGui:WaitForChild("Windows"):FindFirstChild("Forge")

if STEP == "open" then
	local plot = nil
	for _, candidate in workspace.Port.Plots:GetChildren() do
		if candidate:GetAttribute("OwnerUserId") == player.UserId then
			plot = candidate
		end
	end
	local prompt = plot and plot:FindFirstChild("ForgePrompt", true) :: ProximityPrompt?
	if prompt == nil then
		return "FAIL: no forge prompt on the player's plot"
	end
	local anvil = prompt.Parent :: BasePart
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil then
		return "FAIL: no character"
	end
	root.CFrame = CFrame.new(anvil.Position + Vector3.new(0, 1.5, 5), anvil.Position)
	task.wait(1)
	prompt:InputHoldBegin()
	task.wait(0.2)
	prompt:InputHoldEnd()
	task.wait(1)
	check("the prompt opens the window", window ~= nil and window.Visible, tostring(window and window.Visible))
	return finish()
end

local content = window and window:FindFirstChild("Content")
if content == nil or not window.Visible then
	return "FAIL: the forge window is not open"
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
-- Every visible text at 14 px, every button 44 x 44 (the window's own).
local function readable(label: string)
	local small, tiny, labels = {}, {}, 0
	for _, obj in window:GetDescendants() do
		if (obj:IsA("TextLabel") or obj:IsA("TextButton")) and obj.Text ~= "" and obj.Visible then
			labels += 1
			if not fitsAt14(obj) then
				table.insert(small, `{obj.Name} «{obj.Text}»`)
			end
		end
		if obj:IsA("GuiButton") and obj.Visible and (obj.AbsoluteSize.X < 44 or obj.AbsoluteSize.Y < 44) then
			table.insert(tiny, obj.Name)
		end
	end
	check(
		`{label}: every text at 14 px ({labels} labels)`,
		#small == 0,
		if #small == 0 then "all" else table.concat(small, "; ", 1, math.min(#small, 5))
	)
	check(`{label}: buttons 44 x 44 or more`, #tiny == 0, if #tiny == 0 then "all" else table.concat(tiny, ", "))
end

-- Scrolls the window so `row` shows near its top (the runner clicks it).
local function reveal(row: GuiObject?)
	if row == nil then
		return
	end
	local frame = content :: ScrollingFrame
	local offset = row.AbsolutePosition.Y - frame.AbsolutePosition.Y + frame.CanvasPosition.Y
	frame.CanvasPosition = Vector2.new(0, math.max(0, offset - 8))
	task.wait(0.3)
end

if STEP == "rarity" then
	local tab = content:FindFirstChild("Tabs") and content.Tabs:FindFirstChild("Tab_rarity")
	check("the «Редкость» tab", tab ~= nil, tostring(tab and tab.Text))
	local rowName = `Up_{pp.board}_normal`
	local row = content:FindFirstChild(rowName)
	local action = row and row:FindFirstChild("Action") :: TextButton?
	local price = Forge.rarityPrice(pp.board, "normal", data, config, items) :: number
	pp.price, pp.coinsBefore = price, data.coins
	pp.heldBefore = {
		board = count(data, pp.board, "normal"),
		up = count(data, Forge.rarityTarget(pp.board, config, items) :: string, "normal"),
	}
	check(
		`{pp.board}: its row and price`,
		row ~= nil and action ~= nil and data.coins >= price,
		`«{action and action.Text or "?"}» for {price}; coins {data.coins}`
	)
	readable("«Редкость»")
	reveal(row)
	return finish(`\nROW={rowName}`)
end

if STEP == "upped" then
	local target = Forge.rarityTarget(pp.board, config, items) :: string
	check(
		"one board one rarity up",
		count(data, pp.board, "normal") == pp.heldBefore.board - 1
			and count(data, target, "normal") == pp.heldBefore.up + 1,
		`{pp.board} {pp.heldBefore.board} -> {count(data, pp.board, "normal")}, {target} {pp.heldBefore.up} -> {count(
			data,
			target,
			"normal"
		)}`
	)
	check(
		"coins down by the price",
		pp.coinsBefore - data.coins == pp.price,
		`{pp.coinsBefore} -> {data.coins}, price {pp.price}; refused: {table.concat(pp.refused, ", ")}`
	)
	-- Back to the top: the runner presses the «Вид» tab next.
	local frame = content :: ScrollingFrame
	frame.CanvasPosition = Vector2.zero
	task.wait(0.3)
	return finish()
end

local sea = data.seaUnlocked
local groupName = `Group_{sea}_rare_normal`

if STEP == "kind" then
	local group = content:FindFirstChild(groupName)
	check(`the rare cannons' group of sea {sea}`, group ~= nil, if group then group.Title.Text else "missing")
	pp.kindBefore = { cannon = count(data, pp.cannon, "normal") }
	readable("«Вид»")
	reveal(group)
	return finish(`\nROW={groupName}`)
end

if STEP == "targets" then
	local targets = {}
	local captains = 0
	for _, child in content:GetChildren() do
		local id = string.match(child.Name, "^Kind_(.+)$")
		if id ~= nil then
			table.insert(targets, id)
			captains += if items[id] and items[id].kind == "captain" then 1 else 0
		end
	end
	local expected = #Forge.kindTargets(pp.cannon, config, items)
	check(
		"the group's targets, no captain",
		#targets == expected and captains == 0,
		`{#targets} of {expected}; captains {captains}`
	)
	pp.target = `plank_s{sea}_rare`
	pp.kindBefore.target = count(data, pp.target, "normal")
	readable("«Вид», the group open")
	reveal(content:FindFirstChild(`Kind_{pp.target}`))
	return finish(`\nROW=Kind_{pp.target}`)
end

if STEP == "changed" then
	local events = {}
	for _, event in pp.events do
		table.insert(events, `{event.kind}:{event.itemId}`)
	end
	check(
		"one target in, three copies gone",
		count(data, pp.target, "normal") == pp.kindBefore.target + 1
			and count(data, pp.cannon, "normal") <= pp.kindBefore.cannon,
		`{pp.target} {pp.kindBefore.target} -> {count(data, pp.target, "normal")}; {pp.cannon} {pp.kindBefore.cannon} -> {count(
			data,
			pp.cannon,
			"normal"
		)}; events {table.concat(events, ", ")}; refused: {table.concat(pp.refused, ", ")}`
	)
	return finish()
end
return "unknown step"
