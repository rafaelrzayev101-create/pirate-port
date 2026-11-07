-- Finding parts by name inside the world's models. FindFirstChild(name,
-- true) returns the first instance of that name of any class -- a group
-- (Model) a modeller happened to name Dock1 would win over the part -- so
-- code that needs a part asks for the first BasePart of that name.
-- (Roblox API: not in shared/logic.)

local Parts = {}

function Parts.find(root: Instance?, name: string): BasePart?
	if root == nil then
		return nil
	end
	for _, descendant in root:GetDescendants() do
		if descendant.Name == name and descendant:IsA("BasePart") then
			return descendant
		end
	end
	return nil
end

return Parts
