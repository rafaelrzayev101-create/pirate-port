-- Voyages on screen: boats sail out and back (every boat in the port,
-- animated locally from the DepartedAt/Duration attributes the server sets),
-- a progress billboard over the player's own boats, the Send / Claim
-- actions, and the return ceremony (SPEC_ENGAGEMENT §6.4): horn, crates
-- rolling along the conveyor, the cargo number over the warehouse.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ships = require(Shared.logic.Ships)
local Parts = require(Shared.util.Parts)
local WorldSlots = require(Shared.logic.WorldSlots)
local worldSlots = require(Shared.data.worldSlots)
local items = require(Shared.data.items)
local Strings = require(Shared.data.strings)
local State = require(script.Parent.Parent.State)
local Build = require(script.Parent.Build)
local Theme = require(script.Parent.Theme)
local Hud = require(script.Parent.Hud)
local Juice = require(script.Parent.Juice)

local make = Build.make

local VoyageView = {}

local localPlayer = Players.LocalPlayer
local SAIL_OUT = 0.45 -- share of the voyage spent sailing out
local AWAY = 0.10 -- share spent beyond the horizon
local TURN = 0.12 -- last share of the way back spent turning at the dock

local plotsFolder: Folder
local ownPlot: Instance? = nil
local sendButton: TextButton
local claimButton: TextButton
local billboards: { [Model]: { gui: BillboardGui, label: TextLabel, fill: Frame } } = {}
local fxFolder: Folder

local function ease(t: number): number
	return t * t * (3 - 2 * t)
end

local function phaseOf(model: Model): number
	local sum = 0
	for i = 1, #model.Name do
		sum += string.byte(model.Name, i) * i
	end
	return (sum % 628) / 100
end

local function seaExitZ(plot: Instance): number
	local anchors = plot:FindFirstChild("Anchors")
	local exit = anchors and anchors:FindFirstChild("SeaExit") :: BasePart?
	return if exit then exit.Position.Z else 260
end

-- Where a boat is at `now`, from its voyage attributes.
local function boatPose(model: Model, plot: Instance, now: number): CFrame?
	local dock = model:GetAttribute("DockCFrame") :: CFrame?
	if dock == nil then
		return nil
	end
	local phase = phaseOf(model)
	local bob = CFrame.new(0, math.sin(now * 1.7 + phase) * 0.15, 0)
		* CFrame.Angles(0, 0, math.sin(now * 1.3 + phase) * 0.03)
	local departed = model:GetAttribute("DepartedAt") :: number?
	local duration = model:GetAttribute("Duration") :: number?
	if departed == nil or duration == nil or duration <= 0 then
		return dock * bob
	end
	local p = (now - departed) / duration
	if p < 0 or p >= 1 then
		return dock * bob
	end
	local out = CFrame.new(dock.X, dock.Y, seaExitZ(plot)) * dock.Rotation
	local turned = CFrame.Angles(0, math.pi, 0)
	if p < SAIL_OUT then
		return dock:Lerp(out, ease(p / SAIL_OUT)) * bob
	elseif p < SAIL_OUT + AWAY then
		return out * bob
	end
	local back = (p - SAIL_OUT - AWAY) / (1 - SAIL_OUT - AWAY)
	if back < 1 - TURN then
		local position = out.Position:Lerp(dock.Position, ease(back / (1 - TURN)))
		return CFrame.new(position) * dock.Rotation * turned * bob
	end
	local turnT = ease((back - (1 - TURN)) / TURN)
	return (dock * turned):Lerp(dock, turnT) * bob
end

local function ownShips(): { [string]: any }
	local data = State.data
	return if data ~= nil and data.ships ~= nil then data.ships else {}
end

-- Same rule as the server (Ships.state on whole seconds); callers pass
-- State.gameNow(), which lags the server clock slightly.
local function shipState(ship, now: number): string
	return Ships.state(ship, now)
end

