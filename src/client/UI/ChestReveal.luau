-- Shows what a chest held, after the return ceremony's crates (the chest
-- comes last, SPEC_ENGAGEMENT §6.4) and never under an egg ceremony. Coins
-- from the chest pop with the card; eggs from it play their own ceremony
-- after the card (EggWindow waits for ChestReveal.busy()).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NumberFormat = require(Shared.logic.NumberFormat)
local Strings = require(Shared.data.strings)
local State = require(script.Parent.Parent.State)
local Build = require(script.Parent.Build)
local Theme = require(script.Parent.Theme)
local Hud = require(script.Parent.Hud)
local Juice = require(script.Parent.Juice)
local Layout = require(script.Parent.Layout)
local ItemView = require(script.Parent.ItemView)

local make = Build.make

local ChestReveal = {}

-- Seconds from the unload to the chest card: the crates' ride.
ChestReveal.DELAY_SECONDS = 4.5
-- Seconds the card stays on screen.
ChestReveal.SHOW_SECONDS = 3

-- The card's full size (it grows into it from 5/6).
local CARD_WIDTH, CARD_HEIGHT = 360, 180
local CHEST_COLORS = Theme.chests
local CHEST_SOUNDS = {
	wooden_chest = "chime",
	silver_chest = "chord",
	gold_chest = "fanfare",
	cursed_chest = "fanfare",
	old_crab_chest = "fanfare",
	monkey_find = "fanfare",
	giant_oyster = "fanfare",
	caravan = "fanfare",
	cave_chest = "fanfare",
	golden_galleon = "fanfare",
	northern_lights = "fanfare",
}
-- The card line of a granted boost, by its kind.
local BOOST_LINES = {
	luck = Strings.chests.luck,
	coins = Strings.chests.coinsBoost,
	caravan = Strings.chests.caravan,
	aurora = Strings.chests.aurora,
}

local card: Frame
local titleLabel: TextLabel
local linesLabel: TextLabel
local token = 0

local function describe(parts: { any }): string
	local lines = {}
	for _, part in parts do
		if part.kind == "coins" then
			table.insert(lines, string.format(Strings.chests.coins, NumberFormat.short(part.amount)))
		elseif part.kind == "egg" then
			table.insert(lines, string.format(Strings.chests.egg, ItemView.title(part.itemId, "normal")))
		elseif part.kind == "item" then
			local name = ItemView.title(part.itemId, part.variant or "normal")
			table.insert(
				lines,
				if (part.count or 1) > 1 then string.format(Strings.chests.items, name, part.count) else name
			)
		elseif part.kind == "line" then
			-- A ready line (the book's cosmetics and title, commit H).
			table.insert(lines, part.text)
		elseif part.kind == "boost" then
			-- A departures boost (the aurora) prints its departures, a timed one its minutes.
			local amount = if part.departures ~= nil then part.departures else part.durationMinutes
			table.insert(lines, string.format(BOOST_LINES[part.boost], part.mult, amount))
		end
	end
	return table.concat(lines, "\n")
end

-- Shows the card now (ChestReveal.queue decides when). Returns nothing; the
-- card hides itself.
function ChestReveal.show(chestId: string, parts: { any })
	token += 1
	local mine = token
	local color = CHEST_COLORS[chestId] or Theme.gold
	titleLabel.Text = Strings.chests.names[chestId] or chestId
	titleLabel.TextColor3 = color
	linesLabel.Text = describe(parts)
	card.Visible = true
	card.Size = UDim2.fromOffset(CARD_WIDTH * 5 / 6, CARD_HEIGHT * 5 / 6)
	TweenService
		:Create(card, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT) })
		:Play()
	Juice.play(CHEST_SOUNDS[chestId] or "chime")
	Juice.flash(color, 0.35)
	for _, part in parts do
		if part.kind == "coins" then
			Juice.coins(part.amount)
		end
	end
	task.delay(ChestReveal.SHOW_SECONDS, function()
		if mine == token then
			card.Visible = false
		end
	end)
end

-- Whether a chest card is on screen.
function ChestReveal.isShowing(): boolean
	return card ~= nil and card.Visible
