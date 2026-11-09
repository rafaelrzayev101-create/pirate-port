-- Play check through Studio's MCP (execute_luau on the Client), stage 3
-- commit E: the bosses' texts read at 14 px or more, by substitution (a
-- live boss rests until the next UTC day once beaten).
--   1. The goal "Победи: <босс>" for every boss, always with its «В бой»
--      button, on clones of the goal bar's text label sized as GoalBar lays
--      it out (as tools/play/goal_lines.lua) for the Studio windows and the
--      phone width 667.
--   2. The chest card's title for every boss's chest and the small repeat
--      chest, with the longest coins line, on clones of the card's labels
--      (as tools/play/event_cards.lua).
--   3. The toasts (appeared, won, won again, the shortfall) with the
--      longest name and number, on clones of the toast label sized to the
--      toast zone of this window and of the phone (Layout.toastZone: 667
--      less the coin panel, the menu column and the gaps).
-- TextScaled wraps a long line, so TextBounds.Y of two lines of 12 px reads
-- 24: each label's font size is found as TextScaled finds it -- the largest
-- size whose wrapped text (TextService:GetTextSize at the label's inner
-- width) fits the inner height, within its UITextSizeConstraint -- and the
-- check is that size, not the text's height.
-- The clones are removed again; nothing in the game changes.
--   python3 tools/play/run_boss_texts.py
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local config = require(Shared.data.config)
local Strings = require(Shared.data.strings)
local NumberFormat = require(Shared.logic.NumberFormat)
local Economy = require(Shared.logic.Economy)
local player = game:GetService("Players").LocalPlayer
local gui = player:WaitForChild("PlayerGui")
local Theme = require(player:WaitForChild("PlayerScripts"):FindFirstChild("Theme", true))

local TextService = game:GetService("TextService")

local MIN_TEXT = 14
local lines, failures = { "| Check | Width, px | Font size, px | Lines | OK |", "| --- | --- | --- | --- | --- |" }, 0

-- The size TextScaled gives the label's text, and its line count.
local function scaledSize(label: TextLabel): (number, number)
	local width, height = label.AbsoluteSize.X, label.AbsoluteSize.Y
	local pad = label:FindFirstChildOfClass("UIPadding")
	if pad ~= nil then
		width -= pad.PaddingLeft.Offset + pad.PaddingRight.Offset
		height -= pad.PaddingTop.Offset + pad.PaddingBottom.Offset
	end
	local limit = label:FindFirstChildOfClass("UITextSizeConstraint")
	local size = 1
	for s = if limit then limit.MaxTextSize else 100, 1, -1 do
		local bounds = TextService:GetTextSize(label.Text, s, label.Font, Vector2.new(width, 1e5))
		if bounds.Y <= height + 0.5 and bounds.X <= width + 0.5 then
			size = s
			break
		end
	end
	if limit ~= nil then
		size = math.max(size, limit.MinTextSize)
	end
	local bounds = TextService:GetTextSize(label.Text, size, label.Font, Vector2.new(width, 1e5))
	return size, math.max(1, math.floor(bounds.Y / size + 0.5))
end
local pending = {}
local function measure(label: string, clone: TextLabel, width: number)
	table.insert(pending, { label = label, clone = clone, width = width })
end

local names = {}
for bossId, def in config.bosses do
	if def.seaId ~= nil then
		table.insert(names, { id = bossId, name = Strings.bosses.names[bossId] })
	end
end
table.sort(names, function(a, b)
	return utf8.len(a.name) > utf8.len(b.name)
end)
local longest = names[1].name

-- 1. The goal bar, with its button.
local bar = gui:FindFirstChild("GoalBar", true)
local text = bar and bar:FindFirstChild("Text", true) :: TextLabel?
if text == nil then
	table.insert(lines, "| the goal bar | -- | -- | FAIL |")
	failures += 1
