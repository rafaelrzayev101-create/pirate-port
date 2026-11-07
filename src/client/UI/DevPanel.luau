-- Studio-only test panel: a status line, the next voyage's forced event, a
-- reward preview and "reset profile", in a column at the bottom left. Not
-- created outside Studio (the server doesn't create DevRemotes there either).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Strings = require(ReplicatedStorage:WaitForChild("Shared").data.strings)
local State = require(script.Parent.Parent.State)
local Build = require(script.Parent.Build)
local Theme = require(script.Parent.Theme)
local Juice = require(script.Parent.Juice)
local Hud = require(script.Parent.Hud)

local make = Build.make

local DevPanel = {}

function DevPanel.init()
	if not RunService:IsStudio() then
		return
	end
	local devRemotes = ReplicatedStorage:WaitForChild("DevRemotes")
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	local sizes = Theme.devPanel
	local status = make("TextLabel", {
		Name = "Status",
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, sizes.statusHeight),
		BackgroundTransparency = 1,
		TextColor3 = Theme.white,
		TextScaled = true,
		Font = Theme.fontBody,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = Strings.dev.title,
	})
	local resetButton = make("TextButton", {
		Name = "Reset",
		LayoutOrder = 4,
		Size = UDim2.new(1, 0, 0, sizes.buttonHeight),
		BackgroundColor3 = Theme.dev.reset,
		TextColor3 = Theme.white,
		TextScaled = true,
		Font = Theme.fontBold,
		Text = Strings.dev.reset,
	}, { Build.corner(8) })

	local FORCED =
		{ "wooden_chest", "silver_chest", "gold_chest", "cursed_chest", "golden_mutation", "rainbow_mutation" }
	local forcedIndex = 0
	local forceButton = make("TextButton", {
		Name = "ForceEvent",
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, sizes.buttonHeight),
		BackgroundColor3 = Theme.dev.force,
		TextColor3 = Theme.white,
		TextScaled = true,
		Font = Theme.fontBold,
		Text = string.format(Strings.hud.forceEvent, "—"),
	}, { Build.corner(8) })
	forceButton.Activated:Connect(function()
		forcedIndex = forcedIndex % #FORCED + 1
		local outcome = FORCED[forcedIndex]
		forceButton.Text = string.format(Strings.hud.forceEvent, outcome)
		-- A local, not a parenthesised call on its own line: Luau would read
		-- "(...)" there as calling the previous line's result.
		local event = devRemotes:WaitForChild("Dev_ForceEvent") :: RemoteEvent
		event:FireServer(outcome)
	end)

	local testButton = make("TextButton", {
		Name = "TestReward",
		LayoutOrder = 3,
		Size = UDim2.new(1, 0, 0, sizes.buttonHeight),
		BackgroundColor3 = Theme.dev.test,
		TextColor3 = Theme.white,
		TextScaled = true,
		Font = Theme.fontBold,
		Text = Strings.hud.testReward,
	}, { Build.corner(8) })

	-- A column at the bottom left, above the goal bar, under all of the
	-- game's UI (Theme.displayOrder): out of the toast zone. A 44 px "Dev"
	-- button under it folds and unfolds it.
	local columnHeight = sizes.statusHeight + 3 * sizes.buttonHeight + 3 * Theme.gap + 2 * Theme.gap
	local toggle = make("TextButton", {
		Name = "DevToggle",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, Theme.edgeMargin, 1, -Theme.windowBottom),
		Size = UDim2.fromOffset(Theme.minTouch, Theme.minTouch),
		BackgroundColor3 = Theme.dev.bar,
		TextColor3 = Theme.white,
		TextScaled = true,
		Font = Theme.fontBold,
		Text = "Dev",
	}, { Build.corner(8) })
	local column = make("Frame", {
		Name = "Column",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, Theme.edgeMargin, 1, -(Theme.windowBottom + Theme.minTouch + Theme.gap)),
		Size = UDim2.fromOffset(Theme.coinPanelWidth, columnHeight),
		BackgroundColor3 = Theme.dev.bar,
		BackgroundTransparency = 0.3,
	}, {
		Build.corner(8),
		make("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, Theme.gap),
		}),
		make("UIPadding", {
			PaddingLeft = UDim.new(0, Theme.gap),
			PaddingRight = UDim.new(0, Theme.gap),
			PaddingTop = UDim.new(0, Theme.gap),
			PaddingBottom = UDim.new(0, Theme.gap),
		}),
		status,
		forceButton,
		testButton,
		resetButton,
	})
	local gui = make("ScreenGui", {
		Name = "DevPanel",
		ResetOnSpawn = false,
		DisplayOrder = Theme.displayOrder.dev,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		Parent = playerGui,
	}, { column, toggle })
	-- Folded or unfolded by hand from then on.
	local manual = false
	toggle.Activated:Connect(function()
		manual = true
		column.Visible = not column.Visible
	end)
	-- Unfolded when the column fits between the left column and the goal
	-- bar (PC), folded when it would cover the HUD (phones).
	local leftColumn = Hud.leftColumn :: Frame
	local function fits(): boolean
		local below = leftColumn.AbsolutePosition.Y + leftColumn.AbsoluteSize.Y - gui.AbsolutePosition.Y
		local room = gui.AbsoluteSize.Y - Theme.windowBottom - Theme.minTouch - Theme.gap - below - Theme.gap
		return room >= columnHeight
	end
	local function refit()
		if not manual then
			column.Visible = fits()
		end
	end
	refit()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit)
	leftColumn:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit)

	-- Client-only preview of the reward feedback; changes no data.
	testButton.Activated:Connect(function()
		Juice.coins(math.random(20, 400))
	end)

	resetButton.Activated:Connect(function()
		local event = devRemotes:WaitForChild("Dev_ResetProfile") :: RemoteEvent
		event:FireServer()
	end)

	State.onChanged(function(data)
		status.Text = string.format(
			" %s · монеты %d · игра %dс · шаг %d",
			Strings.dev.title,
			data.coins or 0,
			data.stats and data.stats.playSeconds or 0,
			data.flags and data.flags.onboardingStep or 0
		)
	end)
end

return DevPanel
