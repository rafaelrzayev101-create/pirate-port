local fs = require("@lune/fs")
local Testkit = require("./testkit")

local t = Testkit.new("Theme")

local UI = "src/client/UI"
local FORBIDDEN = { "Color3%.%a+%(", "BrickColor", "Enum%.Font%.", "Font%.new", "Font%.from%a+" }

t:test("colours and fonts live in Theme.luau only", function()
	for _, file in fs.readDir(UI) do
		if file ~= "Theme.luau" and string.match(file, "%.luau$") then
			local source = fs.readFile(`{UI}/{file}`)
			local lineNumber = 0
			for line in string.gmatch(source .. "\n", "([^\n]*)\n") do
				lineNumber += 1
				for _, pattern in FORBIDDEN do
					Testkit.expectTrue(
						string.find(line, pattern) == nil,
						`{UI}/{file}:{lineNumber} uses {pattern} -- move it to Theme.luau`
					)
				end
			end
		end
	end
end)

return t
