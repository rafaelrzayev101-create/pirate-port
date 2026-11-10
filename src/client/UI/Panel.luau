-- Windows. Only one is open at a time: opening a panel closes the
-- previous one (SPEC_ENGAGEMENT §6.6: one screen, one task; windows never
-- stack). They are opaque, live in the Windows ScreenGui above the HUD and
-- fit between the top HUD row and the goal bar, which stays visible.

local Build = require(script.Parent.Build)
local Theme = require(script.Parent.Theme)
local Hud = require(script.Parent.Hud)

local make = Build.make

local Panel = {}

export type PanelHandle = {
	frame: Frame,
	content: ScrollingFrame,
	title: TextLabel,
	isOpen: () -> boolean,
	open: () -> (),
	close: () -> (),
}

local openPanel: PanelHandle? = nil

function Panel.create(name: string, titleText: string, closeText: string, onClose: (() -> ())?): PanelHandle
	local title = make("TextLabel", {
		Name = "Title",
		Position = UDim2.fromOffset(16, 8),
		Size = UDim2.new(1, -150, 0, 40),
		BackgroundTransparency = 1,
		Font = Theme.font,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.text,
		Text = titleText,
	})
	local closeButton = Hud.button({
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 8),
		Size = UDim2.fromOffset(120, 48),
		BackgroundColor3 = Theme.red,
		Text = closeText,
	})
	local content = make("ScrollingFrame", {
		Name = "Content",
		Position = UDim2.fromOffset(12, 64),
		Size = UDim2.new(1, -24, 1, -76),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, {
		make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 10) }),
	})
	local frame = make("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, Theme.windowTop),
		Size = UDim2.new(0.9, 0, 1, -(Theme.windowTop + Theme.windowBottom)),
		BackgroundColor3 = Theme.panel,
		BackgroundTransparency = 0,
		Visible = false,
		Parent = Hud.windows,
	}, {
		Build.corner(16),
		make("UIStroke", { Thickness = 3, Color = Theme.panelLight }),
		make("UISizeConstraint", { MaxSize = Vector2.new(620, 520) }),
		title,
		closeButton,
		content,
	})

	local handle: PanelHandle
	handle = {
		frame = frame,
		content = content,
		title = title,
		isOpen = function()
			return frame.Visible
		end,
		open = function()
			if openPanel ~= nil and openPanel ~= handle then
				openPanel.close()
			end
			openPanel = handle
			frame.Visible = true
			Hud.setWindowOpen(frame)
		end,
		close = function()
			frame.Visible = false
			if openPanel == handle then
				openPanel = nil
			end
			Hud.setWindowOpen(if openPanel ~= nil then openPanel.frame else nil)
			if onClose ~= nil then
				onClose()
			end
		end,
	}
	closeButton.Activated:Connect(handle.close)
	return handle
end

-- A button in the window's header, left of «Закрыть» (commit G: «Питомцы»
-- in «Инвентарь»); the title gives it room.
function Panel.headerButton(handle: PanelHandle, name: string, buttonText: string, width: number): TextButton
	local button = Hud.button({
		Name = name,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -(10 + 120 + 8), 0, 8),
		Size = UDim2.fromOffset(width, 48),
		BackgroundColor3 = Theme.panelLight,
		Text = buttonText,
	})
	button.Parent = handle.frame
	handle.title.Size = UDim2.new(1, -(150 + width + 8), 0, 40)
	return button
end

function Panel.anyOpen(): boolean
	return openPanel ~= nil
end

return Panel
