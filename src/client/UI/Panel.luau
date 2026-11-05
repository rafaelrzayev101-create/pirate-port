-- Centered windows. Only one is open at a time: opening a panel closes
-- the previous one (SPEC_ENGAGEMENT §6.6: one screen, one task; windows
-- never stack).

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
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.9, 0.8),
		BackgroundColor3 = Theme.panel,
		BackgroundTransparency = 0.05,
		Visible = false,
		ZIndex = 20,
		Parent = Hud.gui,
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
		end,
		close = function()
			frame.Visible = false
			if openPanel == handle then
				openPanel = nil
			end
			if onClose ~= nil then
				onClose()
			end
		end,
	}
	closeButton.Activated:Connect(handle.close)
	return handle
end

function Panel.anyOpen(): boolean
	return openPanel ~= nil
end

return Panel
