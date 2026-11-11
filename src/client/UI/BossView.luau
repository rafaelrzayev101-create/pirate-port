-- The bosses on screen (GAME_DESIGN §6): the Old Crab of the first
-- minutes (SPEC_ENGAGEMENT §2 at 5:00) and the bosses of seas 2-7 (owner's
-- answer 7). The one shown is the crab while it waits, else the lowest
-- sea's open boss not yet beaten, else the first beaten one ready for its
-- daily repeat. It surfaces by the player's pier with a fleet-power bar
-- (the requirement rounded up); one press of "В бой" starts a short
-- auto-battle -- cannon volleys, damage numbers, an hp bar -- then it
-- sinks and its chest is shown. With too little power the button explains
-- the shortfall instead (no losing).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Boss = require(Shared.logic.Boss)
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

local CRAB_ID = "old_crab"
local SHELL = Theme.world.crabShell

local localPlayer = Players.LocalPlayer
-- The boss on screen and its model.
local shownId: string? = nil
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

-- The bar and name over a boss's body.
local function addBar(model: Model, body: BasePart, bossId: string, color: Color3, height: number)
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
		StudsOffset = Vector3.new(0, height, 0),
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
			TextColor3 = color,
			Text = Strings.bosses.names[bossId],
		}, { make("UIStroke", { Thickness = 2 }) }),
		make("Frame", {
			Position = UDim2.fromScale(0, 0.56),
			Size = UDim2.fromScale(1, 0.4),
			BackgroundColor3 = Theme.track,
		}, { Build.corner(6), barFill, barText }),
	})
end

-- A sea's boss from simple parts (Theme.world.bosses): a body, fins, a
-- crest and eyes, its body centred on `pivot`.
local function buildSeaBoss(pivot: CFrame, bossId: string): Model
	local look = Theme.world.bosses[bossId] or { color = SHELL, size = 10 }
	local size, color = look.size, look.color
	local model = Instance.new("Model")
	model.Name = "Boss"
	local body = ball(model, "Body", size, pivot, color)
	for _, side in { -1, 1 } do
		ball(
			model,
			"Fin",
			size * 0.4,
			pivot * CFrame.new(side * size * 0.6, 0, size * 0.15),
			color:Lerp(Theme.black, 0.25)
		)
		ball(
			model,
			"Eye",
			size * 0.16,
			pivot * CFrame.new(side * size * 0.18, size * 0.32, size * 0.38),
			Theme.world.eye
		)
		ball(
			model,
			"Pupil",
			size * 0.07,
			pivot * CFrame.new(side * size * 0.18, size * 0.33, size * 0.45),
			Theme.world.pupil
		)
	end
	ball(model, "Crest", size * 0.35, pivot * CFrame.new(0, size * 0.5, -size * 0.1), color:Lerp(Theme.gold, 0.4))
	model.PrimaryPart = body
	addBar(model, body, bossId, color, size * 0.6 + 4)
	return model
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
	addBar(model, body, CRAB_ID, SHELL, 10)
	return model
end

local function fleetPower(): number
	local data = State.data
	return if data ~= nil then Boss.effectivePower(data, config, items) else 0
end

local function required(bossId: string): number
	return Boss.requiredPower(config.bosses[bossId], config, items)
end

local function showPowerBar()
	if crab == nil or fighting or shownId == nil then
		return
	end
	local need = required(shownId)
	local power = fleetPower()
	barFill.Size = UDim2.fromScale(math.clamp(power / need, 0, 1), 1)
	barFill.BackgroundColor3 = if power >= need then Theme.green else Theme.red
	-- The requirement rounded up: a shortfall never reads as "162K / 162K".
	local label = if shownId == CRAB_ID then Strings.bosses.power else Strings.bosses.powerSea
	barText.Text = string.format(label, NumberFormat.short(power), NumberFormat.shortUp(need))
end

