-- The first-minutes funnel (SPEC_ENGAGEMENT §2): advances
-- flags.onboardingStep from the profile's state and logs each newly
-- reached step once, in order, with
-- AnalyticsService:LogOnboardingFunnelStepEvent(player, step, stepName).

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local NumberFormat = require(Shared.logic.NumberFormat)
local Onboarding = require(Shared.logic.Onboarding)
local items = require(Shared.data.items)
local config = require(Shared.data.config)
local PlayerData = require(script.Parent.PlayerData)

local OnboardingService = {}

local function logStep(player: Player, step: number, name: string)
	-- Studio only: play time at each step, to hold a Play test against the
	-- SPEC_ENGAGEMENT §2 timeline (tools/studio_log.py shows it).
	if RunService:IsStudio() then
		local data = PlayerData.get(player)
		local played = if data ~= nil then NumberFormat.clock(data.stats.playSeconds) else "?"
		print(`[Funnel] step {step} {name} · play {played}`)
	end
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
	-- Step 12 at 15:00 of play, once (commit G).
	if Onboarding.min15Due(data, config) then
		local marked = PlayerData.update(player, function(profile)
			return Onboarding.markMin15(profile, config)
		end)
		if marked then
			logStep(player, Onboarding.MIN15.step, Onboarding.MIN15.name)
		end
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
