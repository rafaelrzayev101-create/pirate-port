-- Warehouse stock under the coin counter: one line per resource held,
-- plus the current sea's resource even when empty.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local config = require(Shared.data.config)
local Strings = require(Shared.data.strings)
local Ships = require(Shared.logic.Ships)
local State = require(script.Parent.Parent.State)
local Build = require(script.Parent.Build)
local Theme = require(script.Parent.Theme)
local Hud = require(script.Parent.Hud)
local Juice = require(script.Parent.Juice)

local make = Build.make

local WarehousePanel = {}

local LINE_HEIGHT = 24

local frame: Frame
local list: Frame
local sellButton: TextButton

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
	local lines = 0
	local anyStock = false
	-- An empty line stays for the furthest open sea and for every sea a
	-- ship sails to (Ships.routeSea): after gate 3 the boats still bring
	-- bananas.
	local shown = { [data.seaUnlocked] = true }
	for _, ship in data.ships or {} do
		shown[Ships.routeSea(data, ship, config)] = true
	end
	for seaId, sea in config.seas do
		local entry = warehouse[sea.resourceId]
		local held = if entry then total(entry) else 0
		local capacity = Ships.capacity(data.seaUnlocked, config)
		anyStock = anyStock or held > 0
		if held > 0 or shown[seaId] then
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
	frame.Size = UDim2.fromOffset(Theme.coinPanelWidth, 34 + lines * LINE_HEIGHT)
	sellButton.Visible = anyStock
end

-- "Продать всё": every resource, in sea order (fish first), so fish
-- brought before the gate still sells with ftueBoost.
local function sellAll()
	local data = State.data
	if data == nil then
		return
	end
	for _, sea in config.seas do
		local entry = (data.warehouse or {})[sea.resourceId]
		if entry ~= nil and total(entry) > 0 then
			State.send("Warehouse_Sell", sea.resourceId, "all")
		end
	end
	Juice.play("click")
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
		LayoutOrder = 1,
		Size = UDim2.fromOffset(Theme.coinPanelWidth, 58),
		BackgroundColor3 = Theme.panel,
		BackgroundTransparency = Theme.panelTransparency,
		Parent = Hud.leftColumn,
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
	sellButton = Hud.addAction("SellAll", Strings.voyage.sellAll, 3, sellAll)
	sellButton.BackgroundColor3 = Theme.blue
	sellButton.Visible = false
	State.onChanged(function(data, keys, full)
		if full or keys.warehouse or keys.seaUnlocked or keys.ships then
			refresh(data)
		end
	end)
end

return WarehousePanel
