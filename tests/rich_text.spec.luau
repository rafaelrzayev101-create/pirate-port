-- Stage 4 plan, P3 (reading 8): a player's name in the chat's rich-text
-- system line is escaped.
local Testkit = require("./testkit")
local RichText = require("../src/client/UI/RichText")

local t = Testkit.new("RichText")

t:test("the five markup characters become entities", function()
	Testkit.expectEqual(
		RichText.escape([[<b>A&B</b> "q" 'a']]),
		"&lt;b&gt;A&amp;B&lt;/b&gt; &quot;q&quot; &apos;a&apos;"
	)
end)

t:test("an ordinary name stays as it is", function()
	Testkit.expectEqual(RichText.escape("Капитан_Флинт 7"), "Капитан_Флинт 7")
end)

t:test("an escaped name is not unescaped by a second pass", function()
	Testkit.expectEqual(RichText.escape(RichText.escape("&")), "&amp;amp;")
end)

return t
