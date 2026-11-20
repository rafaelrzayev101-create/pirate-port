-- Hand-made models from assets/ (Rojo maps it to ServerStorage.Assets,
-- where scripts never run). A clone is cleaned before it enters the world:
-- every script inside is removed (CLAUDE.md: no Creator Store models with
-- scripts) and every part is anchored, since PortBuilder only places them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local WorldSlots = require(ReplicatedStorage:WaitForChild("Shared").logic.WorldSlots)
local worldSlots = require(ReplicatedStorage:WaitForChild("Shared").data.worldSlots)

local Assets = {}

local function folder(): Instance?
	return ServerStorage:FindFirstChild("Assets")
end

-- A cleaned clone of the asset model `name`, not parented, or nil if there
-- is no such model.
function Assets.clone(name: string): Model?
	local root = folder()
	local source = root and root:FindFirstChild(name)
	if source == nil or not source:IsA("Model") then
		return nil
	end
	local model = source:Clone()
	-- Which slot an asset model fills: tools/build/palette.lua tells asset
	-- models from placeholders by it (stage 4 plan, part 12, B1).
	model:SetAttribute("AssetSlot", name)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("LuaSourceContainer") then
			descendant:Destroy()
		elseif descendant:IsA("BasePart") then
			descendant.Anchored = true
		end
	end
	return model
end

-- Asset models of a kind of world slot ("town": every House_*), sorted.
function Assets.ofKind(kind: string): { string }
	local names = {}
	local root = folder()
	if root ~= nil then
		for _, child in root:GetChildren() do
			if child:IsA("Model") and WorldSlots.kindOf(child.Name, worldSlots) == kind then
				table.insert(names, child.Name)
			end
		end
	end
	table.sort(names)
	return names
end

-- Every part name inside a model, as a set (for WorldSlots.missing).
function Assets.partNames(model: Instance): { [string]: boolean }
	local names = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			names[descendant.Name] = true
		end
	end
	return names
end

-- Studio only: loudly lists scripts found inside the asset models, so the
-- owner removes them from the file too (tools/validate does it).
function Assets.reportScripts()
	if not RunService:IsStudio() then
		return
	end
	local root = folder()
	if root == nil then
		return
	end
	local found = {}
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("LuaSourceContainer") then
			table.insert(found, descendant:GetFullName())
		end
	end
	if #found > 0 then
		warn(
			`[Assets] {#found} script(s) inside asset models are ignored; run tools/validate to strip them:\n  `
				.. table.concat(found, "\n  ")
		)
	end
end

-- Studio only: a warning naming the required parts a slot model lacks.
function Assets.warnMissing(slot: string, missing: { string })
	if #missing > 0 and RunService:IsStudio() then
		warn(`[Assets] {slot}: no part named {table.concat(missing, ", ")}; using the placeholder's positions`)
	end
end

return Assets
