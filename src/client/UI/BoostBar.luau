-- Active boosts with time left (the aurora: departures left), under the
-- warehouse panel.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Strings = require(ReplicatedStorage:WaitForChild("Shared").data.strings)
local State = require(script.Parent.Parent.State)
local Build = require(script.Parent.Build)
local Theme = require(script.Parent.Theme)
local Hud = require(script.Parent.Hud)

local make = Build.make

local BoostBar = {}

local label: TextLabel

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
		local aurora = data.boosts.aurora
		if aurora ~= nil and (aurora.departuresLeft or 0) > 0 then
			table.insert(lines, string.format(Strings.boosts.aurora, aurora.mult, aurora.departuresLeft))
		end
	end
	label.Visible = #lines > 0
	label.Text = table.concat(lines, "\n")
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
