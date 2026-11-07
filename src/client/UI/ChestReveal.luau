-- Shows what a chest held, after the return ceremony's crates (the chest
-- comes last, SPEC_ENGAGEMENT §6.4). Coins from the chest pop with the
-- card; eggs from it play their own ceremony right after.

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
local ItemView = require(script.Parent.ItemView)

local make = Build.make

local ChestReveal = {}

-- Seconds from the unload to the chest card: the crates' ride.
ChestReveal.DELAY_SECONDS = 4.5

local CHEST_COLORS = {
	wooden_chest = Color3.fromRGB(150, 104, 62),
	silver_chest = Color3.fromRGB(200, 205, 215),
	gold_chest = Theme.gold,
	cursed_chest = Color3.fromRGB(120, 60, 160),
	old_crab_chest = Color3.fromRGB(220, 90, 60),
}
local CHEST_SOUNDS = {
	wooden_chest = "chime",
	silver_chest = "chord",
	gold_chest = "fanfare",
	cursed_chest = "fanfare",
	old_crab_chest = "fanfare",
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
		elseif part.kind == "boost" then
			local format = if part.boost == "luck" then Strings.chests.luck else Strings.chests.coinsBoost
			table.insert(lines, string.format(format, part.mult, part.durationMinutes))
		end
	end
	return table.concat(lines, "\n")
end

-- Shows the card now. Returns nothing; the card hides itself.
function ChestReveal.show(chestId: string, parts: { any })
	token += 1
	local mine = token
	local color = CHEST_COLORS[chestId] or Theme.gold
	titleLabel.Text = Strings.chests.names[chestId] or chestId
	titleLabel.TextColor3 = color
	linesLabel.Text = describe(parts)
	card.Visible = true
	card.Size = UDim2.fromOffset(300, 150)
	TweenService:Create(card, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(360, 180) }):Play()
	Juice.play(CHEST_SOUNDS[chestId] or "chime")
	Juice.flash(color, 0.35)
	for _, part in parts do
		if part.kind == "coins" then
			Juice.coins(part.amount)
		end
	end
	task.delay(3, function()
		if mine == token then
			card.Visible = false
		end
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
	card = make("Frame", {
		Name = "ChestReveal",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.35),
		Size = UDim2.fromOffset(360, 180),
		BackgroundColor3 = Theme.panel,
		Visible = false,
		ZIndex = 30,
		Parent = Hud.overlay,
	}, { Build.corner(16), make("UIStroke", { Thickness = 4, Color = Theme.gold }), titleLabel, linesLabel })

	State.onEvent(function(event)
		if event.kind == "chest" then
			task.delay(ChestReveal.DELAY_SECONDS, ChestReveal.show, event.chest, event.parts or {})
		elseif event.kind == "cargo" and event.mutation ~= nil then
			Juice.toast(if event.mutation == "gold" then Strings.chests.golden else Strings.chests.rainbow)
			Juice.play("chord", if event.mutation == "gold" then 1 else 1.2)
		end
	end)
end

return ChestReveal
