-- "Корабли вернулись" (SPEC_ENGAGEMENT §3.4): back after 10 minutes or
-- more, a window lists the ready voyages -- sea, cargo,
-- whether something special came back -- with "Забрать всё". Built from
-- the first full sync (Ships.awaySummary on the synced profile), so it
-- never depends on an event sent before the UI was ready. No doubling for
-- ads or passes here (that is stage 5).
--
-- It is a window, never on top of another one: it waits until no window
-- is open and no ceremony plays (egg, chest card, crab fight). While it is
-- open, "Забрать" shows nowhere else. "Забрать всё" claims the ships one
-- at a time, each after the previous return ceremony and chest card.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ships = require(Shared.logic.Ships)
local VoyageEvents = require(Shared.logic.VoyageEvents)
local config = require(Shared.data.config)
local Strings = require(Shared.data.strings)
local State = require(script.Parent.Parent.State)
local Build = require(script.Parent.Build)
local Theme = require(script.Parent.Theme)
local Hud = require(script.Parent.Hud)
local Panel = require(script.Parent.Panel)
local Juice = require(script.Parent.Juice)
local EggWindow = require(script.Parent.EggWindow)
local ChestReveal = require(script.Parent.ChestReveal)
local BossView = require(script.Parent.BossView)

local make = Build.make

local AwayWindow = {}

local panel: Panel.PanelHandle
local checked = false
local claiming = false

local function busy(): boolean
	return Panel.anyOpen()
		or EggWindow.isPlaying()
		or ChestReveal.busy()
		or ChestReveal.bookBusy()
		or BossView.isFighting()
end

-- Waits until nothing has been busy for a moment: an egg from a chest
-- queues itself a fraction of a second after the chest card hides.
local function waitIdle()
	repeat
		while busy() do
			task.wait(0.25)
		end
		task.wait(0.3)
	until not busy()
end

local function row(order: number, text: string, color: Color3?)
	make("TextLabel", {
		LayoutOrder = order,
		Size = UDim2.new(1, -8, 0, 34),
		BackgroundTransparency = 1,
		Font = Theme.font,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = color or Theme.text,
		Text = text,
		Parent = panel.content,
	})
end

-- Unloads seen since a claim was sent, by ship, and refusals counted.
local arrived: { [string]: boolean } = {}
local refusals = 0

-- Sends one claim and waits for its cargo event (the return ceremony
-- starts there), a refusal, or 3 s. True when the cargo came.
local function claimAndWait(shipId: string): boolean
	arrived[shipId] = nil
	local refusedBefore = refusals
	State.send("Voyage_Claim", shipId)
	local deadline = os.clock() + 3
	while not arrived[shipId] and refusals == refusedBefore and os.clock() < deadline do
		task.wait(0.1)
	end
	return arrived[shipId] == true
end

-- One ship after another, in the summary's order (chests last). After
-- each claim: its cargo event, the crates' ride (its chest card shows
-- then), and every ceremony to its end (the card, an egg from the chest)
-- before the next claim. "Забрать" stays hidden until the series ends; a
-- ship already claimed meanwhile is skipped.
local function claimAll(voyages: { Ships.AwayVoyage })
	claiming = true
	panel.close()
	task.spawn(function()
		for _, voyage in voyages do
			waitIdle()
			local data = State.data
			local ship = data and data.ships[voyage.shipId]
			if ship ~= nil and Ships.state(ship, State.gameNow()) == "Ready" then
				-- The cargo came: its chest (if any) is now pending in
				-- ChestReveal, so busy() covers the crates' ride and the card.
				if claimAndWait(voyage.shipId) then
					task.wait()
				end
			end
		end
		waitIdle()
		claiming = false
		Hud.suppress("claim", false)
	end)
end

local function show(summary: { voyages: { Ships.AwayVoyage }, total: number })
	for _, child in panel.content:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local texts = Strings.away
	for index, voyage in summary.voyages do
		local line = string.format(
			texts.line,
			Strings.seaNames[voyage.seaId] or "",
			voyage.cargo,
			Strings.resources[voyage.resourceId] or voyage.resourceId
		)
		if voyage.onBoard > 0 then
			line ..= string.format(texts.onBoard, voyage.onBoard)
		end
		local hint = VoyageEvents.hintFor(voyage.event)
		if hint ~= nil then
			line ..= texts.events[hint]
		end
		row(index, line, if hint ~= nil then Theme.gold else nil)
	end
	row(#summary.voyages + 1, string.format(texts.total, summary.total), Theme.textDim)
	local claim = Hud.button({
		Name = "ClaimAll",
		LayoutOrder = #summary.voyages + 2,
		Size = UDim2.fromOffset(220, 56),
		BackgroundColor3 = Theme.gold,
		TextColor3 = Theme.textOnGold,
		Text = texts.claimAll,
		Parent = panel.content,
	})
	claim.Activated:Connect(function()
		Juice.play("click")
		claimAll(summary.voyages)
	end)
	Hud.suppress("claim", true)
	panel.open()
	Juice.play("chime")
end

function AwayWindow.init()
	panel = Panel.create("AwayWindow", Strings.away.title, Strings.away.later, function()
		if not claiming then
			Hud.suppress("claim", false)
		end
	end)
	State.onEvent(function(event)
		if event.kind == "cargo" and event.shipId ~= nil then
			arrived[event.shipId] = true
		elseif event.kind == "refused" then
			refusals += 1
		end
	end)
	State.onChanged(function(data, _keys, full)
		if not full or checked then
			return
		end
		checked = true
		if Ships.awaySummary(data, State.gameNow(), config) == nil then
			return
		end
		task.spawn(function()
			while busy() do
				task.wait(0.5)
			end
			-- Worked out again: the wait may have changed what is ready.
			local current = State.data
			local summary = current and Ships.awaySummary(current, State.gameNow(), config)
			if summary ~= nil then
				show(summary)
			end
		end)
	end)
end

return AwayWindow
