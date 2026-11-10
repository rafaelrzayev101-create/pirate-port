-- Play check through Studio's MCP (execute_luau on the Client), stage 3
-- part 5: the new texts read at 14 px or more, by substitution.
--   1. The live egg row of the furthest sea ("BasicEgg"): its line is
--      that sea's text -- seas 2+ «Детали корабля и экипаж», sea 1
--      «Мачты, паруса, пушки и экипаж» -- and fits at 14 px in the
--      label's own box; the other sea's text by substitution in the same
--      box; for the record, the lists the fix replaced (they wrapped into
--      two lines at 667 x 375) and the candidates' width at 14 px. The
--      run opens the panel first (it builds its rows when it opens).
--   2. The sea boss's bar «Сила в бою N / требование» (commit 5.2) in the
--      billboard's layout: 220 x (64 x 0.4) px, the boss name 220 x 32.
-- Each label's font size is found as TextScaled finds it (the largest
-- whose wrapped text fits, within the label's UITextSizeConstraint).
--   python3 tools/play/run_part5_texts.py
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Strings = require(Shared.data.strings)
local player = game:GetService("Players").LocalPlayer
local gui = player:WaitForChild("PlayerGui")
local Theme = require(player:WaitForChild("PlayerScripts"):FindFirstChild("Theme", true))

local MIN_TEXT = 14
-- The texts as the repo has them, if Studio's synced copy is older (a text
-- measure needs only the font).
local POWER_SEA = Strings.bosses.powerSea or "Сила в бою %s / %s"
local lines, failures = { "| Check | Box, px | Font size, px | Lines | OK |", "| --- | --- | --- | --- | --- |" }, 0

local function scaled(text: string, font: Enum.Font, width: number, height: number, low: number?, high: number?)
	local size = 1
	for s = high or 100, 1, -1 do
		local bounds = TextService:GetTextSize(text, s, font, Vector2.new(width, 1e5))
		if bounds.Y <= height + 0.5 and bounds.X <= width + 0.5 then
			size = s
			break
		end
	end
	size = math.max(size, low or 1)
	local bounds = TextService:GetTextSize(text, size, font, Vector2.new(width, 1e5))
	local count = math.max(1, math.floor(bounds.Y / size + 0.5))
	return size, count, bounds.Y <= height + 0.5
end

local function row(label: string, text: string, font, width: number, height: number, low: number?, high: number?)
	local size, count, fits = scaled(text, font, width, height, low, high)
	local ok = size >= MIN_TEXT and fits
	if not ok then
		failures += 1
	end
	table.insert(
		lines,
		string.format(
			"| %s «%s» | %dx%d | %d | %d | %s |",
			label,
			text,
			width,
			height,
			size,
			count,
			if ok then "PASS" else "FAIL"
		)
	)
end

-- 1. The live egg row: the furthest sea's basic egg keeps the name
-- "BasicEgg" (EggPanel). Its title names the sea; its line must be that
-- sea's text, measured in the label's own box.
local function info(label: string, text: string, detail: string)
	table.insert(lines, string.format("| %s «%s» | %s | -- | -- | info |", label, text, detail))
end
local window = gui:FindFirstChild("Windows") and gui.Windows:FindFirstChild("Eggs")
local rowFrame = window and window:FindFirstChild("BasicEgg", true)
local sample = rowFrame and rowFrame:FindFirstChild("Line")
if sample == nil or not sample:IsA("TextLabel") then
	table.insert(lines, "| the live egg row's Line label | -- | -- | -- | FAIL (no BasicEgg row: open the egg shop) |")
	failures += 1
else
	local title = rowFrame:FindFirstChildWhichIsA("TextLabel")
	local seaId = nil
	for eggId, name in Strings.eggs.names do
		if title ~= nil and name == title.Text then
			seaId = tonumber(string.match(eggId, "^egg_s(%d+)_basic$"))
		end
	end
	local shopLineSea = Strings.eggs.shopLineSea or "Детали корабля и экипаж"
	-- Seas 3+ (commit 5.3): pets too.
	local config = require(ReplicatedStorage.Shared.data.config)
	local shopLinePets = Strings.eggs.shopLinePets or "Детали, экипаж и питомцы"
	local expected = if seaId == nil
		then nil
		elseif seaId >= config.pets.slotsFromSea[1] then shopLinePets
		elseif seaId >= 2 then shopLineSea
		else Strings.eggs.shopLine
	local liveOk = seaId ~= nil and sample.Text == expected
	if not liveOk then
		failures += 1
	end
	table.insert(
		lines,
		string.format(
			"| live egg row of sea %s: its line is the sea's text | «%s» | -- | -- | %s |",
			tostring(seaId),
			sample.Text,
			if liveOk then "PASS" else "FAIL"
		)
	)
	local limit = sample:FindFirstChildOfClass("UITextSizeConstraint")
	local low, high = limit and limit.MinTextSize, limit and limit.MaxTextSize
	local width, height = math.floor(sample.AbsoluteSize.X), math.floor(sample.AbsoluteSize.Y)
	row("live egg row", sample.Text, sample.Font, width, height, low, high)
	-- The other seas' line, by substitution in the same box.
	for _, text in { shopLinePets, shopLineSea, Strings.eggs.shopLine } do
		if text ~= sample.Text then
			row("egg row", text, sample.Font, width, height, low, high)
		end
	end
	-- For the record (not counted): the lists the fix replaced, and the
	-- candidates' width at 14 px on one line.
	for _, text in
		{
			"Доски, мачты, паруса, двигатели, пушки и экипаж",
			"Доски, мачты, паруса, пушки и экипаж",
		}
	do
		local size, count = scaled(text, sample.Font, width, height, low, high)
		info("before the fix", text, string.format("%dx%d, %d px, %d lines", width, height, size, count))
	end
	for _, text in
		{
			"Детали корабля и экипаж",
			"Детали, экипаж и питомцы",
			"Детали, экипаж, капитаны, питомцы",
			"Детали, экипаж, капитаны и питомцы",
		}
	do
		local bounds = TextService:GetTextSize(text, MIN_TEXT, sample.Font, Vector2.new(1e5, 1e5))
		info(
			"candidate",
			text,
			string.format(
				"%d of %d px at %d px, %s",
				bounds.X,
				width,
				MIN_TEXT,
				if bounds.X <= width then "one line" else "too wide"
			)
		)
	end
end

-- 2. The sea boss's bar and name (BossView: billboard 220 x 64; name 0.5,
-- bar 0.4 of it).
for _, text in
	{
		string.format(POWER_SEA, "999.9K", "1.04M"),
		string.format(POWER_SEA, "1.04M", "1.04M"),
	}
do
	row("boss bar", text, Theme.font, 220, math.floor(64 * 0.4), nil, nil)
end
row("boss name", Strings.bosses.names.trading_flagship, Theme.font, 220, 32, nil, nil)

local viewport = workspace.CurrentCamera.ViewportSize
table.insert(lines, "")
table.insert(lines, string.format("Play window %.0fx%.0f. Failures: %d", viewport.X, viewport.Y, failures))
return table.concat(lines, "\n")
