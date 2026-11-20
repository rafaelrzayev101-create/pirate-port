-- Active boosts with time left (the aurora: departures left), under the
-- warehouse panel. During a server storm (stage 4 plan, S1-S2), for a
-- player with 10:00 of play, also one line: the storm, its time left and
-- its shared goal in percent, from the server's attributes on
-- ReplicatedStorage.Storm (checked, for show only) -- one line, not two;
-- during the market event (M2) for a player with 10:00 of play and its
-- sea open, one more: its resource, x and time left (ReplicatedStorage.
-- Market). A storm, the event and boosts at once make the column longer:
-- the phone's check that it stays clear of the goal bar is the owner's
-- batch (stage 4 plan, «Проверки в Play», п. 2).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ships = require(Shared.logic.Ships)
local Warehouse = require(Shared.logic.Warehouse)
local Strings = require(Shared.data.strings)
local config = require(Shared.data.config)
local State = require(script.Parent.Parent.State)
local Build = require(script.Parent.Build)
local Theme = require(script.Parent.Theme)
local Hud = require(script.Parent.Hud)

local make = Build.make

local BoostBar = {}

local label: TextLabel
local LINE_HEIGHT = 24

local function clock(seconds: number): string
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local function refresh()
	local data = State.data
	local lines = {}
	if data ~= nil and data.boosts ~= nil then
		local now = State.serverNow()
		for _, name in { "luck", "coins", "caravan" } do
			local boost = data.boosts[name]
			if boost ~= nil and boost.expiresAt > now then
				local left = math.floor(boost.expiresAt - now)
				table.insert(lines, string.format(Strings.boosts[name], boost.mult, clock(left)))
			end
		end
		local aurora = Ships.activeAurora(data)
		if aurora ~= nil then
			table.insert(lines, string.format(Strings.boosts.aurora, aurora.mult, aurora.departuresLeft))
		end
		local storm = ReplicatedStorage:FindFirstChild("Storm")
		local quietOver = data.stats ~= nil and (data.stats.playSeconds or 0) >= config.ftue.quietEvents.untilSeconds
		if storm ~= nil and quietOver and storm:GetAttribute("Active") == true then
			local left = storm:GetAttribute("SecondsLeft")
			local progress = storm:GetAttribute("GoalProgress")
			if
				typeof(left) == "number"
				and left > 0
				and left < math.huge
				and typeof(progress) == "number"
				and progress >= 0
				and progress <= 1
			then
				local percent = math.floor(progress * 100)
				local text =
					string.format(Strings.boosts.storm, config.storms.eventMult, clock(math.floor(left)), percent)
				table.insert(lines, text)
			end
		end
		-- The market event (stage 4 plan, M2): its resource, x and the time
		-- left -- the warehouse's price line only carries "x2" (a longer tag
		-- would shrink its font).
		local market = ReplicatedStorage:FindFirstChild("Market")
		local resourceId = market and market:GetAttribute("Event")
		local eventLeft = market and market:GetAttribute("EventSecondsLeft")
		-- As the banner: only with the resource's sea open.
		local seaId = if typeof(resourceId) == "string" then Warehouse.seaOf(resourceId, config) else nil
		if
			quietOver
			and seaId ~= nil
			and (data.seaUnlocked or 0) >= seaId
			and typeof(eventLeft) == "number"
			and eventLeft > 0
			and eventLeft < math.huge
		then
			table.insert(
				lines,
				string.format(
					Strings.boosts.market,
					Strings.resources[resourceId] or resourceId,
					config.market.event.multiplier,
					clock(math.floor(eventLeft))
				)
			)
		end
	end
	label.Visible = #lines > 0
	label.Text = table.concat(lines, "\n")
	-- A line's height each, so the storm's line over a boost or two
	-- doesn't shrink every line below the phone's 14 px.
	label.Size = UDim2.new(1, 0, 0, LINE_HEIGHT * math.max(1, #lines))
end

function BoostBar.init()
	label = make("TextLabel", {
		Name = "Boosts",
		-- In the left column under the warehouse (the top row is the toast
		-- zone): one line per active boost.
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 48),
		BackgroundTransparency = 1,
		Font = Theme.font,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.green,
		Visible = false,
		Parent = Hud.leftColumn,
	}, { make("UIStroke", { Thickness = 2, Transparency = 0.3 }) })
	task.spawn(function()
		while true do
			refresh()
			task.wait(1)
		end
	end)
end

return BoostBar
