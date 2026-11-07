-- The single "next goal" bar at the bottom of the screen
-- (SPEC_ENGAGEMENT §2, §6.3): exactly one goal at a time. Pulses from 80%
-- progress; at 100% its action button lights up. When the bottom-right
-- action row already shows the same action (send, claim, fight), the bar
-- keeps its text and hides its button: one action, one place on screen,
-- and main actions belong bottom-right (§6.6).

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Build = require(script.Parent.Build)
local Theme = require(script.Parent.Theme)
local Hud = require(script.Parent.Hud)

local make = Build.make

local GoalBar = {}

export type Goal = {
	id: string,
	text: string,
	progress: number?, -- 0..1; nil hides the bar fill
	valueText: string?, -- e.g. "570 / 1K"
	actionText: string?,
	actionKind: string?, -- Onboarding action kind, to spot a HUD duplicate
	onAction: (() -> ())?,
}

local frame: Frame
local label: TextLabel
local valueLabel: TextLabel
local fill: Frame
local track: Frame
local stroke: UIStroke
local actionButton: TextButton
local current: Goal? = nil
local pulseTween: Tween? = nil
local layoutAction: (goal: Goal) -> ()

local function setPulse(on: boolean)
	if on and pulseTween == nil then
		stroke.Transparency = 0
		local tween = TweenService:Create(
			stroke,
			TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Transparency = 0.8 }
		)
		pulseTween = tween
		tween:Play()
	elseif not on and pulseTween ~= nil then
		pulseTween:Cancel()
		pulseTween = nil
		stroke.Transparency = 0.8
	end
end

function GoalBar.init()
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	label = make("TextLabel", {
		Name = "Text",
		Position = UDim2.fromOffset(12, 4),
		Size = UDim2.new(1, -24, 0, 24),
		BackgroundTransparency = 1,
		Font = Theme.font,
		TextScaled = true,
		TextColor3 = Theme.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
	})
	fill = make("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.gold }, {
		Build.corner(7),
	})
	valueLabel = make("TextLabel", {
		Name = "Value",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Theme.font,
		TextScaled = true,
		TextColor3 = Theme.text,
		Text = "",
		ZIndex = 2,
	}, { make("UIStroke", { Thickness = 1.5, Transparency = 0.2 }) })
	track = make("Frame", {
		Name = "Track",
		Position = UDim2.fromOffset(12, 32),
		Size = UDim2.new(1, -24, 0, 18),
		BackgroundColor3 = Theme.track,
	}, { Build.corner(7), fill, valueLabel })
	actionButton = Hud.button({
		Name = "Action",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(120, 48),
		BackgroundColor3 = Theme.disabled,
		Visible = false,
		Text = "",
	})
	stroke = make("UIStroke", { Thickness = 3, Color = Theme.gold, Transparency = 0.8 })
	frame = make("Frame", {
		Name = "GoalBar",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.new(if touch then 0.46 else 0.5, 0, 0, Theme.goalBarHeight),
		BackgroundColor3 = Theme.panel,
		BackgroundTransparency = Theme.panelTransparency,
		Visible = false,
		Parent = Hud.gui,
	}, {
		Build.corner(14),
		stroke,
		make("UISizeConstraint", {
			MinSize = Vector2.new(280, Theme.goalBarHeight),
			MaxSize = Vector2.new(640, Theme.goalBarHeight),
		}),
		label,
		track,
		actionButton,
	})
	actionButton.Activated:Connect(function()
		if current ~= nil and current.onAction ~= nil then
			current.onAction()
		end
	end)
	Hud.onActionsChanged(function()
		if current ~= nil then
			layoutAction(current)
		end
	end)
end

-- The action button, hidden while the HUD shows the same action.
function layoutAction(goal: Goal)
	local duplicate = goal.actionKind ~= nil
		and (Hud.isActionShown(goal.actionKind) or Hud.isSuppressed(goal.actionKind))
	local hasAction = goal.actionText ~= nil and not duplicate
	actionButton.Visible = hasAction
	actionButton.Text = goal.actionText or ""
	local rightInset = if hasAction then 140 else 12
	label.Size = UDim2.new(1, -12 - rightInset, 0, 24)
	track.Size = UDim2.new(1, -12 - rightInset, 0, 18)
end

-- Shows `goal`, or hides the bar when nil.
function GoalBar.set(goal: Goal?)
	current = goal
	if goal == nil then
		frame.Visible = false
		setPulse(false)
		return
	end
	frame.Visible = true
	label.Text = goal.text
	layoutAction(goal)

	local progress = goal.progress
	track.Visible = progress ~= nil
	valueLabel.Text = goal.valueText or ""
	if progress ~= nil then
		local clamped = math.clamp(progress, 0, 1)
		TweenService:Create(fill, TweenInfo.new(0.25), { Size = UDim2.fromScale(clamped, 1) }):Play()
		setPulse(clamped >= 0.8 and clamped < 1)
		actionButton.BackgroundColor3 = if clamped >= 1 then Theme.gold else Theme.disabled
		actionButton.TextColor3 = if clamped >= 1 then Theme.textOnGold else Theme.text
	else
		setPulse(false)
		actionButton.BackgroundColor3 = Theme.green
		actionButton.TextColor3 = Theme.text
	end
end

return GoalBar
