-- Studio only: one summary of every client-side and shared module that
-- fails to load (src/shared/dev/RequireCheck.luau). Runs on its own, so it
-- reports even when Main stops at the first broken require.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

if not RunService:IsStudio() then
	return
end

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RequireCheck = require(Shared:WaitForChild("dev"):WaitForChild("RequireCheck"))

RequireCheck.run("client", { script.Parent, Shared })
