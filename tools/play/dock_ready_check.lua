--# selene: allow(global_usage) -- `shared` carries the check between MCP calls
-- Play check through Studio's MCP (execute_luau on the Client), stage 3
-- commit 5.6a: a ship back with its cargo stands at its dock. On a profile
-- past 10:00 with two ships, it claims returned ships and sells their
-- cargo until the first ship in dock order, A, is at its dock with an
-- equipped item; then it sends A (phase "sent") and, once A is back
-- (Ready, its cargo not claimed), sets phase "ready" with A's slot and
-- item. The runner (run_dock_ready_check.py) keeps "Инвентарь" open the
-- whole time and presses "Снять" and "Надеть" through user_mouse_input.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local config = require(Shared.data.config)
local Ships = require(Shared.logic.Ships)
local Slots = require(Shared.logic.Slots)
local remotes = ReplicatedStorage:WaitForChild("Remotes")

if shared.ppDock and shared.ppDock.connection then
	shared.ppDock.stop = true
	shared.ppDock.connection:Disconnect()
end
local pp = { data = nil, phase = "prep", stop = false, refused = {} }
shared.ppDock = pp

pp.connection = remotes:WaitForChild("State_Sync").OnClientEvent:Connect(function(payload)
	if payload.full or pp.data == nil then
		pp.data = {}
	end
	for key, value in payload.changed do
		pp.data[key] = value
	end
	for _, event in payload.events do
		if event.kind == "refused" then
			table.insert(pp.refused, tostring(event.reason))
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

-- The first equipped slot of a ship in slot order, or nil.
local function wornSlot(ship): (string?, any)
	for _, slotId in Slots.ids(ship.class, config) do
		if ship.equipped[slotId] ~= nil then
			return slotId, ship.equipped[slotId]
		end
	end
	return nil, nil
end

ReplicatedStorage:WaitForChild("DevRemotes"):WaitForChild("Dev_Resync"):FireServer()
task.spawn(function()
	local started = os.clock()
	while not pp.stop and pp.phase ~= "ready" and os.clock() - started < 600 do
		local d = pp.data
		if d and d.ships and d.stats then
			local now = workspace:GetServerTimeNow() - 0.25
			local order = Slots.shipOrder(d.ships)
			local a = order[1]
			local shipA = d.ships[a]
			-- Claim what is back (never A once it is sent) and sell.
			for _, shipId in order do
				local keep = pp.phase == "sent" and shipId == a
				if not keep and Ships.state(d.ships[shipId], now) == "Ready" and ready("claim" .. shipId, 2) then
					remotes.Voyage_Claim:FireServer(shipId)
				end
			end
			for _, sea in config.seas do
				local entry = d.warehouse and d.warehouse[sea.resourceId]
				if entry and entry.units + entry.goldUnits + entry.rainbowUnits > 0 and ready(sea.resourceId, 4) then
					remotes.Warehouse_Sell:FireServer(sea.resourceId, "all")
				end
			end
			if pp.phase == "prep" and shipA and shipA.voyage == nil then
				local slotId, worn = wornSlot(shipA)
				if slotId ~= nil and ready("sendA", 3) then
					pp.a, pp.slot, pp.itemId, pp.variant = a, slotId, worn.id, worn.variant
					remotes.Voyage_Send:FireServer(a)
				end
			end
			if pp.phase == "prep" and pp.a ~= nil and shipA.voyage ~= nil then
				pp.phase = "sent"
				pp.backAt = Ships.readyAt(shipA.voyage)
			end
			if pp.phase == "sent" and Ships.state(shipA, now) == "Ready" then
				pp.phase = "ready"
			end
		end
		task.wait(0.25)
	end
end)
return "started"
