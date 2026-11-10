--# selene: allow(global_usage) -- `shared` keeps the check's state between MCP calls
-- Play check through Studio's MCP (execute_luau on the Client), stage 3
-- part 1 commit 3: two presses of the rebuild button in a row send one
-- request. On a profile past gate 3 with a boat left (after
-- tools/play/run_ftue.py), it plays voyages until the sloop is affordable
-- and the boat is back at its dock, keeps the boat there and sets
-- shared.ppButton.ready; the runner (run_rebuild_button.py) then presses
-- "Верфь"'s rebuild button twice through user_mouse_input. This counts the
-- server's answers: one class purchase and no refusal means the second
-- press sent nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local config = require(Shared.data.config)
local Ships = require(Shared.logic.Ships)
local Shipyard = require(Shared.logic.Shipyard)
local remotes = ReplicatedStorage:WaitForChild("Remotes")

if shared.ppButton and shared.ppButton.connection then
	shared.ppButton.stop = true
	shared.ppButton.connection:Disconnect()
end
local pp = { log = {}, data = nil, ready = false, stop = false, purchases = 0, refused = {}, t0 = os.clock() }
shared.ppButton = pp

local function log(text: string)
	table.insert(pp.log, string.format("%6.1fs %s", os.clock() - pp.t0, text))
end

pp.connection = remotes:WaitForChild("State_Sync").OnClientEvent:Connect(function(payload)
	if payload.full or pp.data == nil then
		pp.data = {}
	end
	for key, value in payload.changed do
		pp.data[key] = value
	end
	for _, event in payload.events do
		if event.kind == "purchase" and event.what == "class" then
			pp.purchases += 1
			log("purchase class " .. tostring(event.classId) .. " " .. tostring(event.shipId))
		elseif event.kind == "refused" then
			table.insert(pp.refused, event.reason)
			log("refused " .. tostring(event.reason))
		end
	end
end)

local lastAction = {}
local function ready(key: string, gap: number): boolean
	if lastAction[key] and os.clock() - lastAction[key] < gap then
		return false
	end
	lastAction[key] = os.clock()
	return true
end
local function fire(name: string, ...)
	log(name .. " " .. table.concat(table.pack(...) :: any, " ", 1, select("#", ...)))
	remotes:WaitForChild(name):FireServer(...)
end

local function step(d)
	local now = workspace:GetServerTimeNow() - 0.25
	local offer = Shipyard.rebuildOffer(d, config, now)
	local price = if offer then offer.price else math.huge
	for shipId, ship in d.ships do
		local state = Ships.state(ship, now)
		if state == "Ready" and ready("claim" .. shipId, 2) then
			fire("Voyage_Claim", shipId)
		elseif state == "Idle" and ready("send" .. shipId, 2) then
			-- The boat stays at its dock once the coins are there.
			local hold = ship.class == "boat" and d.coins >= price
			if not hold then
				fire("Voyage_Send", shipId)
			end
		end
	end
	if not pp.ready then
		for _, seaDef in config.seas do
			local entry = d.warehouse[seaDef.resourceId]
			if
				entry
				and entry.units + entry.goldUnits + entry.rainbowUnits > 0
				and ready("sell" .. seaDef.resourceId, 4)
			then
				fire("Warehouse_Sell", seaDef.resourceId, "all")
			end
		end
	end
	if not pp.ready and offer ~= nil and offer.blocker == nil then
		pp.ready = true
		pp.coinsBefore = d.coins
		pp.price = offer.price
		log(`ready: {offer.shipId} docked, {d.coins} coins, price {offer.price}`)
	end
end

ReplicatedStorage:WaitForChild("DevRemotes"):WaitForChild("Dev_Resync"):FireServer()
task.spawn(function()
	while not pp.stop do
		local d = pp.data
		if d and d.ships and d.stats then
			local ok, err = pcall(step, d)
			if not ok then
				log("check error: " .. tostring(err))
			end
		end
		task.wait(0.25)
	end
	pp.connection:Disconnect()
end)
return "started"