end

-- Cards waiting to show, in order: the one way any chest card reaches the
-- screen (voyage chests, the crab's chest, the seas' first-entry events).
-- One at a time, never during an egg ceremony.
local waiting: { { chestId: string, parts: { any }, at: number } } = {}
local working = false
-- While this returns true the next card waits (EggWindow sets it: a chest
-- that comes back during an egg ceremony shows after it, not under it).
local blocker: () -> boolean = function()
	return false
end

-- A card is coming or on screen. Eggs from the same chest wait for this
-- (their event arrives before the chest's, in the same sync).
function ChestReveal.busy(): boolean
	return #waiting > 0 or ChestReveal.isShowing()
end

function ChestReveal.setBlocker(isBlocked: () -> boolean)
	blocker = isBlocked
end

-- Queues a chest card to show `delaySeconds` from now, after any card
-- before it and outside egg ceremonies.
function ChestReveal.queue(chestId: string, parts: { any }, delaySeconds: number)
	table.insert(waiting, { chestId = chestId, parts = parts, at = os.clock() + delaySeconds })
	if working then
		return
	end
	working = true
	task.spawn(function()
		while #waiting > 0 do
			local entry = waiting[1]
			while os.clock() < entry.at or blocker() or ChestReveal.isShowing() do
				task.wait(0.1)
			end
			table.remove(waiting, 1)
			-- A bad card must not stall the queue (and every egg behind it).
			local ok, err = pcall(ChestReveal.show, entry.chestId, entry.parts)
			if not ok then
				warn(`[ChestReveal] card for {entry.chestId} failed: {err}`)
			end
		end
		working = false
	end)
end

-- The book's section rewards (commit H) wait in a queue of their own:
-- after every chest card and its eggs, egg ceremonies and boss fights, so
-- a reward never shows before the find it came with. Chest eggs keep
-- waiting for chest cards only (no wait on this queue: no deadlock).
local bookWaiting: { { title: string, parts: { any }, at: number } } = {}
local bookWorking = false
local bookBlockers: { () -> boolean } = {}
local BOOK_DELAY_SECONDS = 0.6

function ChestReveal.addBookBlocker(isBlocked: () -> boolean)
	table.insert(bookBlockers, isBlocked)
end

-- A book card is coming or on screen (the away window waits for it too).
function ChestReveal.bookBusy(): boolean
	return #bookWaiting > 0 or bookWorking
end

local function bookBlocked(): boolean
	if ChestReveal.busy() or blocker() then
		return true
	end
	for _, isBlocked in bookBlockers do
		if isBlocked() then
			return true
		end
	end
	return false
end

-- Shows a card with its own title (the book's reward).
local function showTitled(title: string, parts: { any })
	token += 1
	local mine = token
	titleLabel.Text = title
	titleLabel.TextColor3 = Theme.gold
	linesLabel.Text = describe(parts)
	card.Visible = true
	card.Size = UDim2.fromOffset(CARD_WIDTH * 5 / 6, CARD_HEIGHT * 5 / 6)
	TweenService
		:Create(card, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT) })
		:Play()
	Juice.play("chime", 1.15)
	Juice.flash(Theme.gold, 0.3)
	for _, part in parts do
		if part.kind == "coins" then
			Juice.coins(part.amount)
		end
	end
	task.delay(ChestReveal.SHOW_SECONDS, function()
		if mine == token then
			card.Visible = false
		end
	end)
end

function ChestReveal.queueBook(title: string, parts: { any })
	table.insert(bookWaiting, { title = title, parts = parts, at = os.clock() + BOOK_DELAY_SECONDS })
	if bookWorking then
		return
	end
	bookWorking = true
	task.spawn(function()
		while #bookWaiting > 0 do
			local entry = bookWaiting[1]
			while os.clock() < entry.at or bookBlocked() or ChestReveal.isShowing() do
				task.wait(0.1)
			end
			table.remove(bookWaiting, 1)
			local ok, err = pcall(showTitled, entry.title, entry.parts)
			if not ok then
				warn(`[ChestReveal] book card failed: {err}`)
			end
			-- Its time on screen before the next one.
			while ChestReveal.isShowing() do
				task.wait(0.1)
			end
		end
		bookWorking = false
	end)
