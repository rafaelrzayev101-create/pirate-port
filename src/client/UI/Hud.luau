-- The HUD frame (SPEC_ENGAGEMENT §6.3): coins top-left, menu buttons on
-- the right, main actions bottom-right above the phone jump button, and a
-- single "next goal" bar at the bottom (GoalBar). Other UI modules add
-- their buttons through addButton/addAction instead of building frames.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local NumberFormat = require(ReplicatedStorage:WaitForChild("Shared").logic.NumberFormat)
local State = require(script.Parent.Parent.State)
local Build = require(script.Parent.Build)
local Theme = require(script.Parent.Theme)

local make = Build.make

local Hud = {}

Hud.gui = nil :: ScreenGui?
Hud.coinPanel = nil :: Frame?

local menuColumn: Frame
local actionRow: Frame
local coinsLabel: TextLabel
local shownCoins = 0
local coinValue = Instance.new("NumberValue")

-- Phones put the jump button bottom-right; actions sit above it there.
local function isTouchFirst(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

local function button(props: { [string]: any }): TextButton
	local base = {
		BackgroundColor3 = Theme.blue,
		TextColor3 = Theme.text,
		Font = Theme.font,
		TextScaled = true,
		AutoButtonColor = true,
	}
	for key, value in props do
		base[key] = value
	end
	local instance = make("TextButton", base, {
		Build.corner(12),
		make("UIStroke", { Thickness = 2, Color = Color3.fromRGB(0, 0, 0), Transparency = 0.6 }),
		make("UITextSizeConstraint", { MaxTextSize = 28 }),
		make("UIPadding", {
			PaddingLeft = UDim.new(0, 8),
			PaddingRight = UDim.new(0, 8),
			PaddingTop = UDim.new(0, 4),
			PaddingBottom = UDim.new(0, 4),
		}),
	})
	return instance
end
Hud.button = button

-- A menu button in the right column (64x64, above the 44 px minimum).
function Hud.addButton(id: string, text: string, order: number, onClick: () -> ()): TextButton
	local instance = button({
		Name = id,
		Text = text,
		LayoutOrder = order,
		Size = UDim2.fromOffset(72, 64),
		BackgroundColor3 = Theme.panelLight,
	})
	instance.Activated:Connect(onClick)
	instance.Parent = menuColumn
	return instance
end

-- A main action button in the bottom-right row.
function Hud.addAction(id: string, text: string, order: number, onClick: () -> ()): TextButton
	local instance = button({
		Name = id,
		Text = text,
		LayoutOrder = order,
		Size = UDim2.fromOffset(170, 60),
		BackgroundColor3 = Theme.green,
	})
	instance.Activated:Connect(onClick)
	instance.Parent = actionRow
	return instance
end

local function showCoins(value: number)
	coinsLabel.Text = NumberFormat.short(math.floor(value + 0.5))
end

function Hud.init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = make("ScreenGui", { Name = "Hud", ResetOnSpawn = false, DisplayOrder = 10, Parent = playerGui })
	Hud.gui = gui

	coinsLabel = make("TextLabel", {
		Name = "Amount",
		Position = UDim2.fromOffset(56, 0),
		Size = UDim2.new(1, -64, 1, 0),
		BackgroundTransparency = 1,
		Font = Theme.font,
		TextScaled = true,
		TextColor3 = Theme.gold,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "0",
	}, { make("UIStroke", { Thickness = 2, Transparency = 0.3 }) })
	local coinIcon = make("Frame", {
		Name = "CoinIcon",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 8, 0.5, 0),
		Size = UDim2.fromOffset(40, 40),
		BackgroundColor3 = Theme.gold,
	}, {
		Build.corner(20),
		make("UIStroke", { Thickness = 3, Color = Theme.goldDark }),
		make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.5, 0.5),
			BackgroundColor3 = Theme.goldDark,
		}, { Build.corner(10) }),
	})
	Hud.coinPanel = make("Frame", {
		Name = "Coins",
		Position = UDim2.fromOffset(12, 12),
		Size = UDim2.fromOffset(210, 56),
		BackgroundColor3 = Theme.panel,
		BackgroundTransparency = Theme.panelTransparency,
		Parent = gui,
	}, { Build.corner(14), coinIcon, coinsLabel })

	menuColumn = make("Frame", {
		Name = "Menu",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.45, 0),
		Size = UDim2.fromOffset(72, 300),
		BackgroundTransparency = 1,
		Parent = gui,
	}, {
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 10),
		}),
	})

	-- Up to four actions can show at once (fight, claim, send, sell): a
	-- grid growing from the bottom-right corner, left of the menu column,
	-- two per row on phones so it stays between the controls.
	local touch = isTouchFirst()
	local cell = if touch then Vector2.new(132, 52) else Vector2.new(170, 60)
	local perRow = if touch then 2 else 3
	actionRow = make("Frame", {
		Name = "Actions",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -96, 1, if touch then -150 else -84),
		Size = UDim2.fromOffset(perRow * cell.X + (perRow - 1) * 8, 2 * cell.Y + 8),
		BackgroundTransparency = 1,
		Parent = gui,
	}, {
		make("UIGridLayout", {
			CellSize = UDim2.fromOffset(cell.X, cell.Y),
			CellPadding = UDim2.fromOffset(8, 8),
			FillDirection = Enum.FillDirection.Horizontal,
			FillDirectionMaxCells = perRow,
			StartCorner = Enum.StartCorner.BottomRight,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	-- Counters glide to the new value over 0.25 s (SPEC_ENGAGEMENT §6.3).
	coinValue.Changed:Connect(showCoins)
	State.onChanged(function(data, keys, full)
		local target = data.coins or 0
		if full then
			shownCoins = target
			coinValue.Value = target
			showCoins(target)
		elseif keys.coins and target ~= shownCoins then
			shownCoins = target
			TweenService:Create(coinValue, TweenInfo.new(0.25, Enum.EasingStyle.Quad), { Value = target }):Play()
		end
	end)
end

return Hud
