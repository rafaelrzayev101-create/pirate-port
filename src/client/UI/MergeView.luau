-- Merging in the inventory: a "Слить 3→1" button on every hold row that
-- can merge (hold copies plus at most one equipped), and the moment of a
-- merge -- always a success, there is no failing merge.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.logic.Items)
local Ships = require(Shared.logic.Ships)
local config = require(Shared.data.config)
local Strings = require(Shared.data.strings)
local State = require(script.Parent.Parent.State)
local Theme = require(script.Parent.Theme)
local Hud = require(script.Parent.Hud)
local Juice = require(script.Parent.Juice)
local ItemView = require(script.Parent.ItemView)
local InventoryPanel = require(script.Parent.InventoryPanel)

local MergeView = {}

function MergeView.init()
	InventoryPanel.addRowButton(function(row: Frame, itemId: string, variant: string)
		local data = State.data
		if data == nil or Items.mergePlan(data, itemId, variant, config) == nil then
			return
		end
		local needed = config.merge.requirements[Ships.VARIANT_TIER[variant]]
		local button = Hud.button({
			Name = "Merge",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -126, 0.5, 0),
			Size = UDim2.fromOffset(108, 48),
			BackgroundColor3 = Theme.gold,
			TextColor3 = Theme.textOnGold,
			Text = string.format(Strings.merge.button, needed),
			Parent = row,
		})
		button.Activated:Connect(function()
			Juice.play("click")
			State.send("Item_Merge", itemId, variant)
		end)
	end)

	State.onEvent(function(event)
		if event.kind ~= "merged" then
			return
		end
		local title = ItemView.title(event.itemId, event.to)
		Juice.play("chord", if event.to == "rainbow" then 1.2 else 1)
		Juice.flash(if event.to == "rainbow" then Theme.rarity.epic else Theme.gold, 0.45)
		Juice.toast(
			if event.shipId == Items.PETS
				then string.format(Strings.merge.doneOnPlayer, title)
				elseif event.shipId ~= nil then string.format(Strings.merge.doneOnShip, title)
				-- The new tier's own effect and power lines, so a board says
				-- "+75% груза" and a mast "+3 к силе флота", never "сила" for
				-- a board, whose fleet power is 0.
				else string.format(
					Strings.merge.done,
					title,
					(string.gsub(ItemView.effect(event.itemId, event.to), "\n", ", "))
				)
		)
	end)
end

return MergeView