end

function ChestReveal.init()
	titleLabel = make("TextLabel", {
		Position = UDim2.fromOffset(16, 12),
		Size = UDim2.new(1, -32, 0, 48),
		BackgroundTransparency = 1,
		Font = Theme.font,
		TextScaled = true,
		Text = "",
	}, { make("UIStroke", { Thickness = 2, Transparency = 0.2 }) })
	linesLabel = make("TextLabel", {
		Position = UDim2.fromOffset(16, 66),
		Size = UDim2.new(1, -32, 1, -78),
		BackgroundTransparency = 1,
		Font = Theme.fontBody,
		TextScaled = true,
		TextColor3 = Theme.text,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = "",
	})
	-- The card is centred in the window area (below the top row and its
	-- toast zone, above the goal bar) and shrinks only if it does not fit.
	local area = make("Frame", {
		Name = "ChestArea",
		Position = UDim2.fromOffset(0, Theme.windowTop),
		Size = UDim2.new(1, 0, 1, -(Theme.windowTop + Theme.windowBottom)),
		BackgroundTransparency = 1,
		Active = false,
		ZIndex = Theme.zIndex.chest,
		Parent = Hud.overlay,
	})
	local fitScale = make("UIScale", { Scale = 1 })
	card = make("Frame", {
		Name = "ChestReveal",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT),
		BackgroundColor3 = Theme.panel,
		Visible = false,
		ZIndex = Theme.zIndex.chest,
		Parent = area,
	}, { Build.corner(16), make("UIStroke", { Thickness = 4, Color = Theme.gold }), titleLabel, linesLabel, fitScale })
	local function fit()
		local size = area.AbsoluteSize
		fitScale.Scale = Layout.chestScale(size.X, size.Y, CARD_WIDTH, CARD_HEIGHT)
	end
	fit()
	area:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	State.onEvent(function(event)
		if event.kind == "chest" then
			ChestReveal.queue(event.chest, event.parts or {}, ChestReveal.DELAY_SECONDS)
		elseif event.kind == "catalog_reward" then
			local catalog = Strings.catalog
			local seaName = Strings.seaNames[event.seaId] or ""
			-- The master's track and the secret title pay no coins (commit J):
			-- no coins line on their cards.
			local parts: { any } = {}
			if (event.coins or 0) > 0 then
				table.insert(parts, { kind = "coins", amount = event.coins })
			end
			-- The threshold's cosmetic (commits I and J).
			local cosmetic = event.cosmetic
			local function title(list: string)
				local text = catalog[list] and catalog[list][event.seaId] or ""
				table.insert(parts, { kind = "line", text = string.format(catalog.rewardTitle, text) })
			end
			if cosmetic == "flags" then
				table.insert(parts, { kind = "line", text = catalog.rewardFlag })
			elseif cosmetic == "titles" or cosmetic == "masterTitles" or cosmetic == "secretTitles" then
				title(cosmetic)
			elseif cosmetic == "figureheads" then
				table.insert(parts, { kind = "line", text = catalog.rewardFigurehead })
			elseif cosmetic == "masterFlags" then
				table.insert(parts, { kind = "line", text = catalog.masterFlag })
			elseif cosmetic == "masterFigureheads" then
				table.insert(parts, { kind = "line", text = catalog.masterFigurehead })
			end
			local heading = if event.track == "master"
				then string.format(catalog.masterReward, seaName, event.pct or 0)
				elseif event.track == "secret" then string.format(catalog.secretReward, seaName)
				else string.format(catalog.reward, seaName, event.pct or 0)
			ChestReveal.queueBook(heading, parts)
		elseif event.kind == "cargo" and event.mutation ~= nil then
			Juice.toast(if event.mutation == "gold" then Strings.chests.golden else Strings.chests.rainbow)
			Juice.play("chord", if event.mutation == "gold" then 1 else 1.2)
		end
	end)
end

return ChestReveal
