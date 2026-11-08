--# selene: allow(global_usage) -- `shared` carries the check between MCP calls
-- Play check through Studio's MCP (execute_luau on the Client), stage 3
-- part 2 commit 3a: on a profile past gate 2, the "Яйца" window shows the
-- old sea's egg at the furthest sea's price with "Для коллекции", and its
-- texts are at least 14 px. The runner opens the window by its menu button
-- first, then presses the row's "Открыть" (user_mouse_input) and checks the
-- coins with run_egg_window.py's second snippet; this part keeps the coins
-- and the price in shared.ppEgg for it.
--   python3 tools/play/run_egg_window.py
shared.ppEgg = nil -- nothing from an earlier run in this Play
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local config = require(Shared.data.config)
local eggs = require(Shared.data.eggs)
local Strings = require(Shared.data.strings)
local EggShop = require(Shared.logic.EggShop)
local NumberFormat = require(Shared.logic.NumberFormat)
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local gui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")

local data = nil
local connection = remotes:WaitForChild("State_Sync").OnClientEvent:Connect(function(payload)
	if payload.full or data == nil then
		data = data or {}
	end
	for key, value in payload.changed do
		data[key] = value
	end
end)
ReplicatedStorage:WaitForChild("DevRemotes"):WaitForChild("Dev_Resync"):FireServer()
local deadline = os.clock() + 10
while (data == nil or data.coins == nil) and os.clock() < deadline do
	task.wait(0.25)
end
if data == nil or data.coins == nil then
	connection:Disconnect()
	return "FAIL: no State_Sync after Dev_Resync"
end
if data.seaUnlocked < 2 then
	connection:Disconnect()
	return "FAIL: run it on a profile past gate 2"
end

local lines, failures = { "| Check | Detail | OK |", "| --- | --- | --- |" }, 0
local function check(label: string, ok: boolean, detail: string)
	if not ok then
		failures += 1
	end
	table.insert(lines, string.format("| %s | %s | %s |", label, detail, if ok then "PASS" else "FAIL"))
end

local egg = eggs.egg_s1_basic
local price = EggShop.price(egg, data, config)
local window = gui:FindFirstChild("Windows") and gui.Windows:FindFirstChild("Eggs")
local row = nil
if window ~= nil then
	for _, frame in window:GetDescendants() do
		if frame:IsA("Frame") and string.match(frame.Name, "^BasicEgg") then
			local title = frame:FindFirstChildWhichIsA("TextLabel")
			if title ~= nil and title.Text == Strings.eggs.names[egg.id] then
				row = frame
			end
		end
	end
end
local lineText, buttonText = "?", "?"
local sizes, smallest = {}, math.huge
if row ~= nil then
	local line = row:FindFirstChild("Line") :: TextLabel?
	local button = row:FindFirstChild("Open") :: TextButton?
	lineText = if line then line.Text else "?"
	buttonText = if button then button.Text else "?"
	for _, label in row:GetDescendants() do
		if (label:IsA("TextLabel") or label:IsA("TextButton")) and label.Text ~= "" then
			local height = label.TextBounds.Y
			smallest = math.min(smallest, height)
			table.insert(sizes, string.format("%s %.0f", label.Name, height))
		end
	end
end
local expectedLine = if egg.seaId == data.seaUnlocked then Strings.eggs.shopLine else Strings.eggs.forCollection
check(
	"the sea-1 egg row: the furthest sea's price and «Для коллекции»",
	row ~= nil and buttonText == NumberFormat.short(price) and lineText == expectedLine,
	`sea {data.seaUnlocked} open; button «{buttonText}» (expected {NumberFormat.short(price)}), line «{lineText}»`
)
check("every text of the row is at least 14 px", smallest >= 14, table.concat(sizes, ", ") .. " px")
connection:Disconnect()
-- For the second snippet, after the runner's press of "Открыть".
shared.ppEgg = { before = data.coins, price = price, canBuy = data.coins >= price, lines = lines, failures = failures }
return if data.coins >= price then "ok buy" else "ok skip"
