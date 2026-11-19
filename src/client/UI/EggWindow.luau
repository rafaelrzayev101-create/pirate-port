-- The egg opening ceremony (SPEC_ENGAGEMENT §6.1-6.2): the egg wobbles,
-- cracks in a flash of the rarity colour, then the find is revealed with
-- what it does and "NEW" if the catalog didn't have it. About 1.5 s in
-- total; "Пропустить" jumps straight to the find. Rarity cues: sound,
-- flash, camera zoom (rare+), shake (epic+); "Меньше вспышек" drops the
-- flash and the shake. Eggs opened in a row play one after another.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.logic.Items)
local Pets = require(Shared.logic.Pets)
local NumberFormat = require(Shared.logic.NumberFormat)
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local Strings = require(Shared.data.strings)
local State = require(script.Parent.Parent.State)
local Build = require(script.Parent.Build)
local Theme = require(script.Parent.Theme)
local Hud = require(script.Parent.Hud)
local Layout = require(script.Parent.Layout)
local ChestReveal = require(script.Parent.ChestReveal)
local Juice = require(script.Parent.Juice)
local ItemView = require(script.Parent.ItemView)

local make = Build.make

local EggWindow = {}

local WOBBLE_SECONDS = 0.8
-- The find card (its texts end at 176, the buttons sit at the bottom) and
-- the egg, which grows from EGG_SIZE to EGG_CRACK as it cracks. Layout.ceremony
-- places them below windowTop.
local CARD_WIDTH, CARD_HEIGHT = 340, 264
local EGG_SIZE = Vector2.new(120, 152)
local EGG_CRACK = Vector2.new(162, 200)
local SKIP_HEIGHT = 56
local CRACK_SECONDS = 0.4

-- The pets' opening speed (commit 5.3; cosmetic): the ceremony's wobble
-- and crack last 1 + it times shorter.
local function ceremonySpeed(): number
	local data = State.data
	return 1 + (if data ~= nil then Pets.openSpeed(data, items, config) else 0)
end

local overlay: Frame
local egg: Frame
local cardFrame: Frame
local cardTitle: TextLabel
local cardRarity: TextLabel
local cardEffect: TextLabel
local newBadge: TextLabel
local equipButton: TextButton
local soldLabel: TextLabel
local okButton: TextButton
local skipButton: TextButton
local queue: { { [string]: any } } = {}
local playing = false
local skipRequested = false
local doneListeners: { (event: { [string]: any }) -> () } = {}
local current: { [string]: any }? = nil

local RARITY_CUES = {
	common = { sound = "click", pitch = 1, flash = 0.15, zoom = 0, shake = false },
	uncommon = { sound = "click", pitch = 1.25, flash = 0.2, zoom = 0, shake = false },
	rare = { sound = "chime", pitch = 1, flash = 0.3, zoom = 6, shake = false },
	epic = { sound = "chord", pitch = 1, flash = 0.4, zoom = 8, shake = true },
	legendary = { sound = "fanfare", pitch = 1, flash = 0.5, zoom = 10, shake = true },
	mythic = { sound = "fanfare", pitch = 0.85, flash = 0.6, zoom = 12, shake = true },
	secret = { sound = "fanfare", pitch = 1.1, flash = 0.7, zoom = 14, shake = true },
}

local function reduceFlash(): boolean
	local data = State.data
	return data ~= nil and data.settings ~= nil and data.settings.reduceFlash == true
end

local function cameraCue(cue)
	local camera = workspace.CurrentCamera
	if camera == nil or cue.zoom == 0 then
		return
	end
	local fov = camera.FieldOfView
	local zoomIn = TweenService:Create(camera, TweenInfo.new(0.15), { FieldOfView = fov - cue.zoom })
	zoomIn:Play()
	task.delay(0.45, function()
		TweenService:Create(camera, TweenInfo.new(0.35), { FieldOfView = fov }):Play()
	end)
	if cue.shake and not reduceFlash() then
		task.spawn(function()
			local start = os.clock()
			while os.clock() - start < 0.1 do
				camera.CFrame *= CFrame.new((math.random() - 0.5) * 0.3, (math.random() - 0.5) * 0.3, 0)
				task.wait()
			end
		end)
	end
end

-- Waits `seconds` unless the player pressed "Пропустить".
local function waitUnlessSkipped(seconds: number)
	local start = os.clock()
	while os.clock() - start < seconds and not skipRequested do
		task.wait()
	end
end

