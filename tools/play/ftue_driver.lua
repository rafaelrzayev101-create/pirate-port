--# selene: allow(global_usage) -- `shared` keeps the driver's state between MCP calls
-- Play check through Studio's MCP (execute_luau on the Client): a scripted
-- newcomer plays the first ten minutes by the same policy as
-- tools/sim/FtuePolicy.luau, sending the same intents the buttons send
-- (RemoteEvents), so the server's own timeline -- the [Funnel] and [Gates]
-- lines in Output -- can be compared with reports/stage2_ftue.md. It starts
-- with the Studio profile reset (a new player, full sync), runs in the
-- background and writes its log to shared.ppDriver; read it with
--   execute_luau '{"datamodel_type": "Client", "code": "return table.concat(shared.ppDriver.log, \"\\n\")"}'
-- Stops after gate 3, a voyage sent after 10:00 of play has been claimed
-- (the quiet minutes are over: hint at departure, events on return) and
-- the first-entry events of seas 2 and 3 have come (stage 3 part 3; the
-- card ids in order go to shared.ppDriver.chests), or at 14:00 of play.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local Items = require(Shared.logic.Items)
local Ships = require(Shared.logic.Ships)
local Shipyard = require(Shared.logic.Shipyard)
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local devRemotes = ReplicatedStorage:WaitForChild("DevRemotes")
local player = game:GetService("Players").LocalPlayer

-- tools/sim/FtuePolicy.luau: timing and the frozen sea-2 list (a copy: when
-- the policy is regenerated, update it here too). The first voyage goes at
-- once (the sim waits firstSendSeconds = 5).
local CLAIM_DELAY, SELL_DELAY, HINT_DELAY, GATE_DELAY = 1, 5, 15, 3
-- true: start a new player (Studio reset); false: go on with this profile
-- (a full sync is asked for with Dev_Resync). tools/play/run_rejoin_variants.py
-- sets it to false when it resumes after a rejoin.
local RESET = true
local SEA2_LIST = { "speed", "board_boat2" }
for _ = 1, 8 do
	table.insert(SEA2_LIST, "speed")
end
for _, kind in { "cargo", "cargo", "speed", "cargo", "cargo", "cargo", "cargo", "speed" } do
	table.insert(SEA2_LIST, kind)
end

if shared.ppDriver and shared.ppDriver.connection then
	shared.ppDriver.stop = true
	shared.ppDriver.connection:Disconnect()
end
local pp = { log = {}, data = nil, stop = false, done = false, t0 = os.clock(), listIndex = 1 }
shared.ppDriver = pp

local function log(text)
	local play = pp.data and pp.data.stats and pp.data.stats.playSeconds or 0
	table.insert(pp.log, string.format("%5.1fs play %3d  %s", os.clock() - pp.t0, play, text))
end

pp.connection = remotes:WaitForChild("State_Sync").OnClientEvent:Connect(function(payload)
	if payload.full or pp.data == nil then
		pp.data = {}
	end
	for key, value in payload.changed do
		pp.data[key] = value
	end
	for _, event in payload.events do
		if event.kind == "cargo" then
			-- A real unload: the hand sale follows SELL_DELAY later.
			pp.lastUnloadAt = os.clock()
			log("event cargo " .. tostring(event.shipId))
		elseif event.kind == "refused" then
			log("refused: " .. tostring(event.reason))
		elseif event.kind == "voyage_hint" then
			log("hint at departure: " .. tostring(event.hint) .. " " .. tostring(event.shipId))
		elseif event.kind == "chest" then
			-- Voyage chests and the seas' first-entry events (stage 3
			-- part 3): the card id, in the order the server sent them.
			log("event chest " .. tostring(event.chest))
			pp.chests = pp.chests or {}
			table.insert(pp.chests, tostring(event.chest))
		elseif event.kind ~= "coins" then
			log("event " .. tostring(event.kind) .. (event.shipId and (" " .. event.shipId) or ""))
		end
	end
end)

local function fire(name, ...)
	log(name .. " " .. table.concat(table.pack(...) :: any, " ", 1, select("#", ...)))
	remotes:WaitForChild(name):FireServer(...)
end

