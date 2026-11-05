-- The first-minutes funnel (SPEC_ENGAGEMENT §2): advances
-- flags.onboardingStep from the profile's state and logs each newly
-- reached step once, in order, with
-- AnalyticsService:LogOnboardingFunnelStepEvent(player, step, stepName).

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Onboarding = require(Shared.logic.Onboarding)
local items = require(Shared.data.items)
local PlayerData = require(script.Parent.PlayerData)

local OnboardingService = {}

local function logStep(player: Player, step: number, name: string)
	local ok, err = pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, name)
	end)
	if not ok then
		warn(`[Onboarding] funnel step {step} {name} for {player.Name} not logged: {err}`)
	end
end

local function advance(player: Player)
	local data = PlayerData.get(player)
	if data == nil then
		return
	end
	local nextStep = Onboarding.STEPS[data.flags.onboardingStep + 1]
	if nextStep == nil or not nextStep.done(data, items) then
		return
	end
	local reached = PlayerData.update(player, function(profile)
		return Onboarding.advance(profile, items)
	end)
	for _, entry in reached or {} do
		logStep(player, entry.step, entry.name)
	end
end

function OnboardingService.init()
	PlayerData.onLoaded(function(player)
		advance(player)
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				advance(player)
			end
		end
	end)
end

return OnboardingService
