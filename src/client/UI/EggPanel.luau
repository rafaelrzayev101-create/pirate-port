-- The egg shop window: the free egg of the first minutes when it is ready,
-- and the basic egg of every open sea for coins, the furthest first, each
-- with its pity countdown. "Шансы" is a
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
local items = require(Shared.data.items)

-- Whether an egg's pool holds engines (seas 7+, stage 3 plan, part 5).
local function hasEngines(egg): boolean
	for _, list in egg.pool do
		for _, itemId in list do
			if items[itemId] ~= nil and items[itemId].kind == "engine" then
				return true
			end
		end
	end
	return false
end

local make = Build.make

local EggPanel = {}

local panel: Panel.PanelHandle
local hudButton: TextButton

local function text(props: { [string]: any }, children: { Instance }?): TextLabel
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
	return make("TextLabel", base, children)
end

-- Row geometry: the egg at the left, the price button (and "Шансы") at the
-- right; the texts end before the buttons that are actually in the row.
local TEXT_LEFT = 76
local BUY_WIDTH, ODDS_WIDTH, BUTTON_GAP = 120, 100, 10
local ROW_HEIGHT = 104

local function eggCard(order: number, spec: { [string]: any })
	local buttonsWidth = BUTTON_GAP + BUY_WIDTH + (if spec.withOdds then BUTTON_GAP + ODDS_WIDTH else 0)
	local textWidth = UDim2.new(1, -(TEXT_LEFT + buttonsWidth + 12), 0, 0)
	local children = {
		Build.corner(12),
		make("UIStroke", { Thickness = if spec.highlight then 3 else 0, Color = Theme.gold }),
		make("Frame", {
			Name = "Egg",
			Position = UDim2.fromOffset(12, 14),
			Size = UDim2.fromOffset(52, 66),
			BackgroundColor3 = spec.eggColor,
		}, { make("UICorner", { CornerRadius = UDim.new(0.5, 0) }) }),
		text({
			Position = UDim2.fromOffset(TEXT_LEFT, 8),
			Size = textWidth + UDim2.fromOffset(0, 32),
			Text = spec.title,
		}),
		text({
			Name = "Line",
			Position = UDim2.fromOffset(TEXT_LEFT, 42),
			Size = textWidth + UDim2.fromOffset(0, if spec.pity then 22 else 40),
			Font = Theme.fontBody,
			TextColor3 = if spec.highlight then Theme.gold else Theme.textDim,
			Text = spec.line,
		}, { make("UITextSizeConstraint", { MinTextSize = 14 }) }),
	}
	if spec.pity then
		-- The pity countdown has its own line under the description: up to
		-- two lines, never below 14 px.
		table.insert(
			children,
			text({
				Name = "Pity",
				Position = UDim2.fromOffset(TEXT_LEFT, 66),
				Size = textWidth + UDim2.fromOffset(0, 32),
				Font = Theme.fontBody,
				TextColor3 = Theme.textDim,
				TextWrapped = true,
				TextYAlignment = Enum.TextYAlignment.Top,
				Text = spec.pity,
			}, { make("UITextSizeConstraint", { MinTextSize = 14 }) })
		)
	end
	local buy = Hud.button({
		Name = "Open",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -BUTTON_GAP, 0.5, 0),
		Size = UDim2.fromOffset(BUY_WIDTH, 56),
		BackgroundColor3 = if spec.enabled then Theme.gold else Theme.disabled,
		TextColor3 = if spec.enabled then Theme.textOnGold else Theme.text,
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
			Position = UDim2.new(1, -(2 * BUTTON_GAP + BUY_WIDTH), 0.5, 0),
			Size = UDim2.fromOffset(ODDS_WIDTH, 56),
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
		Size = UDim2.new(1, -8, 0, ROW_HEIGHT),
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
	hudButton.TextColor3 = if freeReady then Theme.textOnGold else Theme.text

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
			buttonText = Strings.eggs.open,
			onOpen = function()
				panel.close()
				State.send("Reward_Claim", "ftue", "free_egg")
			end,
		})
	end
	-- The shop's eggs of every open sea, the furthest first (stage 3 plan,
	-- part 2, decision 7): all at the furthest sea's price, the old ones
	-- marked "для коллекции" (owner's answer 2).
	local shop = {}
	for _, egg in eggs do
		if egg.inShop and egg.seaId <= data.seaUnlocked then
			table.insert(shop, egg)
		end
	end
	table.sort(shop, function(a, b)
		return a.seaId > b.seaId
	end)
	for index, egg in shop do
		local price = EggShop.price(egg, data, config)
		local pityLeft = config.eggs.pity[egg.tier].guaranteeAfter - ((data.pity or {})[egg.id] or 0)
		local current = egg.seaId == data.seaUnlocked
		eggCard(1 + index, {
			-- The furthest sea's row keeps the name the checks look for.
			name = if index == 1 then "BasicEgg" else `BasicEgg_s{egg.seaId}`,
			title = Strings.eggs.names[egg.id] or egg.id,
			line = if not current
				then Strings.eggs.forCollection
				elseif hasEngines(egg) then Strings.eggs.shopLineEngines
				elseif egg.seaId >= 2 then Strings.eggs.shopLineBoards
				else Strings.eggs.shopLine,
			pity = string.format(Strings.eggs.pity, pityLeft),
			eggColor = Theme.egg.basic,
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
	end, Theme.icons.eggs)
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
