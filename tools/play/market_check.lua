--# selene: allow(global_usage) -- `shared` carries the check between MCP calls
-- Play check through Studio's MCP (execute_luau on the Client), stage 4
-- plan, M1 (prices and trends in the warehouse), by steps (the runner
-- run_market_check.py does the rest):
--   "attrs"    the shared markets on ReplicatedStorage.Market: every
--              resource of a "server" sea has a finite positive price and
--              a price a minute ago; an own market (fish) has none;
--              "ok|<detail>" or "bad|<detail>";
--   "start"    keeps the synced profile in shared.ppMarket (Dev_Resync);
--   "fish"     the profile's market entry of fish as "S|at" ("none");
--   "price"    %RESOURCE%'s attribute price now;
--   "label"    %RESOURCE%'s warehouse line price label: "text|R,G,B";
--   "sale"     Dev_MarketSale(%RESOURCE%, %UNITS%) once;
--   "garbage"  Dev_MarketSale with garbage and refused resources.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local config = require(Shared.data.config)
local STEP = "%STEP%"

local market = ReplicatedStorage:WaitForChild("Market", 10)

if STEP == "attrs" then
	if market == nil then
		return "bad|no ReplicatedStorage.Market"
	end
	local bad, count = {}, 0
	for _, sea in config.seas do
		local now, before = market:GetAttribute(sea.resourceId), market:GetAttribute(`{sea.resourceId}_before`)
		if sea.marketScope == "server" then
			count += 1
			for _, value in { now, before } do
				if typeof(value) ~= "number" or not (value > 0 and value < math.huge) then
					table.insert(bad, `{sea.resourceId}={tostring(value)}`)
				end
			end
		elseif now ~= nil or before ~= nil then
			table.insert(bad, `{sea.resourceId} (own market) has a price`)
		end
	end
	return if #bad == 0 then `ok|{count} shared resources` else `bad|{table.concat(bad, ", ")}`
end

if STEP == "price" then
	return tostring(market and market:GetAttribute("%RESOURCE%"))
end

if STEP == "sale" then
	ReplicatedStorage.DevRemotes.Dev_MarketSale:FireServer("%RESOURCE%", tonumber("%UNITS%"))
	return "sent"
end

if STEP == "garbage" then
	local remote = ReplicatedStorage.DevRemotes.Dev_MarketSale
	for _, args in
		{
			{ "%RESOURCE%", "x" },
			{ "%RESOURCE%", -1 },
			{ "%RESOURCE%", 0.5 },
			{ "%RESOURCE%", 0 / 0 },
			{ "%RESOURCE%", 1e8 },
			{ "fish", 100 },
			{ "nope", 5 },
			{ 7, 5 },
		}
	do
		remote:FireServer(args[1], args[2])
	end
	return "sent"
end

if STEP == "label" then
	local gui = game:GetService("Players").LocalPlayer.PlayerGui
	local lines = gui:FindFirstChild("Lines", true)
	local row = lines and lines:FindFirstChild("%RESOURCE%")
	local label = row and row:FindFirstChild("Price")
	if label == nil then
		return "none|"
	end
	local c = label.TextColor3
	return string.format("%s|%d,%d,%d", label.Text, c.R * 255 + 0.5, c.G * 255 + 0.5, c.B * 255 + 0.5)
end

if STEP == "start" then
	local old = shared.ppMarket
	if old ~= nil and old.connection ~= nil then
		old.connection:Disconnect()
	end
	local pp = { data = nil }
	shared.ppMarket = pp
	pp.connection = ReplicatedStorage.Remotes.State_Sync.OnClientEvent:Connect(function(payload)
		if payload.full or pp.data == nil then
			pp.data = {}
		end
		for key, value in payload.changed do
			pp.data[key] = value
		end
	end)
	ReplicatedStorage.DevRemotes.Dev_Resync:FireServer()
	return "started"
end

if STEP == "fish" then
	local pp = shared.ppMarket
	local data = pp and pp.data
	if data == nil then
		return "FAIL: no synced profile"
	end
	local entry = (data.market or {}).fish
	return if entry == nil then "none" else string.format("%.6f|%d", entry.S, entry.at)
end
return "unknown step"
