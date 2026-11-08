--# selene: allow(global_usage) -- `shared` carries the check between MCP calls
-- Play check through Studio's MCP (execute_luau on the Client), stage 3
-- part 4 commit 3: "Снять" at the dock, none at sea. On a profile past
-- 10:00 with two ships (after tools/play/run_ftue.py), it claims returned
-- ships, sells their cargo and keeps them at their docks until one of them, A, is at its
-- dock with an equipped item and the other, B, is sent to sea; then it
-- sets shared.ppUnequip.ready with A's slot and item. The runner
-- (run_unequip_check.py) presses "Снять" on A's row and "Надеть" on the
-- item's hold row through user_mouse_input and reads the result.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local config = require(Shared.data.config)
local Ships = require(Shared.logic.Ships)
local Slots = require(Shared.logic.Slots)
local remotes = ReplicatedStorage:WaitForChild("Remotes")

if shared.ppUnequip and shared.ppUnequip.connection then
	shared.ppUnequip.stop = true
	shared.ppUnequip.connection:Disconnect()
end
local pp = { data = nil, ready = false, stop = false, refused = {}, log = {} }
shared.ppUnequip = pp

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
	while not pp.stop and not pp.ready and os.clock() - started < 600 do
		local d = pp.data
		if d and d.ships and d.stats then
			local now = workspace:GetServerTimeNow() - 0.25
			local order = Slots.shipOrder(d.ships)
			-- Claim whatever is back and sell the cargo (a full warehouse
			-- keeps a ship's cargo, and the ship, at sea); send nothing until
			-- A is chosen.
			for _, shipId in order do
				if Ships.state(d.ships[shipId], now) == "Ready" and ready("claim" .. shipId, 2) then
					remotes.Voyage_Claim:FireServer(shipId)
				end
			end
			for _, sea in config.seas do
				local entry = d.warehouse and d.warehouse[sea.resourceId]
				if entry and entry.units + entry.goldUnits + entry.rainbowUnits > 0 and ready(sea.resourceId, 4) then
					remotes.Warehouse_Sell:FireServer(sea.resourceId, "all")
				end
			end
			local a, b = order[1], order[2]
			local shipA, shipB = d.ships[a], b and d.ships[b]
			if shipA and shipB and shipA.voyage == nil then
				local slotId, worn = wornSlot(shipA)
				if slotId ~= nil then
					if shipB.voyage == nil and ready("sendB", 3) then
						remotes.Voyage_Send:FireServer(b)
					elseif shipB.voyage ~= nil and Ships.state(shipB, now) == "AtSea" then
						pp.a, pp.b, pp.slot, pp.itemId, pp.variant = a, b, slotId, worn.id, worn.variant
						pp.ready = true
					end
				end
			end
		end
		task.wait(0.25)
	end
end)
return "started"
