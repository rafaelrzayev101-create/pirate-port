local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Testkit = require("./testkit")
local AssetsCheck = require("../tools/validate/Assets")
local Main = require("../tools/validate/Main")

local t = Testkit.new("ValidateAssets")

local DIR = "tests/.tmp"
local Instance = roblox.Instance

local function writeModel(name: string, withScript: boolean, partNames: { string })
	local model = Instance.new("Model")
	model.Name = name
	for _, partName in partNames do
		local part = Instance.new("Part")
		part.Name = partName
		part.Parent = model
	end
	if withScript then
		local script = Instance.new("Script")
		script.Name = "Spreader"
		script.Parent = model
	end
	local path = `{DIR}/{name}.rbxm`
	fs.writeFile(path, roblox.serializeModel({ model }))
	return path
end

local function hasScript(path: string): boolean
	for _, root in roblox.deserializeModel(fs.readFile(path)) do
		for _, descendant in root:GetDescendants() do
			if descendant:IsA("LuaSourceContainer") then
				return true
			end
		end
	end
	return false
end

local function fresh()
	if fs.isDir(DIR) then
		fs.removeDir(DIR)
	end
	fs.writeDir(DIR)
end

-- Runs `body` in a fresh tests/.tmp and always removes it, even when a
-- check inside fails.
local function inTmp(body: () -> ())
	fresh()
	local ok, err = pcall(body)
	if fs.isDir(DIR) then
		fs.removeDir(DIR)
	end
	if not ok then
		error(err, 0)
	end
end

local function silent(_message: string) end

t:test("a slot model with a script and a missing part: script removed, both named, the run fails", function()
	inTmp(function()
		local path = writeModel("Warehouse", true, { "Floor" })
		local problems = AssetsCheck.run(DIR, true)
		Testkit.expectEqual(#problems, 2)
		Testkit.expectTrue(string.find(problems[1] .. problems[2], "CratePile", 1, true) ~= nil, "names CratePile")
		Testkit.expectTrue(string.find(problems[1] .. problems[2], "removed 1 script", 1, true) ~= nil)
		Testkit.expectTrue(not hasScript(path), "the file was rewritten without the script")
		Testkit.expectEqual(#AssetsCheck.run(DIR, true), 1, "only the missing part is left")
	end)
end)

t:test("a clean model is never rewritten; --check leaves a model with a script as it was", function()
	inTmp(function()
		local clean = writeModel("House_inn", false, { "Body" })
		local before = fs.readFile(clean)
		Testkit.expectEqual(#AssetsCheck.run(DIR, true), 0)
		Testkit.expectEqual(fs.readFile(clean), before, "byte for byte")

		local dirty = writeModel("House_mill", true, { "Body" })
		local dirtyBefore = fs.readFile(dirty)
		local problems = AssetsCheck.run(DIR, false)
		Testkit.expectEqual(#problems, 1)
		Testkit.expectEqual(fs.readFile(dirty), dirtyBefore, "--check does not rewrite")
		Testkit.expectTrue(hasScript(dirty))
	end)
end)

t:test("Boat_1 needs its Hull as PrimaryPart; a non-Model root and two roots are problems", function()
	inTmp(function()
		writeModel("Boat_1", false, { "Hull" })
		local problems = AssetsCheck.run(DIR, true)
		Testkit.expectEqual(#problems, 1)
		Testkit.expectTrue(string.find(problems[1], "PrimaryPart", 1, true) ~= nil)

		fs.removeDir(DIR)
		fs.writeDir(DIR)
		local folder = Instance.new("Folder")
		folder.Name = "Dock"
		fs.writeFile(`{DIR}/Dock.rbxm`, roblox.serializeModel({ folder, Instance.new("Model") }))
		local rootProblems = table.concat(AssetsCheck.run(DIR, true), "\n")
		Testkit.expectTrue(string.find(rootProblems, "2 root objects", 1, true) ~= nil)
		Testkit.expectTrue(string.find(rootProblems, "not a Model", 1, true) ~= nil)
	end)
end)

t:test("validate exits 1 on a model with a script: --check leaves it, a plain run strips it", function()
	inTmp(function()
		local path = writeModel("House_tavern", true, { "Body" })
		local before = fs.readFile(path)
		Testkit.expectEqual(Main.run({ "--check" }, DIR, silent), 1)
		Testkit.expectEqual(fs.readFile(path), before, "--check rewrites nothing")
		Testkit.expectEqual(Main.run({}, DIR, silent), 1, "the plain run still fails, so the change is seen")
		Testkit.expectTrue(not hasScript(path), "and the script is gone")
		Testkit.expectEqual(Main.run({}, DIR, silent), 0, "then it is clean")
	end)
end)

t:test("a model named after no slot is a problem (a typo would quietly keep the placeholder)", function()
	inTmp(function()
		writeModel("Warehous", false, { "CratePile" })
		local problems = AssetsCheck.run(DIR, true)
		Testkit.expectEqual(#problems, 1)
		Testkit.expectTrue(string.find(problems[1], "fills no world slot", 1, true) ~= nil)
	end)
end)

return t
