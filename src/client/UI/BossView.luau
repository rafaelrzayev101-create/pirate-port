-- The Old Crab on screen (GAME_DESIGN §6, SPEC_ENGAGEMENT §2 at 5:00):
-- it surfaces by the player's pier with a fleet-power bar; one press of
-- "В бой" starts a short auto-battle -- cannon volleys, damage numbers,
-- an hp bar -- then the crab sinks and its chest is shown. With too little
-- power the button explains the shortfall instead (no losing).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.logic.Items)
local NumberFormat = require(Shared.logic.NumberFormat)
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local Strings = require(Shared.data.strings)
local State = require(script.Parent.Parent.State)
local Build = require(script.Parent.Build)
local Theme = require(script.Parent.Theme)
local Hud = require(script.Parent.Hud)
local Juice = require(script.Parent.Juice)
local ChestReveal = require(script.Parent.ChestReveal)

local make = Build.make

local BossView = {}

local BOSS_ID = "old_crab"
local SHELL = Theme.world.crabShell

local localPlayer = Players.LocalPlayer
local crab: Model? = nil
local barFill: Frame
local barText: TextLabel
local fightButton: TextButton
local fighting = false
-- Set when "В бой" is pressed: the sync saying "defeated" arrives with the
-- battle event, and the crab must stay up until the battle plays.
local pendingFight = false

local function bossSpot(): BasePart?
	local port = workspace:FindFirstChild("Port")
	local plots = port and port:FindFirstChild("Plots")
	if plots == nil then
		return nil
	end
	for _, plot in plots:GetChildren() do
		if plot:GetAttribute("OwnerUserId") == localPlayer.UserId then
			local anchors = plot:FindFirstChild("Anchors")
			return anchors and anchors:FindFirstChild("BossSpot") :: BasePart?
		end
	end
	return nil
end

local function ball(model: Model, name: string, size: number, offset: CFrame, color: Color3)
	return make("Part", {
		Name = name,
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(size, size, size),
		CFrame = offset,
		Color = color,
		Material = Enum.Material.SmoothPlastic,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Parent = model,
	})
end

-- A crab from simple parts, its body centred on `pivot`.
local function buildCrab(pivot: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "OldCrab"
	local body = ball(model, "Body", 9, pivot, SHELL)
	for _, side in { -1, 1 } do
		ball(model, "Claw", 3.6, pivot * CFrame.new(side * 6, 0.5, 4), SHELL)
		ball(model, "Pincer", 1.8, pivot * CFrame.new(side * 6.8, 1.4, 5.8), SHELL:Lerp(Theme.black, 0.2))
		ball(model, "Eye", 1.4, pivot * CFrame.new(side * 1.6, 4.6, 3), Theme.world.eye)
		ball(model, "Pupil", 0.6, pivot * CFrame.new(side * 1.6, 4.7, 3.6), Theme.world.pupil)
		for leg = 1, 3 do
			make("Part", {
				Name = "Leg",
				Size = Vector3.new(4, 0.6, 0.6),
				CFrame = pivot * CFrame.new(side * 5.5, -1.5, 2 - leg * 1.6) * CFrame.Angles(0, 0, side * math.rad(25)),
				Color = SHELL,
				Material = Enum.Material.SmoothPlastic,
				Anchored = true,
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
				Parent = model,
			})
		end
	end
	model.PrimaryPart = body

	barFill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.green }, { Build.corner(6) })
	barText = make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Theme.font,
		TextScaled = true,
		TextColor3 = Theme.text,
		ZIndex = 2,
	}, { make("UIStroke", { Thickness = 1.5 }) })
	make("BillboardGui", {
		Name = "Bar",
		Size = UDim2.fromOffset(220, 64),
		StudsOffset = Vector3.new(0, 10, 0),
		AlwaysOnTop = true,
		LightInfluence = 0,
		Adornee = body,
		Parent = model,
	}, {
		make("TextLabel", {
			Size = UDim2.fromScale(1, 0.5),
			BackgroundTransparency = 1,
			Font = Theme.font,
			TextScaled = true,
			TextColor3 = SHELL,
			Text = Strings.bosses.names[BOSS_ID],
		}, { make("UIStroke", { Thickness = 2 }) }),
		make("Frame", {
			Position = UDim2.fromScale(0, 0.56),
			Size = UDim2.fromScale(1, 0.4),
			BackgroundColor3 = Theme.track,
		}, { Build.corner(6), barFill, barText }),
	})
	return model
end

local function fleetPower(): number
	local data = State.data
	return if data ~= nil then Items.fleetPower(data, items, config) else 0
end

local function showPowerBar()
	if crab == nil or fighting then
		return
	end
	local required = config.bosses[BOSS_ID].requiredPower
	local power = fleetPower()
	barFill.Size = UDim2.fromScale(math.clamp(power / required, 0, 1), 1)
	barFill.BackgroundColor3 = if power >= required then Theme.green else Theme.red
	barText.Text = string.format(Strings.bosses.power, NumberFormat.short(power), NumberFormat.short(required))
end

