--# selene: allow(global_usage) -- `shared` carries the check between MCP calls
-- Play check through Studio's MCP (execute_luau on the Client), stage 3
-- commit J («Мастер коллекции»), by steps (the runner
-- run_catalog_master_check.py does the rest):
--   "start"    keeps the synced profile and its events in shared.ppMaster,
--              a timeline of the chest card's title every 0.05 s, and the
--              chat's messages (TextChatService.MessageReceived);
--   "rows"     the track's rows found of section %SEA%, and the next ones
--              not found yet of the variants %VARIANTS% (at most %COUNT%),
--              as "found|total|id.variant,...";
--   "mainrows" the same for the main track's counted rows;
--   "state"    version, coins, the catalog keys, the catalog_reward events
--              (track sea pct coins cosmetic), the cosmetics, the secret
--              records;
--   "world"    on the player's ships: the flag's tier, colour, material,
--              its marks (shown, sizes, the margin on the thin axis), the
--              figurehead's tier and two colour samples 0.3 s apart; the
--              title over the head: text, colour, tier, TextFits;
--   "chat"     the chat's messages since %SINCE%, the Hud's LastChat, the
--              toast's text;
--   "texts"    the texts at the phone's width (667 x 375; a width
--              substitution, as boss_texts.lua): the banner with a 20
--              character name and the longest sea, the cards of seas 2, 4,
--              6 and the secret's, the book's lines, every title at 18 px
--              within the 460 px board.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local TextService = game:GetService("TextService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared.logic.Catalog)
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local Strings = require(Shared.data.strings)
local player = game:GetService("Players").LocalPlayer
local gui = player:WaitForChild("PlayerGui")
local Theme = require(player:WaitForChild("PlayerScripts"):FindFirstChild("Theme", true))
local STEP = "%STEP%"
local SEA = tonumber("%SEA%") or 1
local SINCE = tonumber("%SINCE%") or 0
local COUNT = tonumber("%COUNT%") or 0
local VARIANTS = "%VARIANTS%"
local MIN_TEXT = 14

if STEP == "start" then
	local old = shared.ppMaster
	if old ~= nil then
		old.running = false
		for _, connection in old.connections do
			connection:Disconnect()
		end
	end
	local pp = { data = nil, events = {}, timeline = {}, chat = {}, running = true, connections = {} }
	shared.ppMaster = pp
	table.insert(
		pp.connections,
		ReplicatedStorage.Remotes.State_Sync.OnClientEvent:Connect(function(payload)
			if payload.full or pp.data == nil then
				pp.data = {}
			end
			for key, value in payload.changed do
				pp.data[key] = value
			end
			for _, event in payload.events do
				table.insert(pp.events, { at = os.clock(), event = event })
			end
		end)
	)
	table.insert(
		pp.connections,
		TextChatService.MessageReceived:Connect(function(message)
			table.insert(pp.chat, { at = os.clock(), text = message.Text })
		end)
	)
	task.spawn(function()
		local last = ""
		while pp.running do
			local overlay = gui:FindFirstChild("Overlay")
			local chest = overlay and overlay:FindFirstChild("ChestReveal", true) :: GuiObject?
			local title = chest and chest:FindFirstChildWhichIsA("TextLabel")
			local now = if chest and chest.Visible and title then title.Text else "-"
			if now ~= last then
				table.insert(pp.timeline, { at = os.clock(), what = now })
				last = now
			end
			task.wait(0.05)
		end
	end)
	ReplicatedStorage.DevRemotes.Dev_Resync:FireServer()
	return tostring(os.clock())
end

local pp = shared.ppMaster
local data = pp and pp.data
if data == nil then
	return "FAIL: no synced profile"
end

local function rowsOf(inTrack: (any, string) -> boolean, progress: (any, number) -> (number, number))
	local found, total = progress(data, SEA)
	local wanted = {}
	for variant in string.gmatch(VARIANTS, "%a+") do
		wanted[variant] = true
	end
	local list = {}
	for _, row in Catalog.rows(SEA, items, config) do
		if #list >= COUNT then
			break
		end
		local def = items[row.itemId]
		if wanted[row.variant] and inTrack(def, row.variant) and not Catalog.has(data, row.itemId, row.variant) then
			table.insert(list, `{row.itemId}.{row.variant}`)
		end
	end
	return string.format("%d|%d|%s", found, total, table.concat(list, ","))
end

if STEP == "rows" then
	return rowsOf(function(def, variant)
		return Catalog.inMaster(def, variant, config)
	end, function(d, seaId)
		return Catalog.masterProgress(d, seaId, items, config)
	end)
end

if STEP == "mainrows" then
	return rowsOf(function(def, variant)
		return Catalog.counted(def, variant, config)
	end, function(d, seaId)
		return Catalog.progress(d, seaId, items, config)
	end)
end

if STEP == "state" then
	local keys, rewards, cosmetics, secrets = {}, {}, {}, {}
	for key in data.rewards or {} do
		if string.sub(key, 1, 8) == "catalog_" then
			table.insert(keys, key)
		end
	end
	table.sort(keys)
	for _, entry in pp.events do
		local event = entry.event
		if event.kind == "catalog_reward" then
			table.insert(
				rewards,
				string.format(
					"%s s%d %s %d %s",
					tostring(event.track),
					event.seaId,
					if event.pct then `{event.pct}%` else "-",
					event.coins or 0,
					tostring(event.cosmetic)
				)
			)
		end
	end
	for kind, list in data.cosmetics or {} do
		for seaKey in list do
			table.insert(cosmetics, `{kind}:{seaKey}`)
		end
	end
	table.sort(cosmetics)
	for seaKey, record in data.catalogSecrets or {} do
		table.insert(secrets, `{seaKey}:{record.itemId}.{record.variant}@{record.at}`)
	end
	table.sort(secrets)
	return string.format(
		"%d|%d|%s|%s|%s|%s",
		data.version or -1,
		data.coins,
		table.concat(keys, ","),
		table.concat(rewards, ";"),
		table.concat(cosmetics, ","),
		table.concat(secrets, ",")
	)
end

local function myBoats(): { Model }
	for _, candidate in workspace.Port.Plots:GetChildren() do
		if candidate:GetAttribute("OwnerUserId") == player.UserId then
			local boats = candidate:FindFirstChild("Boats")
			return if boats then boats:GetChildren() :: any else {}
		end
	end
	return {}
end

if STEP == "world" then
	local parts = {}
	for _, model in myBoats() do
		local flag = model:FindFirstChild("Flag", true) :: BasePart?
		local rim = model:FindFirstChild("FlagMarkRim", true) :: BasePart?
		local mark = model:FindFirstChild("FlagMark", true) :: BasePart?
		local figure = model:FindFirstChild("Figurehead", true) :: BasePart?
		local marks = "no marks"
		if flag and rim and mark then
			local thin = math.min(flag.Size.X, flag.Size.Y, flag.Size.Z)
			local rimThin = math.min(rim.Size.X, rim.Size.Y, rim.Size.Z)
			local markThin = math.min(mark.Size.X, mark.Size.Y, mark.Size.Z)
			marks = string.format(
				"marks shown %s/%s, margin %.3f/%.3f, mark %s",
				tostring(rim.Transparency < 1),
				tostring(mark.Transparency < 1),
				(rimThin - thin) / 2,
				(markThin - rimThin) / 2,
				tostring(mark.Color)
			)
		end
		local colorA = figure and figure.Color
		task.wait(0.3)
		local colorB = figure and figure.Color
		table.insert(
			parts,
			string.format(
				"%s flag %s/%s colour %s %s, %s; figurehead %s/%s shown %s, changes %s",
				model.Name,
				tostring(flag and flag:GetAttribute("CatalogTier")),
				tostring(flag and flag:GetAttribute("CatalogSea")),
				if flag then tostring(flag.Color) else "-",
				if flag then flag.Material.Name else "-",
				marks,
				tostring(figure and figure:GetAttribute("CatalogTier")),
				tostring(figure and figure:GetAttribute("CatalogSea")),
				tostring(figure ~= nil and figure.Transparency < 1),
				tostring(colorA ~= nil and colorA ~= colorB)
			)
		)
	end
	local head = player.Character and player.Character:FindFirstChild("Head")
	local board = head and head:FindFirstChild("CatalogTitle") :: BillboardGui?
	local label = board and board:FindFirstChild("Text") :: TextLabel?
	if label and board then
		local first = label.TextColor3
		task.wait(0.3)
		table.insert(
			parts,
			string.format(
				"title «%s» tier %s colour %s changes %s fits %s %d px",
				label.Text,
				tostring(board:GetAttribute("Tier")),
				tostring(label.TextColor3),
				tostring(first ~= label.TextColor3),
				tostring(label.TextFits),
				label.TextSize
			)
		)
	else
		table.insert(parts, "title none")
	end
	return table.concat(parts, "\n")
end

if STEP == "chat" then
	local texts = {}
	for _, entry in pp.chat do
		if entry.at >= SINCE then
			table.insert(texts, entry.text)
		end
	end
	local hud = gui:FindFirstChild("Hud")
	local toast = gui:FindFirstChild("Toast", true) :: TextLabel?
	return string.format(
		"chat [%s] | LastChat «%s» | toast «%s» shown %s",
		table.concat(texts, " / "),
		tostring(hud and hud:GetAttribute("LastChat")),
		if toast then toast.Text else "-",
		tostring(toast ~= nil and toast.Visible)
	)
end

if STEP == "timeline" then
	local parts = {}
	for _, entry in pp.timeline do
		if entry.at >= SINCE then
			table.insert(parts, string.format("%.1f card=%s", entry.at - SINCE, entry.what))
		end
	end
	return table.concat(parts, "\n")
end

if STEP == "texts" then
	local lines, failures = {}, 0
	-- The size TextScaled gives the label's text, and its lines (as
	-- boss_texts.lua).
	local function scaledSize(label: TextLabel): (number, number)
		if not label.TextScaled then
			local bounds =
				TextService:GetTextSize(label.Text, label.TextSize, label.Font, Vector2.new(label.AbsoluteSize.X, 1e5))
			return label.TextSize, math.max(1, math.floor(bounds.Y / label.TextSize + 0.5))
		end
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
	local function measure(what: string, clone: TextLabel, maxLines: number?)
		table.insert(pending, { what = what, clone = clone, maxLines = maxLines })
	end
	-- 1. The banner in the phone's toast zone.
	local toast = gui:FindFirstChild("Toast", true) :: TextLabel?
	local name20 = "Абвгдеёжзийклмнопрст"
	if toast ~= nil then
		local zone = Theme.toastZone
		local phone = 667 - (Theme.edgeMargin + Theme.coinPanelWidth + Theme.gap) - (Theme.edgeMargin + 72 + Theme.gap)
		local clone = toast:Clone()
		clone.Size = UDim2.fromOffset(math.min(phone, zone.maxWidth), zone.height)
		clone.Text = string.format(Strings.announce.masterBanner, name20, Strings.seaNames[4])
		clone.Visible = true
		clone.TextTransparency = 1
		clone.BackgroundTransparency = 1
		clone.Parent = toast.Parent
		measure(`phone banner «{clone.Text}» ({math.min(phone, zone.maxWidth)} px)`, clone, 2)
	else
		table.insert(lines, "| the toast label | -- | -- | FAIL |")
		failures += 1
	end
	-- 2. The card's title and line: the master's 100% of seas 2, 4, 6 and
	-- the secret's; the card is not scaled on a phone (Layout.chestScale:
	-- 375 / 180 and 667 / 360 above 1).
	local card = gui:FindFirstChild("ChestReveal", true)
	local labels = {}
	for _, child in (if card then card:GetChildren() else {}) do
		if child:IsA("TextLabel") then
			table.insert(labels, child)
		end
	end
	table.sort(labels, function(a, b)
		return a.Position.Y.Offset < b.Position.Y.Offset
	end)
	local wasVisible = card ~= nil and card.Visible
	if #labels < 2 then
		table.insert(lines, "| the chest card's labels | -- | -- | FAIL |")
		failures += 1
	else
		local catalog = Strings.catalog
		for _, seaId in { 2, 4, 6 } do
			local title = labels[1]:Clone()
			title.Text = string.format(catalog.masterReward, Strings.seaNames[seaId], 100)
			title.Parent = labels[1].Parent
			measure(`card «{title.Text}»`, title)
			local secret = labels[1]:Clone()
			secret.Text = string.format(catalog.secretReward, Strings.seaNames[seaId])
			secret.Parent = labels[1].Parent
			measure(`card «{secret.Text}»`, secret)
			for _, text in
				{
					catalog.masterFlag,
					catalog.masterFigurehead,
					string.format(catalog.rewardTitle, catalog.masterTitles[seaId]),
					string.format(catalog.rewardTitle, catalog.secretTitles[seaId]),
				}
			do
				local line = labels[2]:Clone()
				line.Text = text
				line.Parent = labels[2].Parent
				measure(`card line «{text}»`, line)
			end
		end
		card.Visible = true
	end
	-- 3. The book's lines at the phone's width (the panel 0.9 x 667, the
	-- content 24 px less, a line 8 px less).
	local book = gui:FindFirstChild("Windows") and gui.Windows:FindFirstChild("Catalog")
	for _, name in { "Counted", "Master", "MasterCounted" } do
		local label = book and book:FindFirstChild(name, true) :: TextLabel?
		if label == nil then
			table.insert(lines, `| the book's line {name} (open the book first) | -- | -- | FAIL |`)
			failures += 1
		else
			local width = 0.9 * 667 - 24 - 8
			local bounds = TextService:GetTextSize(label.Text, label.TextSize, label.Font, Vector2.new(width, 1e5))
			local ok = label.TextSize >= MIN_TEXT and label.AutomaticSize == Enum.AutomaticSize.Y
			failures += if ok then 0 else 1
			table.insert(
				lines,
				string.format(
					"| phone book «%s» | %d | %d | %d | %s |",
					label.Text,
					width,
					label.TextSize,
					math.max(1, math.floor(bounds.Y / label.TextSize + 0.5)),
					if ok then "PASS" else "FAIL"
				)
			)
		end
	end
	-- 4. Every title at 18 px (GothamBold) within the 460 px board.
	for _, list in { "titles", "masterTitles", "secretTitles" } do
		for seaId = 1, config.launchLastSea do
			local text = Strings.catalog[list][seaId]
			local bounds = TextService:GetTextSize(text, 18, Enum.Font.GothamBold, Vector2.new(1e5, 1e5))
			local ok = bounds.X <= 460
			failures += if ok then 0 else 1
			table.insert(
				lines,
				string.format(
					"| title «%s» | 460 | 18 | %d px wide | %s |",
					text,
					bounds.X,
					if ok then "PASS" else "FAIL"
				)
			)
		end
	end
	task.wait(0.4)
	for _, entry in pending do
		local size, count = scaledSize(entry.clone)
		local ok = size >= MIN_TEXT and entry.clone.TextFits and (entry.maxLines == nil or count <= entry.maxLines)
		failures += if ok then 0 else 1
		table.insert(
			lines,
			string.format(
				"| %s | %d | %d | %d | %s |",
				entry.what,
				entry.clone.AbsoluteSize.X,
				size,
				count,
				if ok then "PASS" else "FAIL"
			)
		)
		entry.clone:Destroy()
	end
	if card ~= nil then
		card.Visible = wasVisible
	end
	table.insert(lines, `failures {failures}`)
	return table.concat(lines, "\n")
end
return "unknown step"
