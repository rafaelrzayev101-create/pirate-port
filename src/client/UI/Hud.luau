-- The HUD frame (SPEC_ENGAGEMENT §6.3): coins top-left, menu buttons on
-- the right, main actions bottom-right above the phone jump button, and a
-- single "next goal" bar at the bottom (GoalBar). Other UI modules add
-- their buttons through addButton/addAction instead of building frames.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local NumberFormat = require(ReplicatedStorage:WaitForChild("Shared").logic.NumberFormat)
local State = require(script.Parent.Parent.State)
local Build = require(script.Parent.Build)
local Theme = require(script.Parent.Theme)
local Layout = require(script.Parent.Layout)

local make = Build.make

local Hud = {}

Hud.gui = nil :: ScreenGui?
-- Windows (Panel) live in their own ScreenGui above the HUD; ceremonies
-- (egg, chest) and Juice effects in the overlay above windows.
Hud.windows = nil :: ScreenGui?
Hud.overlay = nil :: ScreenGui?
Hud.coinPanel = nil :: Frame?
-- The left column under the coins: the warehouse, then the boosts.
Hud.leftColumn = nil :: Frame?
Hud.menuColumn = nil :: Frame?

local menuColumn: Frame
local menuButtons: { TextButton } = {}
local touch = false
-- Action buttons that repeat a goal-bar action, by goal action kind.
local actionsByKind: { [string]: TextButton } = {}
local actionListeners: { () -> () } = {}
local openWindow: GuiObject? = nil
local suppressed: { [string]: boolean? } = {}
local windowConnections: { RBXScriptConnection } = {}
local actionsChangePending = false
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
		make("UIStroke", { Thickness = 2, Color = Theme.black, Transparency = 0.6 }),
		make("UITextSizeConstraint", { MaxTextSize = 28 }),
		make("UIPadding", {
			PaddingLeft = UDim.new(0, Theme.buttonPadding.x),
			PaddingRight = UDim.new(0, Theme.buttonPadding.x),
			PaddingTop = UDim.new(0, Theme.buttonPadding.y),
			PaddingBottom = UDim.new(0, Theme.buttonPadding.y),
		}),
	})
	return instance
end
Hud.button = button

-- The Studio warning of a column too tall, once a session (the column is
-- refitted on every screen size change).
local warnedMenuFit = false

local function menuButtonHeight(): number
	return if touch then Theme.menuButtonHeightTouch else Theme.menuButtonHeight
end

-- Every menu button gets the width of the longest label at one fixed text
-- size, so "Инвентарь" is as readable as "Верфь" (no TextScaled shrinking).
-- On touch devices the column stands just above the jump button instead of
-- at mid-height, so it never covers it; on a short phone its gap shrinks
-- so the column stays inside the safe area (Layout.menuGap). The column is
-- sized for every button, hidden ones too, and fills from the top: a
-- button hidden at the end («Питомцы» before the first pet) moves no other.
local function fitMenuColumn()
	local height = menuButtonHeight()
	local width = 72
	for _, menuButton in menuButtons do
		local size = TextService:GetTextSize(menuButton.Text, Theme.menuTextSize, Theme.font, Vector2.new(1000, height))
		width = math.max(width, math.ceil(size.X) + 2 * Theme.menuButtonPadding)
	end
	local count = #menuButtons
	local screen = (Hud.gui :: ScreenGui).AbsoluteSize
	local jump = Theme.touchJump
	local jumpTop = if math.min(screen.X, screen.Y) <= jump.smallScreenMax then jump.smallTop else jump.bigTop
	local room = if touch then screen.Y - (jumpTop + Theme.gap) - Theme.edgeMargin else screen.Y - 2 * Theme.edgeMargin
	local gap = Layout.menuGap(count, height, room, Theme.menuGap, Theme.menuGapMin)
	if gap == nil then
		gap = Theme.menuGapMin
		if RunService:IsStudio() and not warnedMenuFit then
			warnedMenuFit = true
			warn(`[Hud] {count} menu buttons don't fit {room} px even with a {gap} px gap`)
		end
	end
	local list = menuColumn:FindFirstChildOfClass("UIListLayout")
	if list ~= nil then
		list.Padding = UDim.new(0, gap)
	end
	menuColumn.Size = UDim2.fromOffset(width, math.max(0, count * height + (count - 1) * gap))
	for _, menuButton in menuButtons do
		menuButton.Size = UDim2.fromOffset(width, height)
	end
	if touch then
		menuColumn.AnchorPoint = Vector2.new(1, 1)
		menuColumn.Position = UDim2.new(1, -Theme.edgeMargin, 1, -(jumpTop + Theme.gap))
	else
		menuColumn.AnchorPoint = Vector2.new(1, 0.5)
		menuColumn.Position = UDim2.new(1, -Theme.edgeMargin, 0.45, 0)
	end
	-- The action grid stays left of the column.
	actionRow.Position = UDim2.new(1, -(width + 2 * Theme.edgeMargin), 1, actionRow.Position.Y.Offset)
