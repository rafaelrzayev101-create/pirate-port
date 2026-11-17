-- Text for rich-text surfaces (stage 4 plan, reading 8): the chat's system
-- line (TextChannel:DisplaySystemMessage) reads rich text, so a player's
-- name in it is escaped -- `<b>` in a name would bold the rest of the
-- line. Our labels have RichText off and show the name as it is. No
-- Roblox API, so Lune tests it.

local RichText = {}

local ENTITIES = {
	["&"] = "&amp;",
	["<"] = "&lt;",
	[">"] = "&gt;",
	['"'] = "&quot;",
	["'"] = "&apos;",
}

function RichText.escape(text: string): string
	return (string.gsub(text, "[&<>\"']", ENTITIES))
end

return RichText
