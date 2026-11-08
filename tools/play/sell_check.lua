--# selene: allow(global_usage) -- `shared` carries the check between MCP calls
-- Play check through Studio's MCP (execute_luau on the Client), stage 3
-- part 4 commit 1: selling an item from the hold. On a profile past 10:00
-- of play (after tools/play/run_ftue.py), it picks a common and an epic
-- that "Надеть" has no slot for, puts one copy of each into the hold with
-- the Studio-only Dev_GrantItem and keeps the numbers in shared.ppSell;
-- the runner (run_sell_check.py) presses the rows' "Продать" through
-- user_mouse_input and reads the result with the snippets there.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local Items = require(Shared.logic.Items)
local ProfileSchema = require(Shared.logic.ProfileSchema)
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local devRemotes = ReplicatedStorage:WaitForChild("DevRemotes")

if shared.ppSell and shared.ppSell.connection then
	shared.ppSell.connection:Disconnect()
end
local pp = { data = nil, sold = {}, refused = {} }
shared.ppSell = pp

pp.connection = remotes:WaitForChild("State_Sync").OnClientEvent:Connect(function(payload)
	if payload.full or pp.data == nil then
		pp.data = {}
	end
	for key, value in payload.changed do
		pp.data[key] = value
	end
	for _, event in payload.events do
		if event.kind == "item_sold" then
			table.insert(pp.sold, { itemId = event.itemId, coins = event.coins })
		elseif event.kind == "refused" then
			table.insert(pp.refused, tostring(event.reason))
		end
	end
end)

devRemotes:WaitForChild("Dev_Resync"):FireServer()
local deadline = os.clock() + 10
while (pp.data == nil or pp.data.stats == nil) and os.clock() < deadline do
	task.wait(0.25)
end
local d = pp.data
if d == nil or d.stats == nil then
	return "FAIL: no State_Sync"
end
if d.stats.playSeconds < config.ftue.quietEvents.untilSeconds then
	return "FAIL: run it on a profile past 10:00 of play"
end

-- The first sellable item of `rarities` (open seas) that "Надеть" would
-- not place and no merge is ready for, with one more copy in the hold.
local function pick(rarities: { [string]: boolean }): string?
	local ids = {}
	for itemId, def in items do
		if rarities[def.rarity] and not def.future and (def.seaId or 1) <= d.seaUnlocked then
			table.insert(ids, itemId)
		end
	end
	table.sort(ids)
	for _, itemId in ids do
		if Items.sellable(itemId, config, items) then
			local probe = ProfileSchema.deepCopy(d)
			Items.add(probe, itemId, "normal")
			if
				Items.bestSlot(probe, itemId, "normal", config, items) == nil
				and Items.mergePlan(probe, itemId, "normal", config) == nil
			then
				return itemId
			end
		end
	end
	return nil
end

pp.common = pick({ common = true })
pp.epic = pick({ epic = true })
if pp.common == nil or pp.epic == nil then
	return `FAIL: no candidates (common {tostring(pp.common)}, epic {tostring(pp.epic)})`
end
pp.commonBefore = Items.count(d, pp.common, "normal")
pp.epicBefore = Items.count(d, pp.epic, "normal")
devRemotes.Dev_GrantItem:FireServer(pp.common, "normal")
devRemotes.Dev_GrantItem:FireServer(pp.epic, "normal")
deadline = os.clock() + 10
while os.clock() < deadline do
	task.wait(0.25)
	if
		Items.count(pp.data, pp.common, "normal") > pp.commonBefore
		and Items.count(pp.data, pp.epic, "normal") > pp.epicBefore
	then
		break
	end
end
pp.coins = pp.data.coins + pp.data.coinRemainder
pp.commonValue = Items.sellValue(pp.common, "normal", config, items)
pp.epicValue = Items.sellValue(pp.epic, "normal", config, items)
return `ready {pp.common} {pp.epic}`