local function billboardFor(model: Model)
	local existing = billboards[model]
	if existing ~= nil then
		return existing
	end
	local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.gold }, { Build.corner(6) })
	local label = make("TextLabel", {
		Size = UDim2.fromScale(1, 0.55),
		BackgroundTransparency = 1,
		Font = Theme.font,
		TextScaled = true,
		TextColor3 = Theme.text,
		Text = "",
	}, { make("UIStroke", { Thickness = 2, Transparency = 0.2 }) })
	local gui = make("BillboardGui", {
		Name = "VoyageBillboard",
		Size = UDim2.fromOffset(150, 46),
		StudsOffset = Vector3.new(0, 10, 0),
		AlwaysOnTop = true,
		LightInfluence = 0,
		MaxDistance = 400,
		Adornee = model.PrimaryPart,
		Parent = fxFolder,
	}, {
		label,
		make("Frame", {
			Position = UDim2.fromScale(0, 0.62),
			Size = UDim2.fromScale(1, 0.32),
			BackgroundColor3 = Theme.track,
		}, { Build.corner(6), fill }),
	})
	local entry = { gui = gui, label = label, fill = fill }
	billboards[model] = entry
	model.Destroying:Once(function()
		gui:Destroy()
		billboards[model] = nil
	end)
	return entry
end

local function updateOwnBoats(now: number)
	if ownPlot == nil then
		return
	end
	local boats = ownPlot:FindFirstChild("Boats")
	local ships = ownShips()
	local anyIdle, anyReady = false, false
	for shipId, ship in ships do
		local state = shipState(ship, now)
		anyIdle = anyIdle or state == "Idle"
		anyReady = anyReady or state == "Ready"
		local model = boats and boats:FindFirstChild(shipId) :: Model?
		if model ~= nil and model.PrimaryPart ~= nil then
			local board = billboardFor(model)
			board.gui.Enabled = state ~= "Idle"
			if state == "AtSea" then
				local voyage = ship.voyage
				local left = math.max(0, Ships.readyAt(voyage) - now)
				local auto = Ships.hasEngine(ship, items)
				board.label.Text =
					string.format(if auto then Strings.voyage.atSeaAuto else Strings.voyage.atSea, math.ceil(left))
				board.label.TextColor3 = Theme.text
				board.fill.Size = UDim2.fromScale(math.clamp(1 - left / voyage.duration, 0, 1), 1)
			elseif state == "Ready" then
				board.label.Text = if Ships.hasEngine(ship, items)
					then Strings.voyage.readyAuto
					else Strings.voyage.ready
				board.label.TextColor3 = Theme.gold
				board.fill.Size = UDim2.fromScale(1, 1)
			end
		end
	end
	sendButton.Visible = anyIdle
	claimButton.Visible = anyReady and not Hud.isSuppressed("claim")
end

local function animateBoats()
	local now = State.serverNow()
	for _, plot in plotsFolder:GetChildren() do
		local boats = plot:FindFirstChild("Boats")
		if boats ~= nil then
			for _, model in boats:GetChildren() do
				if model:IsA("Model") and model.PrimaryPart ~= nil then
					local pose = boatPose(model, plot, now)
					if pose ~= nil then
						model:PivotTo(pose)
					end
				end
			end
		end
	end
	updateOwnBoats(State.gameNow())
end

local function findOwnPlot()
	ownPlot = nil
	for _, plot in plotsFolder:GetChildren() do
		if plot:GetAttribute("OwnerUserId") == localPlayer.UserId then
			ownPlot = plot
		end
	end
end

-- A named part of the own plot, looked up where the server takes it from:
-- inside its own slot model, or the plot's Anchors folder.
local function anchorOf(name: string): BasePart?
	if ownPlot == nil then
		return nil
	end
	local slot = WorldSlots.slotOf(name, worldSlots)
	return Parts.find(ownPlot:FindFirstChild(slot or "Anchors"), name)
end

