-- The shore's foam (docs/STYLE.md, water; stage 4 plan, L1): every part the
-- server tags Tags.FOAM sways its transparency between its FoamMin and
-- FoamMax attributes, one full cycle in FoamPeriod seconds, as a slow
-- breathing of the surf. Each client moves its own copy; no flash, so
-- reduceFlash leaves it alone.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Tags = require(ReplicatedStorage:WaitForChild("Shared").util.Tags)

local ShoreFoam = {}

function ShoreFoam.init()
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for index, instance in CollectionService:GetTagged(Tags.FOAM) do
			if instance:IsA("BasePart") then
				local low = instance:GetAttribute("FoamMin")
				local high = instance:GetAttribute("FoamMax")
				local period = instance:GetAttribute("FoamPeriod")
				if
					typeof(low) == "number"
					and typeof(high) == "number"
					and typeof(period) == "number"
					and period > 0
				then
					local wave = (1 + math.sin(2 * math.pi * (now / period + index * 0.25))) / 2
					instance.Transparency = low + (high - low) * wave
				end
			end
		end
	end)
end

return ShoreFoam
