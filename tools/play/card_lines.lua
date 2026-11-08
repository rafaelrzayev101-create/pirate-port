-- Play check through Studio's MCP (execute_luau on the Client), stage 3
-- part 2 commit 1: with an item's fleet power and its effect apart, the
-- card text (ItemView.effect) of every item at every merge tier has the
-- lines it should -- one for today's items (a board: its effect; a sea-1
-- egg item: its power) -- and the "Инвентарь" window shows no text broken
-- over two lines. Read-only.
--   python3 tools/play/run_card_lines.py
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local items = require(Shared.data.items)
local player = game:GetService("Players").LocalPlayer

local module = player:WaitForChild("PlayerScripts"):FindFirstChild("ItemView", true)
if module == nil then
	return "FAIL: ItemView module not found under PlayerScripts"
end
local ItemView = require(module) :: any

local lines, failures = {}, 0
local function check(label, ok, detail)
	if not ok then
		failures += 1
	end
	table.insert(lines, string.format("| %s | %s | %s |", label, detail, if ok then "PASS" else "FAIL"))
end
table.insert(lines, "| Check | Detail | OK |")
table.insert(lines, "| --- | --- | --- |")

local ids = {}
for id in items do
	table.insert(ids, id)
end
table.sort(ids)
local multi, checked = {}, 0
for _, id in ids do
	local def = items[id]
	local expected = (if def.effect ~= nil then 1 else 0) + (if def.power > 0 then 1 else 0)
	for _, variant in { "normal", "gold", "rainbow" } do
		local text = ItemView.effect(id, variant)
		local _, breaks = string.gsub(text, "\n", "")
		checked += 1
		if breaks + 1 ~= expected or text == "" then
			table.insert(multi, string.format("%s/%s «%s»", id, variant, text))
		end
	end
end
check(
	`card lines as the item's numbers ({checked} cards)`,
	#multi == 0,
	if #multi == 0 then "all" else table.concat(multi, "; ")
)
table.insert(
	lines,
	string.format(
		"| info: today's cards | plank_pine gold «%s»; cannon_bronze_carved «%s» | -- |",
		ItemView.effect("plank_pine", "gold"),
		ItemView.effect("cannon_bronze_carved", "normal")
	)
)

local gui = player:WaitForChild("PlayerGui")
local inventory = gui:FindFirstChild("Windows") and gui.Windows:FindFirstChild("Inventory")
if inventory then
	local broken = {}
	local labels = 0
	for _, obj in inventory:GetDescendants() do
		if (obj:IsA("TextLabel") or obj:IsA("TextButton")) and obj.Text ~= "" then
			labels += 1
			if string.find(obj.Text, "\n") then
				table.insert(broken, string.format("%s «%s»", obj.Name, obj.Text))
			end
		end
	end
	check(
		`Инвентарь: no text over two lines ({labels} labels)`,
		#broken == 0,
		if #broken == 0 then "all" else table.concat(broken, "; ")
	)
else
	check("Инвентарь window", false, "missing")
end
table.insert(lines, "")
table.insert(lines, string.format("Failures: %d", failures))
return table.concat(lines, "\n")
