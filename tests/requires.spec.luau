-- String requires must mean the same file in Lune (relative to the file's
-- directory) and in Roblox (relative to the ModuleScript's parent). They
-- do for a sibling module in the same folder of a module that is not an
-- init file -- in an init.luau Roblox resolves "./" from the folder's
-- parent instead. So: no init files under src, and every string require
-- in src is "./Name" naming a sibling .luau file. tools/typecheck.sh checks
-- the Roblox side through the Rojo sourcemap.

local fs = require("@lune/fs")
local Testkit = require("./testkit")

local t = Testkit.new("Requires")

local function walk(dir: string, visit: (path: string, name: string) -> ())
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			walk(path, visit)
		else
			visit(path, name)
		end
	end
end

t:test("no init files under src", function()
	walk("src", function(path, name)
		Testkit.expectTrue(string.match(name, "^init[%.%w]*$") == nil, `{path} is an init file`)
	end)
end)

t:test("every string require in src names a sibling module", function()
	local checked = 0
	walk("src", function(path, name)
		if not string.match(name, "%.luau$") then
			return
		end
		local dir = string.match(path, "^(.*)/[^/]+$") :: string
		local source = fs.readFile(path)
		for target in string.gmatch(source, 'require%("([^"]+)"%)') do
			checked += 1
			local sibling = string.match(target, "^%./([%w_]+)$")
			Testkit.expectTrue(sibling ~= nil, `{path}: require("{target}") is not "./Sibling"`)
			Testkit.expectTrue(fs.isFile(`{dir}/{sibling}.luau`), `{path}: {target} has no file next to it`)
		end
	end)
	Testkit.expectTrue(checked > 0, "found no string requires at all")
end)

return t
