-- Warehouse stock under the coin counter: one line per resource held,
-- plus the current sea's resource even when empty.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local config = require(Shared.data.config)
local Strings = require(Shared.data.strings)
local State = require(script.Parent.Parent.State)
local Build = require(script.Parent.Build)
local Theme = require(script.Parent.Theme)
local Hud = require(script.Parent.Hud)

local make = Build.make

local WarehousePanel = {}

local LINE_HEIGHT = 24

local frame: Frame
local list: Frame

local function total(entry): number
	return (entry.units or 0) + (entry.goldUnits or 0) + (entry.rainbowUnits or 0)
end

local function refresh(data: { [string]: any })
	for _, child in list:GetChildren() do
		if child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	local warehouse = data.warehouse or {}
	local capacity = config.warehouse.capacityPerResource
	local lines = 0
	for seaId, sea in config.seas do
		local entry = warehouse[sea.resourceId]
		local held = if entry then total(entry) else 0
		if held > 0 or seaId == data.seaUnlocked then
			lines += 1
			local name = Strings.resources[sea.resourceId] or sea.resourceId
			local text = string.format(Strings.voyage.warehouseLine, name, held, capacity)
			make("TextLabel", {
				LayoutOrder = seaId,
				Size = UDim2.new(1, 0, 0, LINE_HEIGHT),
				BackgroundTransparency = 1,
				Font = Theme.font,
				TextScaled = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = if held >= capacity then Theme.red else Theme.text,
				Text = text,
				Parent = list,
			})
		end
	end
	frame.Size = UDim2.fromOffset(210, 34 + lines * LINE_HEIGHT)
end

function WarehousePanel.init()
	list = make("Frame", {
		Name = "Lines",
		Position = UDim2.fromOffset(10, 30),
		Size = UDim2.new(1, -20, 1, -34),
		BackgroundTransparency = 1,
	}, {
		make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	frame = make("Frame", {
		Name = "Warehouse",
		Position = UDim2.fromOffset(12, 76),
		Size = UDim2.fromOffset(210, 58),
		BackgroundColor3 = Theme.panel,
		BackgroundTransparency = Theme.panelTransparency,
		Parent = Hud.gui,
	}, {
		Build.corner(12),
		make("TextLabel", {
			Name = "Title",
			Position = UDim2.fromOffset(10, 4),
			Size = UDim2.new(1, -20, 0, 24),
			BackgroundTransparency = 1,
			Font = Theme.font,
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = Theme.textDim,
			Text = Strings.voyage.warehouse,
		}),
		list,
	})
	WarehousePanel.frame = frame
	State.onChanged(function(data, keys, full)
		if full or keys.warehouse or keys.seaUnlocked then
			refresh(data)
		end
	end)
end

return WarehousePanel
