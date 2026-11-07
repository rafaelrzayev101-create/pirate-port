-- Feedback for every reward (GAME_DESIGN §12, SPEC_ENGAGEMENT §6.3-6.5):
-- a sound, a screen flash and a floating number. Repeated rewards climb a
-- pentatonic scale (up to 8 steps, back to the root after 3 s of quiet).
-- "Меньше вспышек" (settings.reduceFlash) turns the flash off.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NumberFormat = require(Shared.logic.NumberFormat)
local sounds = require(Shared.data.sounds)
local Strings = require(Shared.data.strings)
local State = require(script.Parent.Parent.State)
local Build = require(script.Parent.Build)
local Theme = require(script.Parent.Theme)
local Hud = require(script.Parent.Hud)

local make = Build.make

local Juice = {}

-- Semitones of the major pentatonic scale, eight steps.
local PENTATONIC = { 0, 2, 4, 7, 9, 12, 14, 16 }
local SERIES_RESET_SECONDS = 3
local BIG_GAIN_SHARE = 0.25 -- a gain of 25%+ of the balance gets the big style

local templates: { [string]: Sound } = {}
local seriesStep = 0
local lastSeriesAt = -math.huge
local flashFrame: Frame
local popupLayer: Frame
local toastLabel: TextLabel
local toastToken = 0

local function settings(): { [string]: any }
	local data = State.data
	return if data ~= nil and data.settings ~= nil then data.settings else {}
end

-- Plays a sound from data/sounds at an optional pitch multiplier.
function Juice.play(name: string, pitch: number?)
	local template = templates[name]
	if template == nil then
		return
	end
	local sound = template:Clone()
	sound.PlaybackSpeed = template.PlaybackSpeed * (pitch or 1)
	sound.Volume = template.Volume * (settings().sfxVolume or 0.8)
	sound.Parent = SoundService
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
end

-- Next step of the reward series as a pitch multiplier.
function Juice.seriesPitch(): number
	local now = os.clock()
	if now - lastSeriesAt > SERIES_RESET_SECONDS then
		seriesStep = 0
	end
	lastSeriesAt = now
	seriesStep = math.min(seriesStep + 1, #PENTATONIC)
	return 2 ^ (PENTATONIC[seriesStep] / 12)
end

function Juice.flash(color: Color3?, strength: number?)
	if settings().reduceFlash then
		return
	end
	flashFrame.BackgroundColor3 = color or Theme.white
	flashFrame.BackgroundTransparency = 1 - (strength or 0.35)
	TweenService:Create(flashFrame, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 }):Play()
end

-- A number that floats up from the coin counter and fades.
function Juice.popup(text: string, color: Color3?, big: boolean?)
	local coinPanel = Hud.coinPanel :: Frame
	-- Relative to the popup layer, so screen insets (phone notches, top bar)
	-- don't shift it away from the counter.
	local start = coinPanel.AbsolutePosition
		- popupLayer.AbsolutePosition
		+ Vector2.new(coinPanel.AbsoluteSize.X + 8, 4)
	local label = make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(start.X, start.Y),
		Size = UDim2.fromOffset(if big then 220 else 150, if big then 56 else 38),
		Font = Theme.font,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = color or Theme.gold,
		Text = text,
		Parent = popupLayer,
	}, { make("UIStroke", { Thickness = if big then 3 else 2, Transparency = 0.2 }) })
	local rise = TweenInfo.new(if big then 1.2 else 0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(label, rise, { Position = UDim2.fromOffset(start.X, start.Y + 40), TextTransparency = 1 })
		:Play()
	local labelStroke = label:FindFirstChildOfClass("UIStroke") :: UIStroke
	TweenService:Create(labelStroke, rise, { Transparency = 1 }):Play()
	task.delay(rise.Time + 0.1, function()
		label:Destroy()
	end)
end

-- One coin gain: popup, climbing coin sound, flash. Big style when the gain
-- is at least BIG_GAIN_SHARE of the balance before it.
function Juice.coins(amount: number)
	if amount <= 0 then
		return
	end
	local balance = (State.data and State.data.coins or 0) - amount
	local big = amount >= BIG_GAIN_SHARE * math.max(1, balance)
	Juice.popup(`+{NumberFormat.short(amount)}`, Theme.gold, big)
	Juice.play("coin", Juice.seriesPitch())
	Juice.flash(Theme.gold, if big then 0.45 else 0.2)
end

-- A short message at the top of the screen (game refusals, hints).
function Juice.toast(text: string)
	toastToken += 1
	local token = toastToken
	toastLabel.Text = text
	toastLabel.Visible = true
	toastLabel.TextTransparency = 0
	task.delay(2.2, function()
		if token == toastToken then
			TweenService:Create(toastLabel, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
		end
	end)
end

-- Server events (PlayerData.pushEvent) that are rewards or refusals.
local function onEvent(event: { [string]: any })
	if event.kind == "coins" then
		Juice.coins(event.amount)
	elseif event.kind == "refused" then
		local text = Strings.refused[event.reason]
		if text ~= nil then
			Juice.toast(text)
		end
	end
end

function Juice.init()
	for name, def in sounds do
		local sound = Instance.new("Sound")
		sound.Name = name
		sound.SoundId = def.id
		sound.Volume = def.volume or 0.5
		sound.PlaybackSpeed = def.speed or 1
		templates[name] = sound
	end

	local gui = Hud.overlay :: ScreenGui
	flashFrame = make("Frame", {
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = Theme.zIndex.flash,
		Active = false,
		Parent = gui,
	})
	popupLayer = make("Frame", {
		Name = "Popups",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = Theme.zIndex.popups,
		Active = false,
		Parent = gui,
	})
	toastLabel = make("TextLabel", {
		Name = "Toast",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 64),
		Size = UDim2.fromOffset(420, 40),
		BackgroundTransparency = 1,
		Font = Theme.font,
		TextScaled = true,
		TextColor3 = Theme.text,
		Visible = false,
		ZIndex = Theme.zIndex.toast,
		Parent = gui,
	}, { make("UIStroke", { Thickness = 2, Transparency = 0.1 }) })
	State.onEvent(onEvent)
end

return Juice
