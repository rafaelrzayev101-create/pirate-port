--# selene: allow(global_usage) -- `shared` carries the check between MCP calls
-- Play check through Studio's MCP (execute_luau on the Client), stage 4
-- plan, M2: the market event. The runner (run_market_event_check.py) calls
-- one step a time (%STEP%):
--   "setup"   follow State_Sync into shared.ppMarket (the profile and coin
--             events), resync; report play seconds and the furthest sea;
--   "market"  the folder's Event, EventSecondsLeft and %RES%'s price;
--   "toast"   the toast's text and whether it shows;
--   "lines"   the warehouse's %RES% price line (text, colour, font size,
--             the "x2" pill: shown, its text, its text's size, whether it
--             overlaps any other visible text or button on screen) and the
--             boosts bar's text;
--   "expect"  the coins a sale of %UNITS% of %RES% would give at the shown
--             price (the folder's, x2 for a player past 10:00 on the
--             event's resource), by the profile's sale multiplier;
--   "state"   coin events and the last one's amount.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Market = require(Shared.logic.Market)
local Warehouse = require(Shared.logic.Warehouse)
local config = require(Shared.data.config)
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local devRemotes = ReplicatedStorage:WaitForChild("DevRemotes")
local gui = Players.LocalPlayer.PlayerGui
local step = "%STEP%"

if step == "setup" then
	if shared.ppMarket and shared.ppMarket.connection then
		shared.ppMarket.connection:Disconnect()
	end
	local pp = { data = nil, coinEvents = 0, lastCoins = 0 }
	shared.ppMarket = pp
	pp.connection = remotes:WaitForChild("State_Sync").OnClientEvent:Connect(function(payload)
		if payload.full or pp.data == nil then
			pp.data = {}
		end
		for key, value in payload.changed do
			pp.data[key] = value
		end
		for _, event in payload.events do
			if event.kind == "coins" then
				pp.coinEvents += 1
				pp.lastCoins = event.amount
			end
		end
	end)
	devRemotes:WaitForChild("Dev_Resync"):FireServer()
	local deadline = os.clock() + 10
	while pp.data == nil or pp.data.stats == nil do
		if os.clock() > deadline then
			return "no profile"
		end
		task.wait(0.2)
	end
	return `ready play={pp.data.stats.playSeconds} sea={pp.data.seaUnlocked}`
elseif step == "market" then
	local market = ReplicatedStorage:WaitForChild("Market")
	return string.format(
		"event=%s left=%s price=%s",
		tostring(market:GetAttribute("Event")),
		tostring(market:GetAttribute("EventSecondsLeft")),
		tostring(market:GetAttribute("%RES%"))
	)
elseif step == "toast" then
	local overlay = gui:FindFirstChild("Overlay")
	local zone = overlay and overlay:FindFirstChild("ToastZone")
	local toast = zone and zone:FindFirstChild("Toast")
	if toast == nil then
		return "none|false"
	end
	return `{toast.Text}|{tostring(toast.Visible and toast.TextTransparency < 0.9)}`
elseif step == "lines" then
	local frame = gui:FindFirstChild("%RES%", true)
	local price = frame and frame:FindFirstChild("Price")
	if price == nil or not price:IsA("TextLabel") then
		return "price=none|color=none|px=-1|tag=false|tagtext=none|tagpx=-1|overlap=none|boosts=none"
	end
	local tag = price:FindFirstChild("EventTag") :: TextLabel?
	-- Whether the pill's box meets any other visible text or button.
	local overlap = "none"
	if tag ~= nil and tag.Visible then
		local a0, a1 = tag.AbsolutePosition, tag.AbsolutePosition + tag.AbsoluteSize
		for _, other in gui:GetDescendants() do
			if
				other ~= tag
				and (other:IsA("TextLabel") or other:IsA("TextButton") or other:IsA("ImageButton"))
				and other.Visible
				and other:FindFirstAncestorWhichIsA("ScreenGui") ~= nil
				and (other:FindFirstAncestorWhichIsA("ScreenGui") :: ScreenGui).Enabled
			then
				local text = if other:IsA("TextLabel") or other:IsA("TextButton") then other.Text else "img"
				if text ~= "" then
					local b0, b1 = other.AbsolutePosition, other.AbsolutePosition + other.AbsoluteSize
					local hidden = false
					local node = other.Parent
					while node ~= nil and node:IsA("GuiObject") do
						hidden = hidden or not node.Visible
						node = node.Parent
					end
					-- The price label is the pill's parent; its own text box is checked by the gap.
					if
						not hidden
						and other ~= price
						and a0.X < b1.X
						and b0.X < a1.X
						and a0.Y < b1.Y
						and b0.Y < a1.Y
					then
						overlap = other:GetFullName()
						break
					end
				end
			end
		end
		local textRight = price.AbsolutePosition.X + price.AbsoluteSize.X
		if a0.X < textRight then
			overlap = "the price's own label"
		end
	end
	local boosts = gui:FindFirstChild("Boosts", true)
	return string.format(
		"price=%s|color=%s|px=%d|tag=%s|tagtext=%s|tagpx=%d|overlap=%s|boosts=%s",
		price.Text,
		price.TextColor3:ToHex():upper(),
		price.TextBounds.Y,
		tostring(tag ~= nil and tag.Visible),
		tag and tag.Text or "none",
		tag and tag.TextBounds.Y or -1,
		overlap,
		boosts and boosts:IsA("TextLabel") and (boosts.Text:gsub("\n", " / ")) or "none"
	)
elseif step == "expect" then
	local pp = shared.ppMarket
	local market = ReplicatedStorage:WaitForChild("Market")
	local event = market:GetAttribute("Event")
	local quietOver = pp.data.stats.playSeconds >= config.ftue.quietEvents.untilSeconds
	local shown = Market.shownPrice(
		market:GetAttribute("%RES%") :: number,
		nil,
		if typeof(event) == "string" then event else nil,
		"%RES%",
		quietOver,
		config
	) :: number
	local seaId = Warehouse.seaOf("%RES%", config) :: number
	local mult = Warehouse.saleMultiplier(pp.data, seaId, workspace:GetServerTimeNow(), config)
	return string.format(
		"expect=%.2f price=%.4f mult=%.3f",
		(tonumber("%UNITS%") :: number) * shown * mult,
		shown,
		mult
	)
elseif step == "state" then
	local pp = shared.ppMarket
	return `coinEvents={pp.coinEvents} lastCoins={pp.lastCoins} play={pp.data.stats.playSeconds}`
end
return "unknown step " .. step
