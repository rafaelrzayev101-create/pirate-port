-- The tavern window (stage 3 plan, reading 10; commit 5.4): the three
-- offers of the current window -- the captain, its bonus and skill, its
-- price and «Купить» or «Куплено» -- and the time to the next offers.
-- Opened by the «Таверна» prompt on the tavern's counter (the building
-- stands from gate 4). Nothing for Robux here or beside an offer the
-- coins don't reach (reading 10: no pressure by a vanishing offer).

local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Tavern = require(Shared.logic.Tavern)
local NumberFormat = require(Shared.logic.NumberFormat)
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local Strings = require(Shared.data.strings)
local State = require(script.Parent.Parent.State)
local Build = require(script.Parent.Build)
local Theme = require(script.Parent.Theme)
local Hud = require(script.Parent.Hud)
local Juice = require(script.Parent.Juice)
local Panel = require(script.Parent.Panel)
local ItemView = require(script.Parent.ItemView)

local make = Build.make

local TavernPanel = {}

local panel: Panel.PanelHandle
local timerLabel: TextLabel?

local function text(props: { [string]: any }): TextLabel
	local base = {
		BackgroundTransparency = 1,
		Font = Theme.font,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.text,
	}
	for key, value in props do
		base[key] = value
	end
	return make("TextLabel", base)
end

local function clock(seconds: number): string
	local whole = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", whole // 60, whole % 60)
end

local function offerRow(order: number, slot: number, window: number, offer)
	local itemId = offer.itemId
	local data = State.data
	local price = Tavern.price(itemId, data, config, items)
	local effect = ItemView.effect(itemId, "normal")
	local _, breaks = string.gsub(effect, "\n", "")
	local effectHeight = 21 * (breaks + 1)
	local row = make("Frame", {
		Name = `Offer_{slot}`,
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, 42 + effectHeight),
		BackgroundColor3 = Theme.panelLight,
		Parent = panel.content,
	}, {
		Build.corner(10),
		make("Frame", {
			Name = "Rarity",
			Position = UDim2.fromOffset(8, 8),
			Size = UDim2.fromOffset(10, 48),
			BackgroundColor3 = ItemView.color(itemId),
		}, { Build.corner(4) }),
		text({
			Name = "Title",
			Position = UDim2.fromOffset(28, 6),
			Size = UDim2.new(1, -170, 0, 28),
			Text = ItemView.title(itemId, "normal") .. " · " .. ItemView.rarityName(items[itemId].rarity),
		}),
		text({
			Name = "Effect",
			Position = UDim2.fromOffset(28, 36),
			Size = UDim2.new(1, -170, 0, effectHeight),
			Font = Theme.fontBody,
			TextColor3 = Theme.textDim,
			Text = effect,
		}),
	})
	local affordable = data.coins >= price
	local button = Hud.button({
		Name = "Buy",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(130, 52),
		BackgroundColor3 = if offer.bought or not affordable then Theme.disabled else Theme.gold,
		TextColor3 = if offer.bought or not affordable then Theme.text else Theme.textOnGold,
		Text = if offer.bought then Strings.tavern.bought else NumberFormat.short(price),
	})
	button.Parent = row
	local sent = false
	button.Activated:Connect(function()
		if offer.bought or sent then
			return
		end
		if not affordable then
			Juice.toast(Strings.refused.not_enough_coins)
			return
		end
		sent = true
		Juice.play("click")
		State.send("Tavern_Buy", window, slot)
	end)
end

function TavernPanel.refresh()
	if not panel.isOpen() then
		return
	end
	for _, child in panel.content:GetChildren() do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
	timerLabel = nil
	local data = State.data
	if data == nil then
		return
	end
	if not Tavern.isOpen(data, config) then
		text({
			Name = "Closed",
			LayoutOrder = 1,
			Size = UDim2.new(1, -8, 0, 28),
			Text = string.format(Strings.tavern.closed, config.tavern.opensAtSea),
			Parent = panel.content,
		})
		return
	end
	timerLabel = text({
		Name = "Timer",
		LayoutOrder = 1,
		Size = UDim2.new(1, -8, 0, 28),
		TextColor3 = Theme.textDim,
		Text = string.format(Strings.tavern.timer, clock(Tavern.secondsLeft(State.serverNow(), config))),
		Parent = panel.content,
	})
	local tavern = data.tavern
	if tavern == nil then
		return
	end
	for slot, offer in tavern.offers do
		offerRow(1 + slot, slot, tavern.window, offer)
	end
end

function TavernPanel.open()
	panel.open()
	TavernPanel.refresh()
	Juice.play("whoosh")
end

function TavernPanel.init()
	panel = Panel.create("Tavern", Strings.tavern.title, Strings.tavern.close)
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt:GetAttribute("OpensTavern") then
			TavernPanel.open()
		end
	end)
	State.onChanged(function()
		TavernPanel.refresh()
	end)
	State.onEvent(function(event)
		if event.kind == "tavern_bought" then
			Juice.play("chime", 1.05)
			Juice.toast(string.format(Strings.tavern.done, ItemView.title(event.itemId, "normal")))
		end
	end)
	-- The countdown, once a second while the window is open.
	task.spawn(function()
		while true do
			task.wait(1)
			if panel.isOpen() and timerLabel ~= nil and timerLabel.Parent ~= nil then
				timerLabel.Text =
					string.format(Strings.tavern.timer, clock(Tavern.secondsLeft(State.serverNow(), config)))
			end
		end
	end)
end

return TavernPanel