local function reveal(event: { [string]: any })
	local def = items[event.itemId]
	local cue = RARITY_CUES[event.rarity] or RARITY_CUES.common
	local color = Theme.rarity[event.rarity] or Theme.text
	egg.Visible = false
	skipButton.Visible = false
	cardFrame.Visible = true
	cardFrame.BackgroundColor3 = color:Lerp(Theme.panel, 0.55)
	cardTitle.Text = ItemView.name(event.itemId)
	ItemView.paintVariant(cardTitle, event.itemId, event.variant)
	cardRarity.Text = ItemView.rarityName(event.rarity)
	cardRarity.TextColor3 = color
	cardEffect.Text = ItemView.effect(event.itemId, event.variant)
	newBadge.Visible = event.isNew == true
	local data = State.data
	local shipId = nil
	if data ~= nil and def ~= nil then
		-- A pet goes on the player (commit 5.3), anything else on a ship.
		shipId = if def.kind ~= Pets.KIND
			then Items.bestSlotAtDock(data, event.itemId, event.variant, config, items, State.gameNow())
			elseif Items.mergePlan(data, event.itemId, event.variant, config) ~= nil then nil
			else Pets.bestSlot(data, event.itemId, event.variant, config, items)
	end
	equipButton.Visible = shipId ~= nil and event.autoSold ~= true
	-- Auto-sold at the opening: the coins where "Надеть" would be.
	soldLabel.Visible = event.autoSold == true
	soldLabel.Text = string.format(Strings.eggs.autoSold, NumberFormat.short(event.soldCoins or 0))
	Juice.play(cue.sound, cue.pitch)
	Juice.flash(color, cue.flash)
	cameraCue(cue)
	cardFrame.Size = UDim2.fromOffset(CARD_WIDTH - 40, CARD_HEIGHT - 40)
	TweenService
		:Create(
			cardFrame,
			TweenInfo.new(0.25, Enum.EasingStyle.Back),
			{ Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT) }
		)
		:Play()
end

local function play(event: { [string]: any })
	-- Claim the screen first (chest cards wait while `playing`), then let
	-- a chest card already showing finish: never one over the other.
	playing = true
	while ChestReveal.isShowing() do
		task.wait(0.1)
	end
	current = event
	skipRequested = false
	overlay.Visible = true
	cardFrame.Visible = false
	egg.Visible = true
	egg.Rotation = 0
	egg.Size = UDim2.fromOffset(EGG_SIZE.X, EGG_SIZE.Y)
	egg.BackgroundColor3 = if event.eggId and string.find(event.eggId, "gold")
		then Theme.gold
		elseif event.eggId and string.find(event.eggId, "silver") then Theme.egg.silver
		else Theme.egg.basic
	skipButton.Visible = true

	-- 1. Wobble.
	local speed = ceremonySpeed()
	for step = 1, 4 do
		if skipRequested then
			break
		end
		TweenService
			:Create(egg, TweenInfo.new(WOBBLE_SECONDS / 4 / speed), { Rotation = if step % 2 == 1 then 14 else -14 })
			:Play()
		Juice.play("pop", 0.9 + step * 0.08)
		waitUnlessSkipped(WOBBLE_SECONDS / 4 / speed)
	end
	-- 2. Crack: the egg swells and bursts in the rarity colour.
	if not skipRequested then
		TweenService:Create(
			egg,
			TweenInfo.new(CRACK_SECONDS / speed),
			{ Size = UDim2.fromOffset(EGG_CRACK.X, EGG_CRACK.Y), Rotation = 0 }
		):Play()
		waitUnlessSkipped(CRACK_SECONDS / speed)
	end
	-- 3. Reveal.
	reveal(event)
end

local function finish()
	overlay.Visible = false
	local event = current
	current = nil
	playing = false
	if event ~= nil then
		for _, listener in doneListeners do
			task.spawn(listener, event)
		end
	end
	local nextEvent = table.remove(queue, 1)
	if nextEvent ~= nil then
		task.spawn(play, nextEvent)
	end
end

-- Called after a ceremony closes (the egg shop reopens itself).
function EggWindow.onDone(listener: (event: { [string]: any }) -> ())
	table.insert(doneListeners, listener)
end

function EggWindow.isPlaying(): boolean
	return playing
end

