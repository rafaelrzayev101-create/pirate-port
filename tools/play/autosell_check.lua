--# selene: allow(global_usage) -- `shared` carries the check between MCP calls
-- Play check through Studio's MCP (execute_luau on the Client), stage 3
-- part 4 commit 2: auto-sell at the egg opening. On a profile past 10:00
-- with the "commons" checkbox on (the runner presses it first), it gives
-- itself coins and three copies of every common of the furthest sea's
-- basic egg (Studio-only Dev_GrantCoins / Dev_GrantItem), then opens
-- OPENS eggs one at a time through Egg_Open (what "Открыть" sends). For
-- each find it predicts the sale with the game's own Items.autoSellDue on
-- the synced profile before the opening and compares it with the server's
-- answer (autoSold on the egg event). The runner presses "Отлично" on the
-- cards; this part waits for each ceremony to end. The report goes to
-- shared.ppAuto.report.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local eggs = require(Shared.data.eggs)
local Items = require(Shared.logic.Items)
local ProfileSchema = require(Shared.logic.ProfileSchema)
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local devRemotes = ReplicatedStorage:WaitForChild("DevRemotes")
local gui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")

local OPENS = 12

if shared.ppAuto and shared.ppAuto.connection then
	shared.ppAuto.stop = true
	shared.ppAuto.connection:Disconnect()
end
local pp = { data = nil, eggEvents = {}, rows = {}, report = nil, stop = false, phase = "setup" }
shared.ppAuto = pp

pp.connection = remotes:WaitForChild("State_Sync").OnClientEvent:Connect(function(payload)
	if payload.full or pp.data == nil then
		pp.data = {}
	end
	for key, value in payload.changed do
		pp.data[key] = value
	end
	for _, event in payload.events do
		if event.kind == "egg" then
			table.insert(pp.eggEvents, event)
		end
	end
end)

local function waitFor(condition: () -> boolean, seconds: number): boolean
	local deadline = os.clock() + seconds
	while os.clock() < deadline do
		if condition() then
			return true
		end
		task.wait(0.2)
	end
	return false
end

task.spawn(function()
	devRemotes:WaitForChild("Dev_Resync"):FireServer()
	if not waitFor(function()
		return pp.data ~= nil and pp.data.stats ~= nil
	end, 10) then
		pp.report = "FAIL: no State_Sync"
		return
	end
	local d = pp.data
	if d.stats.playSeconds < config.ftue.quietEvents.untilSeconds or not d.settings.autoSell.common then
		pp.report = "FAIL: run it past 10:00 with the commons checkbox on"
		return
	end
	local egg = eggs[`egg_s{d.seaUnlocked}_basic`]
	devRemotes.Dev_GrantCoins:FireServer(OPENS * 10 * egg.seaId * 100000)
	local commons = egg.pool.common or {}
	for _, itemId in commons do
		for _ = 1, 3 do
			devRemotes.Dev_GrantItem:FireServer(itemId, "normal")
		end
	end
	waitFor(function()
		for _, itemId in commons do
			if Items.count(pp.data, itemId, "normal") < 3 then
				return false
			end
		end
		return true
	end, 15)

	pp.phase = "opening"
	local matches, sold, mismatches = 0, 0, {}
	for index = 1, OPENS do
		if pp.stop then
			break
		end
		local before = ProfileSchema.deepCopy(pp.data)
		local seen = #pp.eggEvents
		remotes.Egg_Open:FireServer(egg.id, 1)
		if not waitFor(function()
			return #pp.eggEvents > seen
		end, 10) then
			table.insert(mismatches, `open {index}: no egg event`)
			break
		end
		local event = pp.eggEvents[#pp.eggEvents]
		-- The prediction on the profile before the opening, with the find in.
		local isNew = not (before.catalog[event.itemId] and before.catalog[event.itemId][event.variant])
		Items.add(before, event.itemId, event.variant)
		local expected = Items.autoSellDue(before, event.itemId, event.variant, isNew, config, items)
		local got = event.autoSold == true
		if expected == got then
			matches += 1
		else
			table.insert(mismatches, `{event.itemId} {event.variant}: expected {expected}, got {got}`)
		end
		if got then
			sold += 1
			-- The card's "Продано +N" label while it shows, at 14 px.
			if pp.soldFits == nil then
				waitFor(function()
					local label = gui:FindFirstChild("Sold", true)
					return label ~= nil and label.Visible
				end, 6)
				local label = gui:FindFirstChild("Sold", true) :: TextLabel?
				if label ~= nil and label.Visible then
					local clone = label:Clone()
					clone.TextScaled = false
					clone.TextSize = 14
					clone.TextWrapped = true
					clone.Parent = label.Parent
					task.wait(0.1)
					pp.soldFits = clone.TextFits
					pp.soldText = label.Text
					clone:Destroy()
				end
			end
		end
		table.insert(
			pp.rows,
			`{event.itemId} ({event.rarity}, {event.variant}){if isNew then " new" else ""}: {if got
				then `sold +{event.soldCoins}`
				else "kept"}`
		)
		-- Wait for the ceremony to end (the runner presses "Отлично").
		local window = gui:FindFirstChild("EggWindow", true)
		waitFor(function()
			return window == nil or not window.Visible
		end, 20)
		task.wait(0.3)
	end
	pp.connection:Disconnect()
	local lines = { "| Check | Detail | OK |", "| --- | --- | --- |" }
	local failures = 0
	local function check(label: string, ok: boolean, detail: string)
		if not ok then
			failures += 1
		end
		table.insert(lines, string.format("| %s | %s | %s |", label, detail, if ok then "PASS" else "FAIL"))
	end
	check(
		`the server's auto-sell matches Items.autoSellDue on every find ({OPENS} eggs of {egg.id})`,
		#mismatches == 0 and matches == OPENS,
		`{matches} of {OPENS} match{if #mismatches > 0 then "; " .. table.concat(mismatches, "; ") else ""}`
	)
	check("at least one find auto-sold", sold > 0, `{sold} sold`)
	check(
		"the card's «Продано +N» fits at 14 px",
		pp.soldFits == true,
		`«{tostring(pp.soldText)}», fits: {tostring(pp.soldFits)}`
	)
	table.insert(lines, "")
	table.insert(lines, "Finds: " .. table.concat(pp.rows, "; "))
	pp.report = table.concat(lines, "\n") .. `\n\n{if failures == 0 then "PASS" else `FAIL ({failures})`}`
end)
return "started"
