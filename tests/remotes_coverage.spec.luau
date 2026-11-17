-- Stage 4 plan, P1: every client -> server Remote has both a handler and a
-- schema. RemoteGuard checks the arguments by the schema before the
-- handler (SPEC_SYSTEMS §9), so a handler without a schema would never be
-- reached and a schema without a handler would take calls into nothing.
-- The handlers are the `Remotes.handle("<name>", ...)` calls in src/server,
-- read as text; the Studio-only Remotes (DevService, folder DevRemotes)
-- are not registered through Remotes.handle and stay out of both sets.

local fs = require("@lune/fs")
local Testkit = require("./testkit")
local RemoteSchemas = require("../src/shared/logic/RemoteSchemas")

local t = Testkit.new("RemotesCoverage")

local function walk(dir: string, visit: (path: string) -> ())
	for _, name in fs.readDir(dir) do
		local path = `{dir}/{name}`
		if fs.isDir(path) then
			walk(path, visit)
		elseif string.match(name, "%.luau$") then
			visit(path)
		end
	end
end

-- Every handled name and where; a call whose name isn't a string literal
-- is reported, since the text scan can't read it.
local function handled(): ({ [string]: string }, { string })
	local names, opaque = {}, {}
	walk("src/server", function(path)
		local source = fs.readFile(path)
		for rest in string.gmatch(source, "Remotes%.handle%(([^\n]*)") do
			local name = string.match(rest, '^"([%w_]+)"')
			if name ~= nil then
				Testkit.expectTrue(names[name] == nil, `{name} is handled twice: {names[name]} and {path}`)
				names[name] = path
			elseif not string.match(rest, "^name: string") then
				-- The definition `function Remotes.handle(name: string, ...)`.
				table.insert(opaque, `{path}: Remotes.handle({rest}`)
			end
		end
	end)
	return names, opaque
end

t:test("every Remotes.handle call names its Remote as a string literal", function()
	local _, opaque = handled()
	Testkit.expectEqual(#opaque, 0, `calls the scan can't read: {table.concat(opaque, "; ")}`)
end)

t:test("every handled Remote has a schema", function()
	local names = handled()
	for name, path in names do
		Testkit.expectTrue(RemoteSchemas[name] ~= nil, `{name} ({path}) has no schema in RemoteSchemas`)
	end
end)

t:test("every schema has a handler", function()
	local names = handled()
	local count = 0
	for name in RemoteSchemas do
		count += 1
		Testkit.expectTrue(names[name] ~= nil, `{name} has a schema and no Remotes.handle`)
	end
	Testkit.expectTrue(count > 0, "no schemas at all")
end)

return t