function EggWindow.init()
	local label = function(props)
		local base = {
			BackgroundTransparency = 1,
			Font = Theme.font,
			TextScaled = true,
			TextColor3 = Theme.text,
		}
		for key, value in props do
			base[key] = value
		end
		return make("TextLabel", base)
	end
	egg = make("Frame", {
		Name = "Egg",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(EGG_SIZE.X, EGG_SIZE.Y),
		BackgroundColor3 = Theme.egg.basic,
	}, {
		make("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		make("UIStroke", { Thickness = 4, Color = Theme.egg.stroke }),
	})
	-- Narrower by the variant mark's room on both sides (ItemView.paintVariant
	-- puts it just before the centred text; stage 4 plan, V2), so a long name
	-- scaled to the full width keeps its mark on the card.
	cardTitle = label({ Position = UDim2.fromOffset(48, 70), Size = UDim2.new(1, -96, 0, 56) })
	-- Narrower than the card: the NEW badge sits in the top-right corner.
	cardRarity = label({ Position = UDim2.fromOffset(86, 16), Size = UDim2.new(1, -172, 0, 40) })
	cardEffect = label({
		Name = "Effect",
		Position = UDim2.fromOffset(16, 136),
		Size = UDim2.new(1, -32, 0, 40),
		Font = Theme.fontBody,
		TextColor3 = Theme.gold,
	})
	newBadge = label({
		Name = "NewBadge",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 8),
		Size = UDim2.fromOffset(70, 34),
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.red,
		Text = Strings.eggs.new,
	})
	Build.corner(8).Parent = newBadge
	equipButton = Hud.button({
		Name = "Equip",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, -16),
		Size = UDim2.new(0.5, -24, 0, 56),
		BackgroundColor3 = Theme.green,
		Text = Strings.eggs.equip,
	})
	soldLabel = label({
		Name = "Sold",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 16, 1, -16),
		Size = UDim2.new(0.5, -24, 0, 56),
		TextColor3 = Theme.gold,
		Text = "",
	})
	soldLabel.Visible = false
	okButton = Hud.button({
		Name = "Ok",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -16, 1, -16),
		Size = UDim2.new(0.5, -24, 0, 56),
		BackgroundColor3 = Theme.blue,
		Text = Strings.eggs.ok,
	})
	cardFrame = make("Frame", {
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT),
		BackgroundColor3 = Theme.panel,
		Visible = false,
	}, {
		Build.corner(18),
		make("UIStroke", { Thickness = 4, Color = Theme.gold }),
		cardRarity,
		cardTitle,
		cardEffect,
		newBadge,
		equipButton,
		soldLabel,
		okButton,
	})
	skipButton = Hud.button({
		Name = "Skip",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromOffset(200, SKIP_HEIGHT),
		BackgroundColor3 = Theme.panelLight,
		Text = Strings.eggs.skip,
	})
	-- Short phone screens: shrink the card and the egg, never below 0.8 so
	-- the 56 px buttons stay above the 44 px minimum.
	local scale = make("UIScale", { Scale = 1 })
	overlay = make("Frame", {
		Name = "EggWindow",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.black,
		BackgroundTransparency = 0.35,
		Visible = false,
		Active = true,
		ZIndex = Theme.zIndex.egg,
		Parent = Hud.overlay,
	}, {
		-- The scale sits on the content, so the dark backdrop still covers
		-- the whole screen. The content starts at windowTop: the top row (the
		-- coins and the toast zone) stays clear of the card.
		make("Frame", {
			Name = "Content",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, Theme.windowTop),
			Size = UDim2.new(1, 0, 1, -(Theme.windowTop + Theme.edgeMargin)),
			BackgroundTransparency = 1,
		}, { egg, cardFrame, skipButton, scale }),
	})
	-- Layout.ceremony: one scale that fits the card into the area below
	-- windowTop (never below 0.8, so the buttons stay at least 44 px); the
	-- card centred, or held at the top; the egg above "Пропустить".
	local function fit()
		local layout = Layout.ceremony(overlay.AbsoluteSize.Y - Theme.windowTop - Theme.edgeMargin, {
			cardHeight = CARD_HEIGHT,
			eggCrackHeight = EGG_CRACK.Y,
			skipHeight = SKIP_HEIGHT,
			gap = Theme.gap,
			minScale = 0.8,
		})
		scale.Scale = layout.scale
		cardFrame.Position = UDim2.new(0.5, 0, 0, layout.cardCenter)
		egg.Position = UDim2.new(0.5, 0, 0, layout.eggCenter)
		skipButton.Position = UDim2.new(0.5, 0, 0, layout.skipTop)
	end
	fit()
	overlay:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	skipButton.Activated:Connect(function()
		skipRequested = true
	end)
	okButton.Activated:Connect(finish)
	equipButton.Activated:Connect(function()
		local event = current
		local data = State.data
		if event ~= nil and data ~= nil then
			local def = items[event.itemId]
			if def ~= nil and def.kind == Pets.KIND then
				local petSlot = Pets.bestSlot(data, event.itemId, event.variant, config, items)
				if petSlot ~= nil then
					State.send("Pet_Equip", petSlot, event.itemId, event.variant)
				end
			else
				local shipId, slotId =
					Items.bestSlotAtDock(data, event.itemId, event.variant, config, items, State.gameNow())
				if shipId ~= nil then
					State.send("Ship_Equip", shipId, slotId, event.itemId, event.variant)
				end
			end
		end
		finish()
	end)

	-- A chest that comes back during a ceremony shows its card after it.
	ChestReveal.setBlocker(function()
		return playing
	end)
	-- The book's reward waits for ceremonies, the eggs queued and the
	-- chest eggs still waiting for their chest (commit H).
	local chestEggsWaiting = 0
	ChestReveal.addBookBlocker(function()
		return playing or #queue > 0 or chestEggsWaiting > 0
	end)

	local function enqueue(event)
		if playing then
			table.insert(queue, event)
		else
			task.spawn(play, event)
		end
	end
	State.onEvent(function(event)
		if event.kind ~= "egg" then
			return
		end
		-- Eggs from a voyage chest open after the chest card. Their event
		-- comes before the chest's in the same sync, so wait a frame for the
		-- chest to register, then until its card has come and gone.
		if event.source == "chest" then
			chestEggsWaiting += 1
			task.spawn(function()
				task.wait()
				while ChestReveal.busy() do
					task.wait(0.1)
				end
				enqueue(event)
				chestEggsWaiting -= 1
			end)
		else
			enqueue(event)
		end
	end)
end

return EggWindow
