-- Play check through Studio's MCP (execute_luau on the Client), stage 3
-- commit B (the events of seas 6-7): every sea's first-entry card and the
-- boost bar's lines read, by substitution -- seas 4-7 can't be reached in
-- Play without a long run.
--   1. Each card's title and line go on clones of the chest card's own
--      labels (TextScaled; the card is 360 x 180), the card shown for a
--      moment with no text of its own; the rendered height must be at
--      least 14 px and the text must fit.
--   2. The boost bar (TextScaled, one line per boost) with the aurora alone,
--      with a coins boost, and the worst case that can happen: luck, coins
--      and the aurora (the caravan's 2 minutes at gate 4 never meet the
--      aurora of gate 7).
-- The clones are removed again; nothing in the game changes.
--   python3 tools/play/run_event_cards.py
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local eggs = require(Shared.data.eggs)
local Strings = require(Shared.data.strings)
local NumberFormat = require(Shared.logic.NumberFormat)
local SeaEvents = require(Shared.logic.SeaEvents)
local gui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")

local MIN_TEXT = 14
local lines, failures = { "| Check | Detail | OK |", "| --- | --- | --- |" }, 0
local function check(label: string, ok: boolean, detail: string, info: boolean?)
	if not ok and not info then
		failures += 1
	end
	table.insert(
		lines,
		string.format("| %s | %s | %s |", label, detail, if info then "info" elseif ok then "PASS" else "FAIL")
	)
end

-- 1. The cards.
local card = gui:FindFirstChild("ChestReveal", true)
local labels = {}
if card ~= nil then
	for _, child in card:GetChildren() do
		if child:IsA("TextLabel") then
			table.insert(labels, child)
		end
	end
end
if #labels < 2 then
	check("the chest card and its two labels", false, "not found")
else
	table.sort(labels, function(a, b)
		return a.Position.Y.Offset < b.Position.Y.Offset
	end)
	local titleLabel, linesLabel = labels[1], labels[2]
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
	local clones = {}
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
			local t = titleLabel:Clone()
			t.Text = Strings.chests.names[eventId]
			t.Parent = titleLabel.Parent
			local l = linesLabel:Clone()
			l.Text = text
			l.Parent = linesLabel.Parent
			table.insert(clones, { sea = seaId, title = t, lines = l })
		end
	end
	local wasVisible = card.Visible
	card.Visible = true
	task.wait(0.3)
	for _, entry in clones do
		local th, lh = entry.title.TextBounds.Y, entry.lines.TextBounds.Y
		check(
			`sea {entry.sea}: «{entry.title.Text}» / «{entry.lines.Text}»`,
			th >= MIN_TEXT and lh >= MIN_TEXT and entry.title.TextFits and entry.lines.TextFits,
			string.format("title %.0f px, line %.0f px", th, lh)
		)
		entry.title:Destroy()
		entry.lines:Destroy()
	end
	card.Visible = wasVisible
end

-- 2. The boost bar.
local bar = gui:FindFirstChild("Boosts", true) :: TextLabel?
if bar == nil then
	check("the boost bar", false, "not found")
else
	local aurora = string.format(Strings.boosts.aurora, 2, 3)
	local coins = string.format(Strings.boosts.coins, 2, "29:59")
	local worst = table.concat({ string.format(Strings.boosts.luck, 2, "14:59"), coins, aurora }, "\n")
	local cases = {
		{ label = "the aurora alone", text = aurora },
		{ label = "the aurora and a coins boost", text = coins .. "\n" .. aurora },
		{ label = "luck, coins and the aurora (the most at once)", text = worst },
	}
	local clones = {}
	for _, case in cases do
		local clone = bar:Clone()
		clone.Text = case.text
		clone.Visible = true
		clone.Parent = bar.Parent
		table.insert(clones, { case = case, clone = clone })
	end
	task.wait(0.3)
	for _, entry in clones do
		local count = select(2, string.gsub(entry.case.text, "\n", "")) + 1
		local perLine = entry.clone.TextBounds.Y / count
		check(
			`boost bar: {entry.case.label}`,
			perLine >= MIN_TEXT and entry.clone.TextFits,
			string.format("«%s», %.0f px a line", (string.gsub(entry.case.text, "\n", " / ")), perLine),
			entry.case.info
		)
		entry.clone:Destroy()
	end
end

local viewport = workspace.CurrentCamera.ViewportSize
table.insert(lines, "")
table.insert(lines, string.format("Play window %.0fx%.0f. Failures: %d", viewport.X, viewport.Y, failures))
return table.concat(lines, "\n")