else
	for _, window in { { "1437x561", 0.5 * 1437 }, { "1272x383", 0.5 * 1272 }, { "phone 667", 0.46 * 667 } } do
		local width = math.floor(window[2] - 24 - 128)
		for _, boss in names do
			local clone = text:Clone()
			clone.Size = UDim2.fromOffset(width, 24)
			clone.Text = string.format(Strings.goals.boss_sea, Strings.bosses.goalNames[boss.id] or boss.name)
			clone.Parent = text.Parent
			measure(`{window[1]}: «{clone.Text}» with «В бой»`, clone, width)
		end
	end
end

-- 2. The chest card.
local card = gui:FindFirstChild("ChestReveal", true)
local cardLabels = {}
if card ~= nil then
	for _, child in card:GetChildren() do
		if child:IsA("TextLabel") then
			table.insert(cardLabels, child)
		end
	end
	table.sort(cardLabels, function(a, b)
		return a.Position.Y.Offset < b.Position.Y.Offset
	end)
end
local cardWasVisible = card ~= nil and card.Visible
if #cardLabels < 2 then
	table.insert(lines, "| the chest card and its labels | -- | -- | FAIL |")
	failures += 1
else
	local most = config.voyage.offVoyageChestMinutes * Economy.incomePerMinute(7, config)
	local chests = { "boss_repeat_chest" }
	for _, boss in names do
		table.insert(chests, `{boss.id}_chest`)
	end
	for _, chestId in chests do
		local title = cardLabels[1]:Clone()
		title.Text = Strings.chests.names[chestId]
		title.Parent = cardLabels[1].Parent
		measure(`card title «{title.Text}»`, title, cardLabels[1].AbsoluteSize.X)
	end
	local coins = cardLabels[2]:Clone()
	coins.Text = string.format(Strings.chests.coins, NumberFormat.short(most))
	coins.Parent = cardLabels[2].Parent
	measure(`card line «{coins.Text}»`, coins, cardLabels[2].AbsoluteSize.X)
	card.Visible = true
end

-- 3. The toasts.
local toast = gui:FindFirstChild("Toast", true) :: TextLabel?
if toast == nil then
	table.insert(lines, "| the toast label | -- | -- | FAIL |")
	failures += 1
else
	local zone = Theme.toastZone
	local phone = 667 - (Theme.edgeMargin + Theme.coinPanelWidth + Theme.gap) - (Theme.edgeMargin + 72 + Theme.gap)
	local here = toast.Parent.AbsoluteSize.X
	local texts = {
		string.format(Strings.bosses.appearedSea, longest),
		string.format(Strings.bosses.wonSea, longest),
		string.format(Strings.bosses.wonAgain, longest),
		string.format(Strings.bosses.shortfallSea, NumberFormat.shortUp(162499)),
		Strings.refused.boss_rested,
	}
	for _, window in { { "this window", here }, { "phone 667", phone } } do
		local width = math.min(window[2], zone.maxWidth)
		for _, message in texts do
			local clone = toast:Clone()
			clone.Size = UDim2.fromOffset(width, zone.height)
			clone.Text = message
			clone.Visible = true
			clone.TextTransparency = 1
			clone.BackgroundTransparency = 1
			clone.Parent = toast.Parent
			measure(`{window[1]} toast «{message}»`, clone, width)
		end
	end
end

task.wait(0.4)
for _, entry in pending do
	local size, count = scaledSize(entry.clone)
	local ok = size >= MIN_TEXT and entry.clone.TextFits
	if not ok then
		failures += 1
	end
	table.insert(
		lines,
		string.format(
			"| %s | %d | %d | %d | %s |",
			entry.label,
			entry.width,
			size,
			count,
			if ok then "PASS" else "FAIL"
		)
	)
	entry.clone:Destroy()
end
if card ~= nil then
	card.Visible = cardWasVisible
end
local viewport = workspace.CurrentCamera.ViewportSize
table.insert(lines, "")
table.insert(
	lines,
	string.format(
		"Play window %.0fx%.0f. Failures: %d (the phone rows: a width substitution, not the emulator)",
		viewport.X,
		viewport.Y,
		failures
	)
)
return table.concat(lines, "\n")
