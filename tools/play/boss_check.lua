--# selene: allow(global_usage) -- `shared` carries the check between MCP calls
-- Play check through Studio's MCP (execute_luau on the Client), stage 3
-- commit E: the boss of sea 2 on the Studio profile (sea 2 or further
-- open). It keeps the synced profile and the boss events in shared.ppBoss;
-- the runner (run_boss_check.py) waits for the boss to open, reads the
-- bar, gives the fleet power with the Studio-only Dev_GrantItem and
-- Ship_Equip, presses «В бой» through user_mouse_input and checks the
-- chest, the profile and a second fight the same day (boss_rested).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local remotes = ReplicatedStorage:WaitForChild("Remotes")

if shared.ppBoss and shared.ppBoss.connection then
	shared.ppBoss.connection:Disconnect()
end
local pp = { data = nil, fights = {}, refused = {}, opened = {} }
shared.ppBoss = pp

pp.connection = remotes:WaitForChild("State_Sync").OnClientEvent:Connect(function(payload)
	if payload.full or pp.data == nil then
		pp.data = {}
	end
	for key, value in payload.changed do
		pp.data[key] = value
	end
	for _, event in payload.events do
		if event.kind == "boss_fight" then
			table.insert(pp.fights, event)
		elseif event.kind == "boss_available" then
			table.insert(pp.opened, tostring(event.bossId))
		elseif event.kind == "refused" then
			table.insert(pp.refused, tostring(event.reason))
		end
	end
end)
ReplicatedStorage:WaitForChild("DevRemotes"):WaitForChild("Dev_Resync"):FireServer()
return "started"
