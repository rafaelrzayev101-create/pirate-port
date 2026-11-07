-- Studio-only test panel: a status line and "reset profile". Not created
-- outside Studio (the server doesn't create DevRemotes there either).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Strings = require(ReplicatedStorage:WaitForChild("Shared").data.strings)
local State = require(script.Parent.Parent.State)
local Build = require(script.Parent.Build)
local Theme = require(script.Parent.Theme)
local Juice = require(script.Parent.Juice)

local make = Build.make

local DevPanel = {}

function DevPanel.init()
	if not RunService:IsStudio() then
		return
	end
	local devRemotes = ReplicatedStorage:WaitForChild("DevRemotes")
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	local status = make("TextLabel", {
		Name = "Status",
		Size = UDim2.new(1, -470, 1, 0),
		BackgroundTransparency = 1,
		TextColor3 = Theme.white,
		TextScaled = true,
		Font = Theme.fontBody,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = Strings.dev.title,
	})
	local resetButton = make("TextButton", {
		Name = "Reset",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 140, 1, 0),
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
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -292, 0, 0),
		Size = UDim2.new(0, 170, 1, 0),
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
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -146, 0, 0),
		Size = UDim2.new(0, 140, 1, 0),
		BackgroundColor3 = Theme.dev.test,
		TextColor3 = Theme.white,
		TextScaled = true,
		Font = Theme.fontBold,
		Text = Strings.hud.testReward,
	}, { Build.corner(8) })

	make("ScreenGui", {
		Name = "DevPanel",
		ResetOnSpawn = false,
		DisplayOrder = Theme.displayOrder.dev,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		Parent = playerGui,
	}, {
		make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 4),
			Size = UDim2.new(1, -24, 0, 44),
			BackgroundColor3 = Theme.dev.bar,
			BackgroundTransparency = 0.3,
		}, {
			Build.corner(8),
			make("UISizeConstraint", { MaxSize = Vector2.new(760, 44) }),
			status,
			forceButton,
			testButton,
			resetButton,
		}),
	})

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
