-- Play check through Studio's MCP (execute_luau on the Client): do the
-- warehouse panel's lines still read when its numbers are widest? From
-- commit F a resource holds up to Ships.capacity of the furthest sea (the
-- table config.warehouse.capacityBySea), and the panel shows any resource
-- held. The panel's labels are TextScaled, so a long line shrinks instead
-- of being cut: this clones the panel's own labels, sets the widest texts
-- and reads the rendered text height. From stage 4 (M1) a line is a row:
-- the stock ("бананы: 9.99K / 110K", short numbers) and the price with its
-- arrow. For every sea n: each resource of seas 1..n with stock C, C - 1,
-- 9 999 or 99 999 (those not above C, the capacity of sea n), and sea n's
-- prices base and base x 0.999 ("4.99 ▼" is wider than "5 ▼"); one row per
-- sea and kind, its smallest font. The clones are removed again; nothing
-- in the game changes.
--   python3 tools/play/run_warehouse_lines.py
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local config = require(Shared.data.config)
local Strings = require(Shared.data.strings)
local Ships = require(Shared.logic.Ships)
local NumberFormat = require(Shared.logic.NumberFormat)

-- The font size TextScaled gives a line, found as TextScaled finds it: a
-- wrapped line would read as one tall line in TextBounds.Y (commit E). The
-- egg row's minimum text is 14 px.
local MIN_TEXT = 14
local TextService = game:GetService("TextService")
local function scaledSize(label: TextLabel): (number, number)
	local width, height = label.AbsoluteSize.X, label.AbsoluteSize.Y
	local size = 1
	for s = 100, 1, -1 do
		local bounds = TextService:GetTextSize(label.Text, s, label.Font, Vector2.new(width, 1e5))
		if bounds.Y <= height + 0.5 and bounds.X <= width + 0.5 then
			size = s
			break
		end
	end
	local bounds = TextService:GetTextSize(label.Text, size, label.Font, Vector2.new(width, 1e5))
	return size, math.max(1, math.floor(bounds.Y / size + 0.5))
end

local gui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
local function findSample()
	for _, object in gui:GetDescendants() do
		-- The panel's own line: the stock label of a row in its "Lines"
		-- list (WarehousePanel), next to the row's price label.
		if
			object:IsA("TextLabel")
			and object.Name == "Stock"
			and object.Parent ~= nil
			and object.Parent.Parent ~= nil
			and object.Parent.Parent.Name == "Lines"
			and object.Parent:FindFirstChild("Price") ~= nil
			and object.TextScaled
		then
			return object
		end
	end
	return nil
end
-- The HUD builds the panel after the first State_Sync: wait up to 10 s.
local sample = findSample()
local deadline = os.clock() + 10
while sample == nil and os.clock() < deadline do
	task.wait(0.25)
	sample = findSample()
end
if sample == nil then
	return "FAIL: no warehouse line on screen (is the HUD up?)"
end

local screen = sample:FindFirstAncestorWhichIsA("ScreenGui") :: ScreenGui
local lines = {
	string.format(
		"Screen %dx%d. Warehouse line %dx%d px (TextScaled, font %s).",
		screen.AbsoluteSize.X,
		screen.AbsoluteSize.Y,
		sample.AbsoluteSize.X,
		sample.AbsoluteSize.Y,
		tostring(sample.Font)
	),
	"| Sea | Worst line (smallest font; stock, then price) | Font size, px | Lines | Fits | OK |",
	"| --- | --- | --- | --- | --- | --- |",
}
local failures = 0
-- Every sea n's widest lines: a resource of any sea 1..n (the panel shows
-- any resource held) with stock C, C - 1, 9 999 or 99 999 units -- those
-- not above C, the capacity of sea n: "5.35K / 110K" is wider than
-- "44K / 44K" -- and every price of sea n's resource near base: base
-- ("15.6K") and base x 0.999 ("4.99" is wider than "5"), with an arrow.
-- One row per sea and kind: its smallest font.
local clones = {}
local price = (sample.Parent :: Instance):FindFirstChild("Price") :: TextLabel
local function probe(seaId: number, kind: string, text: string, template: TextLabel)
	local clone = template:Clone()
	clone.Name = "WarehouseLineProbe"
	clone.Text = text
	clone.Parent = template.Parent
	table.insert(clones, { seaId = seaId, kind = kind, label = clone })
end
for seaId, sea in config.seas do
	local capacity = Ships.capacity(seaId, config)
	for heldSea = 1, seaId do
		local resource = config.seas[heldSea].resourceId
		local name = Strings.resources[resource] or resource
		for _, held in { capacity, capacity - 1, 9999, 99999 } do
			if held <= capacity then
				local text = string.format(
					Strings.voyage.warehouseLine,
					name,
					NumberFormat.short(held),
					NumberFormat.short(capacity)
				)
				probe(seaId, "stock", text, sample)
			end
		end
	end
	for _, value in { sea.baseValue, sea.baseValue * 0.999 } do
		probe(seaId, "price", NumberFormat.price(value) .. " ▼", price)
	end
end
task.wait(0.2)
local worst: { [string]: { height: number, count: number, fits: boolean, text: string, seaId: number, kind: string } } =
	{}
for _, entry in clones do
	local label = entry.label
	local height, count = scaledSize(label)
	local fits = label.TextBounds.X <= label.AbsoluteSize.X + 0.5 and label.TextFits
	local key = `{entry.seaId}|{entry.kind}`
	local old = worst[key]
	if old == nil or height < old.height or (old.fits and not fits) then
		worst[key] = {
			height = height,
			count = count,
			fits = fits,
			text = label.Text,
			seaId = entry.seaId,
			kind = entry.kind,
		}
	end
	label:Destroy()
end
for seaId = 1, #config.seas do
	for _, kind in { "stock", "price" } do
		local entry = worst[`{seaId}|{kind}`]
		local ok = entry.fits and entry.height >= MIN_TEXT and entry.count == 1
		-- Seas 8-10 are closed at launch (stage 3 part 3): info only.
		local counted = entry.seaId <= 7
		if counted and not ok then
			failures += 1
		end
		table.insert(
			lines,
			string.format(
				"| %d | %s | %d | %d | %s | %s |",
				entry.seaId,
				entry.text,
				entry.height,
				entry.count,
				tostring(entry.fits),
				if not counted then "info" elseif ok then "PASS" else "FAIL"
			)
		)
	end
end

table.insert(lines, string.format("Failed (seas 1-7): %d", failures))
return table.concat(lines, "\n")