local function surface()
	if crab ~= nil then
		return
	end
	local spot = bossSpot()
	if spot == nil then
		return
	end
	local model = buildCrab(spot.CFrame * CFrame.new(0, -8, 0))
	model.Parent = workspace
	crab = model
	local risen = spot.CFrame * CFrame.new(0, 1.5, 0)
	local value = Instance.new("CFrameValue")
	value.Value = model:GetPivot()
	value.Changed:Connect(function(cframe)
		model:PivotTo(cframe)
	end)
	TweenService:Create(value, TweenInfo.new(1.2, Enum.EasingStyle.Back), { Value = risen }):Play()
	showPowerBar()
end

local function sink()
	local model = crab
	crab = nil
	if model == nil then
		return
	end
	local value = Instance.new("CFrameValue")
	value.Value = model:GetPivot()
	value.Changed:Connect(function(cframe)
		model:PivotTo(cframe)
	end)
	local tween = TweenService:Create(value, TweenInfo.new(1.4), { Value = model:GetPivot() * CFrame.new(0, -12, 0) })
	tween.Completed:Once(function()
		model:Destroy()
	end)
	tween:Play()
end

local function blast(at: Vector3)
	local puff = make("Part", {
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(2, 2, 2),
		Position = at,
		Color = Theme.world.blast,
		Material = Enum.Material.Neon,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Parent = workspace,
	})
	TweenService:Create(puff, TweenInfo.new(0.35), { Size = Vector3.new(6, 6, 6), Transparency = 1 }):Play()
	task.delay(0.4, function()
		puff:Destroy()
	end)
end

local function damageNumber(model: Model, amount: number)
	local body = model.PrimaryPart
	if body == nil then
		return
	end
	local label = make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Theme.font,
		TextScaled = true,
		TextColor3 = Theme.gold,
		Text = `-{amount}`,
	}, { make("UIStroke", { Thickness = 2 }) })
	local gui = make("BillboardGui", {
		Size = UDim2.fromOffset(110, 44),
		StudsOffset = Vector3.new((math.random() - 0.5) * 6, 6, 0),
		AlwaysOnTop = true,
		LightInfluence = 0,
		Adornee = body,
		Parent = model,
	}, { label })
	TweenService:Create(gui, TweenInfo.new(0.8), { StudsOffset = gui.StudsOffset + Vector3.new(0, 4, 0) }):Play()
	TweenService:Create(label, TweenInfo.new(0.8), { TextTransparency = 1 }):Play()
	task.delay(0.85, function()
		gui:Destroy()
	end)
end

local function playBattle(event: { [string]: any })
	local model = crab
	if model == nil then
		surface()
		model = crab
	end
	fighting = true
	fightButton.Visible = false
	local battle = event.battle
	local hp = battle.hp
	local interval = battle.seconds / #battle.volleys
	barFill.BackgroundColor3 = Theme.red
	for _, hit in battle.volleys do
		if model == nil or model.Parent == nil then
			break
		end
		hp -= hit
		Juice.play("cannon", 0.9 + math.random() * 0.2)
		local body = model.PrimaryPart
		if body ~= nil then
			blast(body.Position + Vector3.new((math.random() - 0.5) * 6, 3, 0))
		end
		damageNumber(model, hit)
		barFill.Size = UDim2.fromScale(math.max(0, hp / battle.hp), 1)
		barText.Text = `{math.max(0, hp)} / {battle.hp}`
		task.wait(interval)
	end
	fighting = false
	pendingFight = false
	Juice.play("fanfare")
	Juice.flash(Theme.gold, 0.5)
	Juice.toast(Strings.bosses.won)
	sink()
	ChestReveal.queue(event.chest, event.parts or {}, 1.2)
end

local function refresh()
	local data = State.data
	local available = data ~= nil and data.bosses ~= nil and data.bosses[BOSS_ID] == "available"
	if available and not fighting then
		surface()
		fightButton.Visible = true
		showPowerBar()
	elseif not fighting and not pendingFight then
		fightButton.Visible = false
		if crab ~= nil and data ~= nil and data.bosses[BOSS_ID] ~= "available" then
			sink()
		end
	end
end

-- Whether the crab fight is playing.
function BossView.isFighting(): boolean
	return fighting
end

function BossView.init()
	fightButton = Hud.addAction("Fight", Strings.bosses.fight, 0, function()
		local required = config.bosses[BOSS_ID].requiredPower
		local power = fleetPower()
		if power < required then
			Juice.toast(string.format(Strings.bosses.shortfall, NumberFormat.short(required - power)))
			return
		end
		Juice.play("click")
		pendingFight = true
		task.delay(6, function()
			if not fighting then
				pendingFight = false
				refresh()
			end
		end)
		State.send("Boss_Fight", BOSS_ID)
	end, "fight")
	fightButton.BackgroundColor3 = Theme.red
	fightButton.Visible = false

	State.onChanged(refresh)
	State.onEvent(function(event)
		if event.kind == "boss_available" then
			Juice.play("chord", 0.8)
			Juice.toast(Strings.bosses.appeared)
		elseif event.kind == "boss_fight" then
			task.spawn(playBattle, event)
		end
	end)
end

return BossView
