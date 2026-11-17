--# selene: allow(global_usage) -- `shared` carries the check between MCP calls
-- Play check through Studio's MCP (execute_luau on the Client), stage 3
-- commit M (the cost of a profile flush), by steps (the runner
-- run_flush_cost.py does the rest):
--   "start"   keeps the synced profile in shared.ppFlush;
--   "missing" the book's shown rows not found yet, every section, at most
--             %COUNT%, as "found|total|id.variant,...";
--   "sea"     the furthest open sea.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared.logic.Catalog)
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local STEP = "%STEP%"
local COUNT = tonumber("%COUNT%") or 0

if STEP == "start" then
	local old = shared.ppFlush
	if old ~= nil and old.connection ~= nil then
		old.connection:Disconnect()
	end
	local pp = { data = nil }
	shared.ppFlush = pp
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

local pp = shared.ppFlush
local data = pp and pp.data
if data == nil then
	return "FAIL: no synced profile"
end

if STEP == "missing" then
	local found, total, list = 0, 0, {}
	for _, seaId in Catalog.sections(config) do
		for _, row in Catalog.rows(seaId, items, config) do
			total += 1
			if Catalog.has(data, row.itemId, row.variant) then
				found += 1
			elseif #list < COUNT then
				table.insert(list, `{row.itemId}.{row.variant}`)
			end
		end
	end
	return string.format("%d|%d|%s", found, total, table.concat(list, ","))
end

if STEP == "sea" then
	return tostring(data.seaUnlocked)
end
return "unknown step"