-- A short world-space number rising over `anchor`.
local function worldPopup(anchor: BasePart, text: string, color: Color3, seconds: number?)
	local label = make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Theme.font,
		TextScaled = true,
		TextColor3 = color,
		Text = text,
	}, { make("UIStroke", { Thickness = 2, Transparency = 0.2 }) })
	local gui = make("BillboardGui", {
		Size = UDim2.fromOffset(220, 50),
		StudsOffset = Vector3.new(0, 8, 0),
		AlwaysOnTop = true,
		LightInfluence = 0,
		Adornee = anchor,
		Parent = fxFolder,
	}, { label })
	local info = TweenInfo.new(seconds or 1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(gui, info, { StudsOffset = Vector3.new(0, 13, 0) }):Play()
	TweenService:Create(label, info, { TextTransparency = 1 }):Play()
	task.delay(info.Time + 0.1, function()
		gui:Destroy()
	end)
end

-- Return ceremony: crates roll along the conveyor, then the cargo number.
local function onCargo(event: { [string]: any })
	Juice.play("horn")
	local start, finish, pile = anchorOf("ConveyorStart"), anchorOf("ConveyorEnd"), anchorOf("CratePile")
	if start == nil or finish == nil then
		return
	end
	local crates = math.clamp(math.floor(event.units / 8), 3, 10)
	local color = if event.mutation == "gold"
		then Theme.gold
		elseif event.mutation == "rainbow" then Theme.rarity.epic
		else Theme.crate
	for index = 1, crates do
		task.delay((index - 1) * 0.22, function()
			local crate = make("Part", {
				Name = "Crate",
				Size = Vector3.new(1.4, 1.4, 1.4),
				CFrame = start.CFrame,
				Color = color,
				Material = Enum.Material.WoodPlanks,
				Anchored = true,
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
				Parent = fxFolder,
			})
			local tween = TweenService:Create(crate, TweenInfo.new(2.2, Enum.EasingStyle.Linear), {
				CFrame = finish.CFrame,
			})
			tween.Completed:Once(function()
				crate:Destroy()
				Juice.play("pop", 0.8 + index * 0.05)
			end)
			tween:Play()
		end)
	end
	task.delay((crates - 1) * 0.22 + 2.3, function()
		local resource = Strings.resources[event.resourceId] or event.resourceId
		worldPopup(
			pile or finish,
			string.format(Strings.voyage.cargoPopup, event.units, resource),
			if event.mutation then color else Theme.text
		)
	end)
end

local function onEvent(event: { [string]: any })
	if event.kind == "cargo" then
		onCargo(event)
	elseif event.kind == "voyage_sent" then
		Juice.play("splash")
		Juice.play("whoosh", 0.9)
	elseif event.kind == "voyage_hint" then
		local boats = ownPlot and ownPlot:FindFirstChild("Boats")
		local boat = boats and boats:FindFirstChild(event.shipId) :: Model?
		local text = Strings.voyage.hints[event.hint]
		if boat ~= nil and boat.PrimaryPart ~= nil and text ~= nil then
			worldPopup(boat.PrimaryPart, text, Theme.gold, 3.5)
		end
	end
end

local function sendAll(wantedState: string, remoteName: string)
	local now = State.gameNow()
	for shipId, ship in ownShips() do
		if shipState(ship, now) == wantedState then
			State.send(remoteName, shipId)
		end
	end
	Juice.play("click")
end

function VoyageView.init()
	plotsFolder = workspace:WaitForChild("Port"):WaitForChild("Plots") :: Folder
	fxFolder = make("Folder", { Name = "LocalVoyageFx", Parent = workspace })

	for _, plot in plotsFolder:GetChildren() do
		plot:GetAttributeChangedSignal("OwnerUserId"):Connect(findOwnPlot)
	end
	findOwnPlot()

	sendButton = Hud.addAction("Send", Strings.voyage.send, 2, function()
		sendAll("Idle", "Voyage_Send")
	end, "send")
	claimButton = Hud.addAction("Claim", Strings.voyage.claim, 1, function()
		sendAll("Ready", "Voyage_Claim")
	end, "claim")
	claimButton.BackgroundColor3 = Theme.gold
	claimButton.TextColor3 = Theme.textOnGold
	sendButton.Visible = false
	claimButton.Visible = false

	State.onEvent(onEvent)
	RunService.RenderStepped:Connect(animateBoats)
end

return VoyageView
