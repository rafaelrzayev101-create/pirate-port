-- The book's rainbow cosmetics (stage 3 plan, commit J): every part or
-- text the server tags "RainbowCosmetic" -- the master's rainbow
-- figurehead, the secret title over a head -- and the rainbow names and
-- marks of the interface (ItemView.paintVariant) turn round the hues here,
-- as a rainbow pet does (Theme.rainbowAt). Each client colours its own
-- copy; the server keeps the base colour.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Tags = require(ReplicatedStorage:WaitForChild("Shared").util.Tags)
local Theme = require(script.Parent.Theme)

local RainbowCosmetics = {}

RainbowCosmetics.TAG = Tags.RAINBOW
-- Rounds of the hues a second (docs/STYLE.md: one in Theme.rainbowPeriod).
local SPEED = 1 / Theme.rainbowPeriod

function RainbowCosmetics.init()
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for index, instance in CollectionService:GetTagged(RainbowCosmetics.TAG) do
			local color = Theme.rainbowAt(now * SPEED + index * 0.2)
			if instance:IsA("BasePart") then
				instance.Color = color
			elseif instance:IsA("TextLabel") then
				instance.TextColor3 = color
			elseif instance:IsA("GuiObject") then
				instance.BackgroundColor3 = color
			end
		end
	end)
end

return RainbowCosmetics
