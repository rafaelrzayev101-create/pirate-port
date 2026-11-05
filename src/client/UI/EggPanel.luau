-- The egg shop window: the free egg of the first minutes when it is ready,
-- and the sea-1 basic egg for coins with its pity countdown. "Шансы" is a
-- stub for now (stage 2 plan): coin eggs aren't paid randomness until
-- coins can be bought for Robux, when the real odds window lands.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EggShop = require(Shared.logic.EggShop)
local NumberFormat = require(Shared.logic.NumberFormat)
local config = require(Shared.data.config)
local eggs = require(Shared.data.eggs)
local Strings = require(Shared.data.strings)
local State = require(script.Parent.Parent.State)
local Build = require(script.Parent.Build)
local Theme = require(script.Parent.Theme)
local Hud = require(script.Parent.Hud)
local Juice = require(script.Parent.Juice)
local Panel = require(script.Parent.Panel)
local EggWindow = require(script.Parent.EggWindow)

local make = Build.make

local EggPanel = {}

local panel: Panel.PanelHandle
local hudButton: TextButton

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

local function eggCard(order: number, spec: { [string]: any })
	local children = {
		Build.corner(12),
		make("UIStroke", { Thickness = if spec.highlight then 3 else 0, Color = Theme.gold }),
		make("Frame", {
			Name = "Egg",
			Position = UDim2.fromOffset(12, 14),
			Size = UDim2.fromOffset(52, 66),
			BackgroundColor3 = spec.eggColor,
		}, { make("UICorner", { CornerRadius = UDim.new(0.5, 0) }) }),
		text({ Position = UDim2.fromOffset(76, 10), Size = UDim2.new(1, -300, 0, 32), Text = spec.title }),
		text({
			Position = UDim2.fromOffset(76, 48),
			Size = UDim2.new(1, -300, 0, 36),
			Font = Theme.fontBody,
			TextColor3 = if spec.highlight then Theme.gold else Theme.textDim,
			Text = spec.line,
		}),
	}
	local buy = Hud.button({
		Name = "Open",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(120, 56),
		BackgroundColor3 = if spec.enabled then Theme.gold else Theme.disabled,
		TextColor3 = if spec.enabled then Color3.fromRGB(40, 30, 0) else Theme.text,
		Text = spec.buttonText,
	})
	buy.Activated:Connect(function()
		if spec.enabled then
			Juice.play("click")
			spec.onOpen()
		elseif spec.reason then
			Juice.toast(spec.reason)
		end
	end)
	table.insert(children, buy)
	if spec.withOdds then
		local odds = Hud.button({
			Name = "Odds",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -140, 0.5, 0),
			Size = UDim2.fromOffset(100, 56),
			BackgroundColor3 = Theme.panel,
			Text = Strings.eggs.odds,
		})
		odds.Activated:Connect(function()
			Juice.toast(Strings.eggs.oddsSoon)
		end)
		table.insert(children, odds)
	end
	make("Frame", {
		Name = spec.name,
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, 96),
		BackgroundColor3 = Theme.panelLight,
		Parent = panel.content,
	}, children)
end

function EggPanel.refresh()
	local data = State.data
	if data == nil then
		return
	end
	local freeReady = data.rewards ~= nil and data.rewards.free_egg == "ready"
	hudButton.Text = if freeReady then Strings.eggs.title .. "!" else Strings.eggs.title
	hudButton.BackgroundColor3 = if freeReady then Theme.gold else Theme.panelLight
	hudButton.TextColor3 = if freeReady then Color3.fromRGB(40, 30, 0) else Theme.text

	if not panel.isOpen() then
		return
	end
	for _, child in panel.content:GetChildren() do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
	if freeReady then
		eggCard(1, {
			name = "FreeEgg",
			title = Strings.eggs.free,
			line = Strings.eggs.freeLine,
			eggColor = Theme.gold,
			highlight = true,
			enabled = true,
			buttonText = "0",
			onOpen = function()
				panel.close()
				State.send("Reward_Claim", "ftue", "free_egg")
			end,
		})
	end
	local egg = eggs.egg_s1_basic
	local price = EggShop.price(egg, config)
	local pityLeft = config.eggs.pity[egg.tier].guaranteeAfter - ((data.pity or {})[egg.id] or 0)
	eggCard(2, {
		name = "BasicEgg",
		title = Strings.eggs.names[egg.id] or egg.id,
		line = `{Strings.eggs.shopLine} · {string.format(Strings.eggs.pity, pityLeft)}`,
		eggColor = Color3.fromRGB(246, 238, 220),
		enabled = data.coins >= price,
		reason = Strings.refused.not_enough_coins,
		buttonText = NumberFormat.short(price),
		withOdds = true,
		onOpen = function()
			panel.close()
			State.send("Egg_Open", egg.id, 1)
		end,
	})
end

function EggPanel.open()
	panel.open()
	EggPanel.refresh()
	Juice.play("whoosh")
end

function EggPanel.init()
	panel = Panel.create("Eggs", Strings.eggs.title, Strings.eggs.close)
	hudButton = Hud.addButton("Eggs", Strings.eggs.title, 2, function()
		if panel.isOpen() then
			panel.close()
		else
			EggPanel.open()
		end
	end)
	State.onChanged(function()
		EggPanel.refresh()
	end)
	-- After a shop egg's ceremony, come back to the shop for the next one.
	EggWindow.onDone(function(event)
		if event.source == "shop" then
			EggPanel.open()
		end
	end)
end

return EggPanel