-- The boss to show now, or nil: the crab while it waits, else the lowest
-- sea's open boss, else the first beaten one ready for its daily repeat.
local function bossToShow(data): string?
	if data == nil or data.bosses == nil then
		return nil
	end
	if data.bosses[CRAB_ID] == "available" then
		return CRAB_ID
	end
	local open, again = nil, nil
	local openSea, againSea = math.huge, math.huge
	local today = Boss.dayOf(State.serverNow())
	for bossId, def in config.bosses do
		if def.seaId ~= nil then
			local status = Boss.status(data, bossId)
			if status == "available" and def.seaId < openSea then
				open, openSea = bossId, def.seaId
			elseif status == "defeated" and ((data.bossDays or {})[bossId] or -1) < today and def.seaId < againSea then
				again, againSea = bossId, def.seaId
			end
		end
	end
	return open or again
end

local function surface(bossId: string)
	if crab ~= nil then
		return
	end
	local spot = bossSpot()
	if spot == nil then
		return
	end
	shownId = bossId
	local pivot = spot.CFrame * CFrame.new(0, -8, 0)
	local model = if bossId == CRAB_ID then buildCrab(pivot) else buildSeaBoss(pivot, bossId)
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

-- Until when a sunk boss is still going down (os.clock): the next one
-- surfaces after it, so two models never meet at the boss spot.
local SINK_SECONDS = 1.4
local sinkingUntil = 0

local function sink()
	local model = crab
	crab = nil
	if model == nil then
		return
	end
	sinkingUntil = os.clock() + SINK_SECONDS
	local value = Instance.new("CFrameValue")
	value.Value = model:GetPivot()
	value.Changed:Connect(function(cframe)
		model:PivotTo(cframe)
	end)
	local tween =
		TweenService:Create(value, TweenInfo.new(SINK_SECONDS), { Value = model:GetPivot() * CFrame.new(0, -12, 0) })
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
	if model == nil or shownId ~= event.bossId then
		if model ~= nil then
			model:Destroy()
			crab = nil
		end
		surface(event.bossId)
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
	local name = Strings.bosses.names[event.bossId] or ""
	Juice.toast(
		if event.bossId == CRAB_ID
			then Strings.bosses.won
			elseif event.repeatWin then string.format(Strings.bosses.wonAgain, name)
			else string.format(Strings.bosses.wonSea, name)
	)
	sink()
	ChestReveal.queue(event.chest, event.parts or {}, 1.2)
end

local function refresh()
	if fighting or pendingFight then
		return
	end
	local want = bossToShow(State.data)
	if crab ~= nil and shownId ~= want then
		sink()
	end
	if want ~= nil and crab == nil and os.clock() < sinkingUntil then
		fightButton.Visible = false
		task.delay(sinkingUntil - os.clock() + 0.05, refresh)
		return
	end
	if want ~= nil then
		surface(want)
		fightButton.Visible = true
		showPowerBar()
	else
		fightButton.Visible = false
	end
end

-- Whether a boss fight is playing.
function BossView.isFighting(): boolean
	return fighting
end

function BossView.init()
	-- The book's reward waits for a fight and the chest it brings (commit H).
	ChestReveal.addBookBlocker(function()
		return fighting or pendingFight
	end)
	fightButton = Hud.addAction("Fight", Strings.bosses.fight, 0, function()
		local bossId = shownId
		if bossId == nil then
			return
		end
		local power = fleetPower()
		local need = required(bossId)
		if power < need then
			local text = if bossId == CRAB_ID then Strings.bosses.shortfall else Strings.bosses.shortfallSea
			Juice.toast(string.format(text, NumberFormat.shortUp(need - power)))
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
		State.send("Boss_Fight", bossId)
	end, "fight")
	fightButton.BackgroundColor3 = Theme.red
	fightButton.Visible = false

	State.onChanged(refresh)
	State.onEvent(function(event)
		if event.kind == "boss_available" then
			Juice.play("chord", 0.8)
			Juice.toast(
				if event.bossId == CRAB_ID
					then Strings.bosses.appeared
					else string.format(Strings.bosses.appearedSea, Strings.bosses.names[event.bossId] or "")
			)
		elseif event.kind == "boss_fight" then
			task.spawn(playBattle, event)
		end
	end)
end

return BossView
