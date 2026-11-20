-- The two- and three-client check starts only in Studio, with two players
-- or more, on "/multicheck" (stage 4 plan, P5, reading 15).
local Testkit = require("./testkit")
local MultiCheck = require("../src/shared/util/MultiCheck")

local t = Testkit.new("MultiCheck")

t:test("only in Studio, with two players or more, on the command", function()
	Testkit.expectTrue(MultiCheck.allowed(true, 2, "/multicheck"))
	Testkit.expectTrue(MultiCheck.allowed(true, 3, "  /MultiCheck "), "case and spaces")
	Testkit.expectEqual(MultiCheck.allowed(false, 3, "/multicheck"), false, "a live server")
	Testkit.expectEqual(MultiCheck.allowed(true, 1, "/multicheck"), false, "one player's Play")
	Testkit.expectEqual(MultiCheck.allowed(true, 3, "hello"), false, "any other message")
	Testkit.expectEqual(MultiCheck.allowed(true, 3, "/multicheck now"), false, "more after it")
	Testkit.expectEqual(MultiCheck.allowed(true, 3, nil), false, "no text")
end)

return t
