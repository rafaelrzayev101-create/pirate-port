-- Play check through Studio's MCP (execute_luau on the Client), stage 3
-- part 2 commit 1: with an item's fleet power and its effect apart, the
-- card text (ItemView.effect) of every item at every merge tier has the
-- lines it should (an effect line, a power line), each line of the find
-- card is at least 14 px (stage 3 part 2 commit 3: items of seas 2+ have
-- two), and the "Инвентарь" window shows no text broken over two lines.
-- Read-only (the find card is measured on a clone).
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
	-- A legendary captain's skill: one more line (stage 3 commit 5.4); a
	-- coin or luck pet's cap: one more (commit 5.3).
	for _ in def.perks or {} do
		expected += 1
	end
	if def.kind == "pet" and (def.role == "coins" or def.role == "luck") then
		expected += 1
	end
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
		"| info: sample cards | plank_pine gold «%s»; cannon_bronze_carved «%s»; plank_s2_common «%s»; sail_s7_mythic rainbow «%s»; captain_s4_common «%s»; captain_s7_legendary «%s»; pet_s4_mythic «%s» | -- |",
		ItemView.effect("plank_pine", "gold"),
		ItemView.effect("cannon_bronze_carved", "normal"),
		(string.gsub(ItemView.effect("plank_s2_common", "normal"), "\n", " / ")),
		(string.gsub(ItemView.effect("sail_s7_mythic", "rainbow"), "\n", " / ")),
		(string.gsub(ItemView.effect("captain_s4_common", "normal"), "\n", " / ")),
		(string.gsub(ItemView.effect("captain_s7_legendary", "normal"), "\n", " / ")),
		(string.gsub(ItemView.effect("pet_s4_mythic", "normal"), "\n", " / "))
	)
)

-- Stage 3 part 2 commit 3: does every text still read at 14 px? A clone
-- of the label at a fixed 14 px with wrapping must fit its box (TextFits):
-- then TextScaled draws it at 14 px or more, whether it breaks on "\n" or
-- wraps by width. The find card's effect label (EggWindow, 40 px) with every
-- item's text at every tier; the clone is removed again.
local function fitsAt14(label: any, text: string): boolean
	local probe = label:Clone()
	probe.TextScaled = false
	probe.TextWrapped = true
	probe.TextSize = 14
	probe.Visible = true
	probe.Text = text
	probe.Parent = label.Parent
	task.wait()
	local fits = probe.TextFits
	probe:Destroy()
	return fits
end
local playerGui = player:WaitForChild("PlayerGui")
local overlay = playerGui:FindFirstChild("Overlay")
local eggWindow = overlay and overlay:FindFirstChild("EggWindow", true)
local cardEffect = eggWindow and eggWindow:FindFirstChild("Effect", true) :: TextLabel?
if cardEffect ~= nil then
	local small = {}
	local count = 0
	for _, id in ids do
		for _, variant in { "normal", "gold", "rainbow" } do
			local text = ItemView.effect(id, variant)
			if text ~= "" then
				count += 1
				if not fitsAt14(cardEffect, text) then
					table.insert(small, string.format("%s/%s «%s»", id, variant, (string.gsub(text, "\n", " / "))))
				end
			end
		end
	end
	check(
		`find card: every item's text at every tier fits at 14 px ({count} texts)`,
		#small == 0,
		if #small == 0 then "all" else table.concat(small, "; ", 1, math.min(#small, 8))
	)
else
	check("find card effect label", false, "missing (Overlay.EggWindow ... Effect)")
end

local gui = player:WaitForChild("PlayerGui")
local inventory = gui:FindFirstChild("Windows") and gui.Windows:FindFirstChild("Inventory")
if inventory then
	-- A row's effect text may run over lines (effect, power, "без паруса");
	-- the row grows with it, and every text must fit its label at 14 px.
	local small = {}
	local labels = 0
	for _, obj in inventory:GetDescendants() do
		if (obj:IsA("TextLabel") or obj:IsA("TextButton")) and obj.Text ~= "" and obj.Visible then
			labels += 1
			if not fitsAt14(obj, obj.Text) then
				table.insert(small, string.format("%s «%s»", obj.Name, (string.gsub(obj.Text, "\n", " / "))))
			end
		end
	end
	check(
		`Инвентарь: every text fits at 14 px ({labels} labels)`,
		#small == 0,
		if #small == 0 then "all" else table.concat(small, "; ")
	)
else
	check("Инвентарь window", false, "missing")
end
table.insert(lines, "")
table.insert(lines, string.format("Failures: %d", failures))
return table.concat(lines, "\n")
