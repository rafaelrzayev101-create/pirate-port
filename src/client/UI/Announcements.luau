-- The server's announcements (stage 3 plan, commit J; SPEC_SYSTEMS §8;
-- from stage 4 also "storm", a banner with the time left):
-- Announce(kind, playerName, data) from the server to everyone on it. For
-- "catalog_master" (a rainbow figurehead: a section's «Мастер коллекции»
-- at 100%) the full line in the chat as a system message -- unless the
-- player's «Без объявлений в чате» (settings.noChatAnnouncements) -- and a
-- short banner in the toast zone for 4 s. In Studio the last chat line
-- sent is kept on the Hud ScreenGui's attribute LastChat for the Play
-- checks (not with the chat off). The chat's line reads rich text, so the
-- name is escaped there (RichText; stage 4 plan, reading 8); the banner's
-- label shows it as it is.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Strings = require(Shared.data.strings)
local config = require(Shared.data.config)
local NumberFormat = require(Shared.logic.NumberFormat)
local State = require(script.Parent.Parent.State)
local Hud = require(script.Parent.Hud)
local Juice = require(script.Parent.Juice)
local RichText = require(script.Parent.RichText)

local Announcements = {}

local BANNER_SECONDS = 4

local function chatOff(): boolean
	local data = State.data
	return data ~= nil and data.settings ~= nil and data.settings.noChatAnnouncements == true
end

local function toChat(text: string)
	if chatOff() then
		return
	end
	if RunService:IsStudio() and Hud.gui ~= nil then
		Hud.gui:SetAttribute("LastChat", text)
	end
	local channels = TextChatService:FindFirstChild("TextChannels")
	local general = channels and channels:FindFirstChild("RBXGeneral")
	if general ~= nil and general:IsA("TextChannel") then
		general:DisplaySystemMessage(text)
	end
end

function Announcements.show(kind: string, playerName: string, data: { [string]: any })
	if kind == "storm" and type(data) == "table" and type(data.secondsLeft) == "number" then
		-- A server storm (stage 4 plan, S1): a banner only, with the time
		-- left as the server counts it.
		local secondsLeft = math.clamp(data.secondsLeft, 0, config.storms.durationMinutes * 60)
		Juice.toast(
			string.format(Strings.announce.stormBanner, config.storms.eventMult, NumberFormat.clock(secondsLeft)),
			BANNER_SECONDS
		)
		return
	end
	if
		kind == "market_event"
		and type(data) == "table"
		and type(data.resourceId) == "string"
		and type(data.secondsLeft) == "number"
	then
		-- The market event (stage 4 plan, M2): a banner with the time left.
		local secondsLeft = math.clamp(data.secondsLeft, 0, config.market.event.durationMinutes * 60)
		Juice.toast(
			string.format(
				Strings.announce.marketBanner,
				Strings.resources[data.resourceId] or data.resourceId,
				config.market.event.multiplier,
				NumberFormat.clock(secondsLeft)
			),
			BANNER_SECONDS
		)
		return
	end
	if kind == "catalog_master" and type(data) == "table" and type(data.seaId) == "number" then
		local seaId = data.seaId
		local name = tostring(playerName)
		toChat(
			string.format(Strings.announce.masterChat, RichText.escape(name), Strings.catalog.seaGenitive[seaId] or "")
		)
		Juice.toast(string.format(Strings.announce.masterBanner, name, Strings.seaNames[seaId] or ""), BANNER_SECONDS)
	end
end

function Announcements.init()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local event = remotes:WaitForChild("Announce") :: RemoteEvent
	event.OnClientEvent:Connect(Announcements.show)
end

return Announcements
