-- Sound effects. Every id is an audio asset uploaded by the Roblox account
-- (creator id 1, public domain, no scripts), checked through the Roblox
-- asset details API; rbxasset:// ones ship with the client. Replace any id
-- here to change a sound everywhere. `speed` is the default PlaybackSpeed.

return {
	coin = { id = "rbxassetid://127645268874265", volume = 0.5 }, -- CoinTransfer_01
	click = { id = "rbxassetid://15675032796", volume = 0.4 }, -- Roblox_UI_Small_Click
	pop = { id = "rbxassetid://15675055424", volume = 0.5 }, -- Roblox_UI_Cute_Pop
	whoosh = { id = "rbxassetid://15674975792", volume = 0.4 }, -- Roblox_UI_Whoosh_03
	-- No ship horn in the Roblox library: a low bell slowed down stands in.
	horn = { id = "rbxassetid://16480570986", volume = 0.6, speed = 0.55 }, -- Pinball_Bumper_Low_Bells_02
	splash = { id = "rbxasset://sounds/impact_water.mp3", volume = 0.5 },
	cannon = { id = "rbxassetid://3149249837", volume = 0.5 }, -- Cannon_Explode
	fanfare = { id = "rbxassetid://12222253", volume = 0.5 }, -- victory.wav
	-- SPEC_ENGAGEMENT §6.1 rarity cues (common/uncommon: click, higher for uncommon).
	chime = { id = "rbxassetid://16480570609", volume = 0.6 }, -- Pinball_Bumper_Low_Bells_04 (rare)
	chord = { id = "rbxassetid://16480570385", volume = 0.7 }, -- Pinball_Bumper_Low_Bells_05 (epic)
}
