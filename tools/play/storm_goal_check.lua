-- Play check through Studio's MCP (execute_luau on the Client), stage 4
-- plan, S2 (the storm's shared goal), by steps (run_storm_goal_check.py
-- does the rest):
--   "boosts"  the boost bar's text, its lines joined by " / ";
--   "goal"    ReplicatedStorage.Storm: "Active|SecondsLeft|GoalProgress";
--   "force"   Dev_ForceServerEvent("storm");
--   "fill"    Dev_StormGoalFill(%COINS%);
--   "sell"    Warehouse_Sell("%RESOURCE%", %UNITS%);
--   "set"     Dev_SetPlaySeconds(%SECONDS%);
--   "forget"  Dev_ResetStormEgg (the last storm egg forgotten);
--   "measure" the font TextScaled gives the boost bar's widest storm line
--             ("... · 4:59 · цель 100%") in one line's height: "px|fits".
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local STEP = "%STEP%"
local dev = ReplicatedStorage:WaitForChild("DevRemotes")

if STEP == "boosts" then
	local gui = game:GetService("Players").LocalPlayer.PlayerGui
	local label = gui:FindFirstChild("Boosts", true)
	if label == nil or not label.Visible then
		return ""
	end
	return (string.gsub(label.Text, "\n", " / "))
end

if STEP == "goal" then
	local storm = ReplicatedStorage:FindFirstChild("Storm")
	if storm == nil then
		return "none"
	end
	return `{tostring(storm:GetAttribute("Active"))}|{tostring(storm:GetAttribute("SecondsLeft"))}|{tostring(
		storm:GetAttribute("GoalProgress")
	)}`
end

if STEP == "force" then
	dev.Dev_ForceServerEvent:FireServer("storm")
	return "sent"
end

if STEP == "fill" then
	dev.Dev_StormGoalFill:FireServer(tonumber("%COINS%"))
	return "sent"
end

if STEP == "sell" then
	ReplicatedStorage.Remotes.Warehouse_Sell:FireServer("%RESOURCE%", tonumber("%UNITS%"))
	return "sent"
end

if STEP == "measure" then
	local gui = game:GetService("Players").LocalPlayer.PlayerGui
	local label = gui:FindFirstChild("Boosts", true)
	if label == nil then
		return "0|false"
	end
	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local Strings = require(Shared.data.strings)
	local config = require(Shared.data.config)
	local TextService = game:GetService("TextService")
	local text = string.format(Strings.boosts.storm, config.storms.eventMult, "4:59", 100)
	local width, height = label.AbsoluteSize.X, 24
	for size = 100, 1, -1 do
		local bounds = TextService:GetTextSize(text, size, label.Font, Vector2.new(width, 1e5))
		if bounds.Y <= height + 0.5 and bounds.X <= width + 0.5 then
			return `{size}|true`
		end
	end
	return "0|false"
end

if STEP == "forget" then
	dev.Dev_ResetStormEgg:FireServer()
	return "sent"
end

if STEP == "set" then
	dev.Dev_SetPlaySeconds:FireServer(tonumber("%SECONDS%"))
	return "sent"
end
return "unknown step"
