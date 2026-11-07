-- Checks the hand-made models in assets/ (docs/WORLD_SLOTS.md): one root
-- object per file and it is a Model, world-slot models have their required
-- parts (src/shared/data/worldSlots.luau), Boat_1's PrimaryPart is its
-- Hull, and no scripts (CLAUDE.md: no Creator Store models with scripts).
--
-- Scripts are removed: a file that has any is rewritten without them and
-- reported as a problem, so validate fails and the author sees the change.
-- Files without scripts are never rewritten. `strip = false` (validate
-- --check, the reviewer's run) only reports.

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local WorldSlots = require("../../src/shared/logic/WorldSlots")
local worldSlots = require("../../src/shared/data/worldSlots")

local AssetsCheck = {}

local function partNames(root): { [string]: boolean }
	local names = {}
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("BasePart") then
			names[descendant.Name] = true
		end
	end
	return names
end

-- Checks one model file; returns its problems.
function AssetsCheck.file(path: string, strip: boolean): { string }
	local problems = {}
	local fileName = string.match(path, "([^/]+)$") :: string
	local name = string.match(fileName, "^(.-)%.rbxmx?$") :: string
	local xml = string.sub(fileName, -6) == ".rbxmx"
	local ok, roots = pcall(roblox.deserializeModel, fs.readFile(path))
	if not ok then
		return { `{path}: cannot read the model ({roots})` }
	end
	if #roots ~= 1 then
		table.insert(problems, `{path}: {#roots} root objects, Rojo needs exactly one`)
	end
	local root = roots[1]
	if root == nil then
		return problems
	end
	if not root:IsA("Model") then
		table.insert(problems, `{path}: the root is a {root.ClassName}, not a Model`)
	end
	if WorldSlots.kindOf(name, worldSlots) == nil then
		table.insert(problems, `{path}: {name} fills no world slot (see docs/WORLD_SLOTS.md)`)
	end
	for _, missing in WorldSlots.missing(name, partNames(root), worldSlots) do
		table.insert(problems, `{path}: world slot {name} has no part named {missing}`)
	end
	local boat = worldSlots.boats[name]
	if boat ~= nil and root:IsA("Model") then
		local primary = (root :: any).PrimaryPart
		if primary == nil or primary.Name ~= boat.primaryPart then
			table.insert(problems, `{path}: {name}'s PrimaryPart must be its {boat.primaryPart}`)
		end
	end
	local scripts = {}
	for _, top in roots do
		if top:IsA("LuaSourceContainer") then
			table.insert(scripts, top)
		end
		for _, descendant in top:GetDescendants() do
			if descendant:IsA("LuaSourceContainer") then
				table.insert(scripts, descendant)
			end
		end
	end
	if #scripts > 0 then
		local names = {}
		for _, script in scripts do
			table.insert(names, script:GetFullName())
		end
		if strip then
			for _, script in scripts do
				script:Destroy()
			end
			fs.writeFile(path, roblox.serializeModel(roots, xml))
			table.insert(
				problems,
				`{path}: removed {#scripts} script(s): {table.concat(names, ", ")} -- open the model in Studio to check it`
			)
		else
			table.insert(problems, `{path}: {#scripts} script(s) inside: {table.concat(names, ", ")}`)
		end
	end
	return problems
end

-- Checks every .rbxm / .rbxmx in `dir`; returns all problems.
function AssetsCheck.run(dir: string, strip: boolean): { string }
	local problems = {}
	if not fs.isDir(dir) then
		return problems
	end
	local files = fs.readDir(dir)
	table.sort(files)
	for _, file in files do
		if string.match(file, "%.rbxmx?$") then
			for _, problem in AssetsCheck.file(`{dir}/{file}`, strip) do
				table.insert(problems, problem)
			end
		end
	end
	return problems
end

return AssetsCheck
