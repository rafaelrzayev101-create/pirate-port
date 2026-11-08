--# selene: allow(global_usage) -- `shared` carries the check between MCP calls
-- Play check through Studio's MCP (execute_luau on the Client), stage 3
-- part 3 commit 2, after tools/play/run_ftue.py (the profile has seas 2
-- and 3 open and both first-entry events given):
--   1. the cards of the first-entry events of seas 2-7 read: each card's
--      title and lines are set on clones of the chest card's own labels
--      (TextScaled; the card is 360 x 180) and their rendered height is at
--      least 14 px -- seas 4-7 can't be reached in Play without a long run
--      (tools/play/event_cards.lua checks the cards alone, quicker);
--   2. after Stop and Play the events don't come again: the profile keeps
--      first_entry_s2 and first_entry_s3 "claimed", and this part plays
--      voyages for `CLAIMS` claims, counting chest cards with an event id.
-- The runner (run_first_entry_check.py) restarts Play, starts this, waits
-- and reads shared.ppEntry.report.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local eggs = require(Shared.data.eggs)
local Strings = require(Shared.data.strings)
local NumberFormat = require(Shared.logic.NumberFormat)
local SeaEvents = require(Shared.logic.SeaEvents)
local Ships = require(Shared.logic.Ships)
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local gui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")

local MIN_TEXT = 14
local CLAIMS = 3

if shared.ppEntry and shared.ppEntry.connection then
	shared.ppEntry.stop = true
	shared.ppEntry.connection:Disconnect()
end
local pp = { data = nil, stop = false, claims = 0, eventCards = {}, chests = {}, report = nil }
shared.ppEntry = pp

local lines, failures = { "| Check | Detail | OK |", "| --- | --- | --- |" }, 0
local function check(label: string, ok: boolean, detail: string)
	if not ok then
		failures += 1
	end
	table.insert(lines, string.format("| %s | %s | %s |", label, detail, if ok then "PASS" else "FAIL"))
end

-- 1. The cards, by substitution on clones of the card's labels.
local card = gui:FindFirstChild("ChestReveal", true)
local title = card and card:FindFirstChildWhichIsA("TextLabel")
local labels = {}
if card ~= nil then
	for _, child in card:GetChildren() do
		if child:IsA("TextLabel") then
			table.insert(labels, child)
		end
	end
end
if #labels < 2 or title == nil then
	check("the chest card and its two labels", false, "not found")
else
	-- The title label is the upper one.
	table.sort(labels, function(a, b)
		return a.Position.Y.Offset < b.Position.Y.Offset
	end)
	local titleLabel, linesLabel = labels[1], labels[2]
	-- Sea 2's longest item name at least rare (the monkey's find).
	local longestItem = ""
	for rarity, list in eggs.egg_s2_basic.pool do
		if rarity ~= "common" and rarity ~= "uncommon" then
			for _, itemId in list do
				local name = items[itemId].name or itemId
				if utf8.len(name) > utf8.len(longestItem) then
					longestItem = name
				end
			end
		end
	end
	local cases = {}
	for seaId = 2, #config.seas do
		local eventId = SeaEvents.eventOf(seaId, config)
		if eventId ~= nil then
			local reward = SeaEvents.reward(seaId, config)
			local text
			if reward.kind == "coins" then
				text = string.format(Strings.chests.coins, NumberFormat.short(reward.amount))
			elseif reward.kind == "randomItem" then
				text = longestItem
			else
				text = string.format(
					Strings.chests[reward.boost],
					reward.mult,
					reward.departures or reward.durationMinutes
				)
			end
			table.insert(cases, { sea = seaId, title = Strings.chests.names[eventId], text = text })
		end
	end
	local clones = {}
	for _, case in cases do
		local t = titleLabel:Clone()
		t.Text = case.title
		t.Parent = titleLabel.Parent
		local l = linesLabel:Clone()
		l.Text = case.text
		l.Parent = linesLabel.Parent
		table.insert(clones, { case = case, title = t, lines = l })
	end
	-- The clones render only on a visible card; it is shown for a moment
	-- with no text of its own.
	local wasVisible = card.Visible
	card.Visible = true
	task.wait(0.3)
	for _, entry in clones do
		local th, lh = entry.title.TextBounds.Y, entry.lines.TextBounds.Y
		check(
			`sea {entry.case.sea}: «{entry.case.title}» / «{entry.case.text}»`,
			th >= MIN_TEXT and lh >= MIN_TEXT and entry.title.TextFits and entry.lines.TextFits,
			string.format("title %.0f px, line %.0f px", th, lh)
		)
		entry.title:Destroy()
		entry.lines:Destroy()
	end
	card.Visible = wasVisible
end

-- 2. No repeat after Stop and Play.
pp.connection = remotes:WaitForChild("State_Sync").OnClientEvent:Connect(function(payload)
	if payload.full or pp.data == nil then
		pp.data = {}
	end
	for key, value in payload.changed do
		pp.data[key] = value
	end
	for _, event in payload.events do
		if event.kind == "chest" then
			table.insert(pp.chests, tostring(event.chest))
			if config.seaEvents[event.chest] ~= nil then
				table.insert(pp.eventCards, tostring(event.chest))
			end
		elseif event.kind == "cargo" then
			pp.claims += 1
		end
	end
end)

local lastAction = {}
local function ready(key: string, gap: number): boolean
	if lastAction[key] and os.clock() - lastAction[key] < gap then
		return false
	end
	lastAction[key] = os.clock()
	return true
end

ReplicatedStorage:WaitForChild("DevRemotes"):WaitForChild("Dev_Resync"):FireServer()
local started = os.clock()
task.spawn(function()
	while not pp.stop and pp.claims < CLAIMS and os.clock() - started < 600 do
		local d = pp.data
		if d and d.ships then
			local now = workspace:GetServerTimeNow() - 0.25
			for shipId, ship in d.ships do
				local state = Ships.state(ship, now)
				if state == "Ready" and ready("claim" .. shipId, 2) then
					remotes.Voyage_Claim:FireServer(shipId)
				elseif state == "Idle" and ready("send" .. shipId, 2) then
					remotes.Voyage_Send:FireServer(shipId)
				end
			end
			for _, sea in config.seas do
				local entry = d.warehouse and d.warehouse[sea.resourceId]
				if entry and entry.units + entry.goldUnits + entry.rainbowUnits > 0 and ready(sea.resourceId, 4) then
					remotes.Warehouse_Sell:FireServer(sea.resourceId, "all")
				end
			end
		end
		task.wait(0.25)
	end
	pp.connection:Disconnect()
	local d = pp.data or {}
	local rewards = d.rewards or {}
	check(
		"after Stop/Play the keys stay claimed",
		rewards.first_entry_s2 == "claimed" and rewards.first_entry_s3 == "claimed",
		`first_entry_s2 {tostring(rewards.first_entry_s2)}, first_entry_s3 {tostring(rewards.first_entry_s3)}`
	)
	check(
		`no first-entry card in {pp.claims} claims after Stop/Play`,
		pp.claims >= CLAIMS and #pp.eventCards == 0,
		`chest cards: {if #pp.chests > 0 then table.concat(pp.chests, ", ") else "none"}`
	)
	pp.report = table.concat(lines, "\n") .. `\n\n{if failures == 0 then "PASS" else `FAIL ({failures})`}`
end)
return "started"
