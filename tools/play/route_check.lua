-- Play check through Studio's MCP (execute_luau on the Client), stage 3
-- part 1 commit 1b: on a profile past gate 3 (after tools/play/run_ftue.py)
-- the boats still sail to sea 2, so
--   * the shipyard's cargo and speed hints count boat 1's bananas (sea 2),
--     not a voyage to sea 3;
--   * the warehouse keeps a bananas line even at 0, next to the pearls line.
-- The runner opens "Верфь" by its menu button; this reads its cards and
-- the profile from a State_Sync it asks for (Dev_Resync). Its one action
-- is a player's own: it sells the bananas (Warehouse_Sell), to see the
-- empty bananas line.
--   python3 tools/play/run_route_check.py
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local Strings = require(Shared.data.strings)
local Ships = require(Shared.logic.Ships)
local player = game:GetService("Players").LocalPlayer

-- The game's own State module lives in another script context, so the
-- profile comes from a full State_Sync of our own.
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local data = nil
local connection = remotes:WaitForChild("State_Sync").OnClientEvent:Connect(function(payload)
	if payload.full then
		data = payload.changed
	end
end)
ReplicatedStorage:WaitForChild("DevRemotes"):WaitForChild("Dev_Resync"):FireServer()
local deadline = os.clock() + 10
while data == nil and os.clock() < deadline do
	task.wait(0.25)
end
connection:Disconnect()
if data == nil then
	return "FAIL: no State_Sync after Dev_Resync"
end
if data.seaUnlocked < 3 then
	return `FAIL: sea {data.seaUnlocked} is the furthest open; run tools/play/run_ftue.py to gate 3 first`
end

local lines, failures = {}, 0
local function check(label: string, ok: boolean, detail: string)
	if not ok then
		failures += 1
	end
	table.insert(lines, string.format("| %s | %s | %s |", label, detail, if ok then "PASS" else "FAIL"))
end
table.insert(lines, `Furthest open sea {data.seaUnlocked}; ships:`)
for shipId, ship in data.ships do
	table.insert(lines, `- {shipId}: {ship.class}, route sea {Ships.routeSea(data, ship, config)}`)
end
table.insert(lines, "")
table.insert(lines, "| Check | Detail | OK |")
table.insert(lines, "| --- | --- | --- |")

local ship = data.ships.ship_1
local route = Ships.routeSea(data, ship, config)
check("boat 1 routes to sea 2", route == 2, `route sea {route}`)

-- The shipyard cards, read from the window the runner opened.
local gui = player:WaitForChild("PlayerGui")
local window = gui:FindFirstChild("Windows") and gui.Windows:FindFirstChild("Shipyard")
local function cardText(name: string): string?
	local cardFrame = window and window:FindFirstChild(name, true)
	if cardFrame == nil then
		return nil
	end
	for _, label in cardFrame:GetDescendants() do
		if label:IsA("TextLabel") and (string.find(label.Text, "→") ~= nil) then
			return label.Text
		end
	end
	return nil
end
local cargoNow = Ships.cargoUnits(data, ship, 2, config, items)
local cargoText = cardText("Cargo_" .. ship.class)
check(
	"cargo hint counts the sea-2 voyage",
	cargoText ~= nil and string.find(cargoText, `^{cargoNow} →`) ~= nil,
	`card «{cargoText}»; sea 2 now {cargoNow}, sea 3 would be {Ships.cargoUnits(data, ship, 3, config, items)}`
)
local durationNow = string.format("%.1f", Ships.duration(data, ship, 2, config, items))
local speedText = cardText("Speed_" .. ship.class)
check(
	"speed hint counts the sea-2 voyage",
	speedText ~= nil and string.find(speedText, durationNow, 1, true) ~= nil,
	`card «{speedText}»; sea 2 now {durationNow} s, sea 3 would be {string.format(
		"%.1f",
		Ships.duration(data, ship, 3, config, items)
	)} s`
)

-- The warehouse lines, then again with the bananas sold.
local function warehouseTexts(): { string }
	local texts = {}
	for _, object in gui:GetDescendants() do
		if object:IsA("TextLabel") and object.Parent ~= nil and object.Parent.Name == "Lines" then
			table.insert(texts, object.Text)
		end
	end
	return texts
end
local function line(texts: { string }, resourceId: string): string?
	local name = Strings.resources[resourceId]
	for _, text in texts do
		if string.find(text, name, 1, true) == 1 then
			return text
		end
	end
	return nil
end
local banana, pearl = config.seas[2].resourceId, config.seas[3].resourceId
local before = warehouseTexts()
check(
	"warehouse keeps the bananas line (boats' route) and the pearls line (furthest sea)",
	line(before, banana) ~= nil and line(before, pearl) ~= nil,
	table.concat(before, "; ")
)
remotes:WaitForChild("Warehouse_Sell"):FireServer(banana, "all")
task.wait(2)
local after = warehouseTexts()
local bananaLine = line(after, banana)
check(
	"with the bananas sold the line stays, at 0",
	bananaLine ~= nil and string.find(bananaLine, ": 0 /", 1, true) ~= nil,
	table.concat(after, "; ")
)

table.insert(lines, "")
table.insert(lines, string.format("Failures: %d", failures))
return table.concat(lines, "\n")
