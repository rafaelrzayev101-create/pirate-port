-- Play check through Studio's MCP (execute_luau on the Client), stage 4
-- plan, S1 (server storms), by steps (run_storm_check.py does the rest):
--   "play"    the profile's play seconds (a full sync);
--   "toast"   the toast's text and whether it shows;
--   "force"   Dev_ForceServerEvent("storm");
--   "chances" Dev_PrintChances (the line goes to Output);
--   "set"     Dev_SetPlaySeconds(%SECONDS%).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local STEP = "%STEP%"
local dev = ReplicatedStorage:WaitForChild("DevRemotes")

if STEP == "play" then
	local got = nil
	local connection = ReplicatedStorage.Remotes.State_Sync.OnClientEvent:Connect(function(payload)
		if payload.full then
			got = payload.changed
		end
	end)
	dev.Dev_Resync:FireServer()
	for _ = 1, 50 do
		if got ~= nil then
			break
		end
		task.wait(0.1)
	end
	connection:Disconnect()
	return tostring(got and got.stats and got.stats.playSeconds)
end

if STEP == "toast" then
	local gui = game:GetService("Players").LocalPlayer.PlayerGui
	local overlay = gui:FindFirstChild("Overlay")
	local zone = overlay and overlay:FindFirstChild("ToastZone")
	local toast = zone and zone:FindFirstChild("Toast")
	if toast == nil then
		return "none|false"
	end
	local shown = toast.Visible and toast.TextTransparency < 0.9
	return `{toast.Text}|{tostring(shown)}`
end

if STEP == "force" then
	dev.Dev_ForceServerEvent:FireServer("storm")
	return "sent"
end

if STEP == "chances" then
	dev.Dev_PrintChances:FireServer()
	return "sent"
end

if STEP == "set" then
	dev.Dev_SetPlaySeconds:FireServer(tonumber("%SECONDS%"))
	return "sent"
end
return "unknown step"