end

-- Batched with task.defer, so several changes in one step re-lay the goal
-- bar once. The grid may move its cells later than that; their
-- AbsolutePosition signals (and the window's) fire this again then.
local function fireActionsChanged()
	if actionsChangePending then
		return
	end
	actionsChangePending = true
	task.defer(function()
		actionsChangePending = false
		for _, listener in actionListeners do
			listener()
		end
	end)
end

local function overlaps(a: GuiObject, b: GuiObject): boolean
	local aMin, bMin = a.AbsolutePosition, b.AbsolutePosition
	local aMax, bMax = aMin + a.AbsoluteSize, bMin + b.AbsoluteSize
	return aMin.X < bMax.X and bMin.X < aMax.X and aMin.Y < bMax.Y and bMin.Y < aMax.Y
end

-- A menu button in the right column, pinned to the safe area's right edge.
-- `icon` (an id from Theme.icons) shows above the label; "" or nil shows
-- the label alone.
function Hud.addButton(id: string, text: string, order: number, onClick: () -> (), icon: string?): TextButton
	local height = menuButtonHeight()
	local instance = button({
		Name = id,
		Text = text,
		LayoutOrder = order,
		Size = UDim2.fromOffset(72, height),
		BackgroundColor3 = Theme.panelLight,
		TextScaled = false,
		TextSize = Theme.menuTextSize,
	})
	local padding = instance:FindFirstChildOfClass("UIPadding")
	if padding ~= nil then
		padding.PaddingLeft = UDim.new(0, Theme.menuButtonPadding)
		padding.PaddingRight = UDim.new(0, Theme.menuButtonPadding)
	end
	if icon ~= nil and icon ~= "" then
		-- Icon on top, label below, inside the button's vertical padding.
		local size = math.min(Theme.iconSize, height - 2 * Theme.buttonPadding.y - Theme.menuTextSize - 2)
		make("ImageLabel", {
			Name = "Icon",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0),
			Size = UDim2.fromOffset(size, size),
			BackgroundTransparency = 1,
			Image = icon,
			ScaleType = Enum.ScaleType.Fit,
			Parent = instance,
		})
		instance.TextYAlignment = Enum.TextYAlignment.Bottom
	end
	instance.Activated:Connect(onClick)
	instance.Parent = menuColumn
	table.insert(menuButtons, instance)
	fitMenuColumn()
	return instance
end

-- A main action button in the bottom-right row. `goalKind` names the
-- goal-bar action it repeats (send, claim, fight): while it is shown, the
-- goal bar hides its own button (one action, one place on screen).
function Hud.addAction(id: string, text: string, order: number, onClick: () -> (), goalKind: string?): TextButton
	local instance = button({
		Name = id,
		Text = text,
		LayoutOrder = order,
		Size = UDim2.fromOffset(170, 60),
		BackgroundColor3 = Theme.green,
	})
	instance.Activated:Connect(onClick)
	instance.Parent = actionRow
	if goalKind ~= nil then
		actionsByKind[goalKind] = instance
	end
	-- Any button showing, hiding or moving (the grid re-lays its cells)
	-- re-lays the goal bar's button, so the two never show together and a
	-- button under a window always has its twin in the goal bar.
	instance:GetPropertyChangedSignal("Visible"):Connect(fireActionsChanged)
	instance:GetPropertyChangedSignal("AbsolutePosition"):Connect(fireActionsChanged)
	return instance
end

-- Whether a bottom-right action button for this goal action kind is shown
-- and reachable: visible and not under an open window (on phones a window
-- covers the whole row; on a short desktop viewport it can cover cells).
function Hud.isActionShown(goalKind: string): boolean
	local instance = actionsByKind[goalKind]
	if instance == nil or not instance.Visible then
		return false
	end
	return openWindow == nil or not overlaps(instance, openWindow)
