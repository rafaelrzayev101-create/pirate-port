-- When the two- and three-client check may start (stage 4 plan, P5,
-- reading 15): only in Studio, with two players or more, and only on the
-- owner's command "/multicheck" typed in a client's chat. Pure, so Lune
-- tests it (tests/multi_check.spec.luau); DevMultiClient asks it.

local MultiCheck = {}

MultiCheck.COMMAND = "/multicheck"

function MultiCheck.allowed(isStudio: boolean, players: number, text: string?): boolean
	if not isStudio or players < 2 or type(text) ~= "string" then
		return false
	end
	return string.lower((string.gsub(text, "^%s*(.-)%s*$", "%1"))) == MultiCheck.COMMAND
end

return MultiCheck