-- "condition held for `wait` seconds", per key (the sim's held()).
local since = {}
local function held(key, condition, wait)
	if not condition then
		since[key] = nil
		return false
	end
	since[key] = since[key] or os.clock()
	return os.clock() - since[key] >= wait
end

local lastAction = {}
local function ready(key, gap)
	if lastAction[key] and os.clock() - lastAction[key] < gap then
		return false
	end
	lastAction[key] = os.clock()
	return true
end

local gate3Open = false
pp.lastUnloadAt = 0
pp.seenVoyage = {}
-- Ships sent after 10:00 of play; the pass ends when one of them is claimed.
local sentLate = {}
local lateClaimed = false

local function step(d)
	local now = workspace:GetServerTimeNow() - 0.25
	local sea = d.seaUnlocked
	local coins = d.coins
	-- After 10:00 the next departure is a silver chest (the Studio test
	-- panel's "След. рейс"), so the pass sees the hint and a chest card.
	if d.stats.playSeconds >= 600 and not pp.forced then
		pp.forced = true
		log("Dev_ForceEvent silver_chest")
		devRemotes:WaitForChild("Dev_ForceEvent"):FireServer("silver_chest")
	end
	-- Voyages: claim one second after arrival, send right after.
	for shipId, ship in d.ships do
		local state = Ships.state(ship, now)
		-- Stage 3 route (a ship sails to its class's sea): the sea of every
		-- voyage that left after gate 3 opened goes to the log.
		if sea >= 3 and pp.gate3At == nil then
			pp.gate3At = now
		end
		local voyage = ship.voyage
		if
			voyage ~= nil
			and pp.gate3At ~= nil
			and voyage.departedAt >= math.floor(pp.gate3At) -- os.time() seconds
			and pp.seenVoyage[shipId] ~= voyage.departedAt
		then
			pp.seenVoyage[shipId] = voyage.departedAt
			log(string.format("after gate 3: %s (%s) sails to sea %d", shipId, ship.class, voyage.seaId))
		end
		-- A full warehouse refuses a claim: sell first (as a player would).
		local resource = ship.voyage and config.seas[ship.voyage.seaId].resourceId
		local stock = resource and d.warehouse[resource]
		local full = stock ~= nil
			and stock.units + stock.goldUnits + stock.rainbowUnits >= Ships.capacity(d.seaUnlocked, config)
		if
			state == "Ready"
			and not full
			and held("claim" .. shipId, true, CLAIM_DELAY)
			and ready("claim" .. shipId, 2)
		then
			fire("Voyage_Claim", shipId)
			if sentLate[shipId] then
				lateClaimed = true
			end
		elseif state ~= "Ready" then
			held("claim" .. shipId, false, 0)
		end
		if state == "Idle" and ready("send" .. shipId, 2) then
			-- From gate 3: FtuePolicy.sea3Purchases = { "rebuild" } -- once the
			-- coins are there, the boat at its dock becomes a sloop before it
			-- sails (claim, sell, rebuild, send); its voyage goes to sea 3.
			if sea == 3 and not pp.rebuilt and ship.class == "boat" then
				local offer = Shipyard.rebuildOffer(d, config, now)
				if offer ~= nil and offer.blocker == nil then
					-- The server rebuilds the first ship at its dock: offer.shipId.
					log(`rebuild: {offer.shipId} into {offer.classId} before it sails`)
					fire("Shipyard_Buy", offer.classId)
					pp.rebuilt = true
				end
			end
			fire("Voyage_Send", shipId)
			if pp.forced then
				sentLate[shipId] = true
			end
		end
	end
	-- Stage 3: after gate 3 the goal bar's text goes to the log when it
	-- changes ("Копи на шлюп [x / 2K]", then "Перестрой в шлюп").
	if sea >= 3 then
		local bar = player:WaitForChild("PlayerGui"):FindFirstChild("GoalBar", true)
		local label = bar and bar:FindFirstChild("Text")
		local value = bar and bar:FindFirstChild("Value", true)
		local goal = if bar
				and bar.Visible
				and label
			then label.Text .. (if value and value.Text ~= "" then " [" .. value.Text .. "]" else "")
			else "(no goal)"
		local short = string.gsub(goal, "%[.*%]", "[..]")
		if short ~= pp.lastGoal then
			pp.lastGoal = short
			log("goal: " .. goal)
		end
	end
	-- Sales by hand after the server's first one.
	if d.stats.sales > 0 and os.clock() - pp.lastUnloadAt >= SELL_DELAY then
		for _, seaDef in config.seas do
			local entry = d.warehouse[seaDef.resourceId]
			if
				entry
				and entry.units + entry.goldUnits + entry.rainbowUnits > 0
				and ready("sell" .. seaDef.resourceId, 3)
			then
				fire("Warehouse_Sell", seaDef.resourceId, "all")
			end
		end
	end
	-- Gates first, three seconds after they are affordable.
	local nextSea = config.seas[sea + 1]
	local gateCost = nextSea and nextSea.gateCostToEnter
	local gateAffordable = gateCost ~= nil and sea < 3 and coins >= gateCost
	if held("gate", gateAffordable, GATE_DELAY) and ready("gate", 2) then
		fire("Gate_Unlock", sea + 1)
		if sea + 1 == 3 then
			gate3Open = true
		end
		return
	end
	-- The free egg, then equip its find.
	if held("freeEgg", d.rewards and d.rewards.free_egg == "ready", HINT_DELAY) and ready("freeEgg", 3) then
		fire("Reward_Claim", "ftue", "free_egg")
	end
	for itemId, counts in d.inventory do
		local def = items[itemId]
		if def and def.power > 0 and counts.normal > 0 and ready("equip" .. itemId, 3) then
			local shipId, slot = Items.bestSlot(d, itemId, "normal", config, items)
			if shipId then
				fire("Ship_Equip", shipId, slot, itemId, "normal")
			end
		end
	end
	-- The crab, then merge its two boards with boat 1's into gold.
	if held("crab", d.bosses and d.bosses.old_crab == "available", HINT_DELAY) and ready("crab", 5) then
		fire("Boss_Fight", "old_crab")
	end
	local planks = d.inventory.plank_pine
	if held("merge", planks ~= nil and planks.normal >= 2, HINT_DELAY) and ready("merge", 5) then
		fire("Item_Merge", "plank_pine", "normal")
	end
	-- Purchases: sea 1 -- a board for boat 1; sea 2 -- the frozen list.
	local boardPrice = config.shipyard.goods.plank_pine.price
	if sea == 1 then
		local boat1 = d.ships.ship_1
		local wants = boat1 and boat1.equipped.plank_1 == nil and coins >= boardPrice
		if held("board1", wants, HINT_DELAY) and ready("board1", 3) then
			fire("Shipyard_Buy", "plank_pine")
		end
	elseif sea == 2 and not gateAffordable then
		local kind = SEA2_LIST[pp.listIndex]
		if kind == "board_boat2" then
			local boat2 = d.ships.ship_2
			if boat2 and boat2.equipped.plank_1 == nil and coins >= boardPrice and ready("buy", 1.5) then
				fire("Shipyard_Buy", "plank_pine")
				pp.listIndex += 1
			end
		elseif kind ~= nil then
			local price = Shipyard.upgradePrice(d, "boat", kind, config)
			if coins >= price and ready("buy", 1.5) then
				fire("Ship_Upgrade", "ship_1", kind)
				pp.listIndex += 1
			end
		end
	end
	-- Stage 3 part 3: the pass goes on until the first-entry events of
	-- seas 2 and 3 came (one claim each after 10:00).
	local eventsIn = d.rewards ~= nil
		and d.rewards.first_entry_s2 == "claimed"
		and d.rewards.first_entry_s3 == "claimed"
	if (gate3Open and lateClaimed and eventsIn) or d.stats.playSeconds >= 840 then
		pp.done = true
	end
end

if RESET then
	devRemotes:WaitForChild("Dev_ResetProfile"):FireServer()
	log("reset requested")
else
	devRemotes:WaitForChild("Dev_Resync"):FireServer()
	log("resumed with this profile")
end
task.spawn(function()
	while not pp.stop and not pp.done do
		local d = pp.data
		if d and d.ships and d.stats then
			local ok, err = pcall(step, d)
			if not ok then
				log("driver error: " .. tostring(err))
			end
		end
		task.wait(0.25)
	end
	log(if pp.done then "done" else "stopped")
end)
return "driver started"