end

-- While a window offers an action itself (the away window's "Забрать
-- всё"), neither the HUD nor the goal bar shows that action.
function Hud.suppress(goalKind: string, on: boolean)
	if (suppressed[goalKind] == true) ~= on then
		suppressed[goalKind] = if on then true else nil
		fireActionsChanged()
	end
end

function Hud.isSuppressed(goalKind: string): boolean
	return suppressed[goalKind] == true
end

-- Called when any HUD action button shows, hides or moves, or a window
-- opens, closes, moves or resizes.
function Hud.onActionsChanged(listener: () -> ())
	table.insert(actionListeners, listener)
end

-- Panel reports the open window's frame, or nil when none is open.
function Hud.setWindowOpen(frame: GuiObject?)
	if frame == openWindow then
		return
	end
	for _, connection in windowConnections do
		connection:Disconnect()
	end
	table.clear(windowConnections)
	openWindow = frame
	if frame ~= nil then
		table.insert(windowConnections, frame:GetPropertyChangedSignal("AbsolutePosition"):Connect(fireActionsChanged))
		table.insert(windowConnections, frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(fireActionsChanged))
	end
	fireActionsChanged()
end

-- ScreenGui settings shared by every HUD layer: sibling z-order (children
-- always draw above their parent) and the core-UI safe area.
function Hud.screenGui(name: string, displayOrder: number, parent: Instance): ScreenGui
	return make("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		DisplayOrder = displayOrder,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		Parent = parent,
	})
end

local function showCoins(value: number)
	coinsLabel.Text = NumberFormat.short(math.floor(value + 0.5))
end

function Hud.init()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = Hud.screenGui("Hud", Theme.displayOrder.hud, playerGui)
	Hud.gui = gui
	Hud.windows = Hud.screenGui("Windows", Theme.displayOrder.windows, playerGui)
	Hud.overlay = Hud.screenGui("Overlay", Theme.displayOrder.overlay, playerGui)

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
	-- The coin: its icon image if Theme.icons has one, else a drawn coin.
	local coinIcon = if Theme.icons.coin ~= ""
		then make("ImageLabel", {
			Name = "CoinIcon",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 8, 0.5, 0),
			Size = UDim2.fromOffset(40, 40),
			BackgroundTransparency = 1,
			Image = Theme.icons.coin,
			ScaleType = Enum.ScaleType.Fit,
		})
		else make("Frame", {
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
		Position = UDim2.fromOffset(Theme.edgeMargin, Theme.edgeMargin),
		Size = UDim2.fromOffset(Theme.coinPanelWidth, Theme.coinPanelHeight),
		BackgroundColor3 = Theme.panel,
		BackgroundTransparency = Theme.panelTransparency,
		Parent = gui,
	}, { Build.corner(14), coinIcon, coinsLabel })
	Hud.leftColumn = make("Frame", {
		Name = "LeftColumn",
		Position = UDim2.fromOffset(Theme.edgeMargin, Theme.windowTop),
		Size = UDim2.fromOffset(Theme.coinPanelWidth, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = gui,
	}, {
		make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, Theme.gap) }),
	})

	touch = isTouchFirst()
	menuColumn = make("Frame", {
		Name = "Menu",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -Theme.edgeMargin, 0.45, 0),
		Size = UDim2.fromOffset(72, 0),
		BackgroundTransparency = 1,
		Parent = gui,
	}, {
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			VerticalAlignment = Enum.VerticalAlignment.Top,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, Theme.menuGap),
		}),
	})
	Hud.menuColumn = menuColumn

	-- Up to four actions can show at once (fight, claim, send, sell): a
	-- grid growing from the bottom-right corner, left of the menu column,
	-- two per row on phones so it stays between the controls.
	local cell = if touch then Vector2.new(132, 52) else Vector2.new(170, 60)
	local perRow = if touch then 2 else 3
	actionRow = make("Frame", {
		Name = "Actions",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -(72 + 2 * Theme.edgeMargin), 1, if touch then -150 else -84),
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

	-- The column follows the screen (orientation, emulator device), and so
	-- does what a window covers.
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		fitMenuColumn()
		fireActionsChanged()
	end)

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

-- Touch-first device (phone, tablet): the menu column stands above the
-- jump button and the toast zone stops before it.
function Hud.isTouch(): boolean
	return touch
end

return Hud
