--# selene: allow(global_usage) -- `shared` carries the check between MCP calls
-- Play check through Studio's MCP (execute_luau on the Client), stage 3
-- commit 5.6: a ship with an engine leaves again by itself after the
-- claim. It keeps the synced profile and the voyage events in
-- shared.ppAuto; the runner (run_autosend_check.py) brings the Studio
-- profile to sea 7 with the Studio-only Dev remotes (coins, the gates,
-- the rebuild of ship 1 into a ship of the line), puts three rainbow
-- mythic sails of sea 7 on it (a voyage of under a minute instead of an
-- hour) and an engine, sends it, and claims it once it is back.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local remotes = ReplicatedStorage:WaitForChild("Remotes")

if shared.ppAuto and shared.ppAuto.connection then
	shared.ppAuto.connection:Disconnect()
end
local pp = { data = nil, events = {}, refused = {} }
shared.ppAuto = pp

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
		if event.shipId == "ship_1" then
			table.insert(pp.events, tostring(event.kind))
		end
	end
end)
ReplicatedStorage:WaitForChild("DevRemotes"):WaitForChild("Dev_Resync"):FireServer()
return "started"
