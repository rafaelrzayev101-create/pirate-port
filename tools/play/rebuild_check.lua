--# selene: allow(global_usage) -- `shared` keeps the check's state between MCP calls
-- Play check through Studio's MCP (execute_luau on the Client), stage 3
-- part 1 commit 3: the rebuild into the sea's class, on a profile past
-- gate 3 with two boats (after tools/play/run_ftue.py). Plays as a player
-- would, through the same RemoteEvents the buttons send:
--   1. earns by voyages until there are coins for the sloop and a cargo
--      level, logging the goal bar ("Копи на шлюп" with its progress);
--   2. keeps boat 2 at its dock while boat 1 is at sea, reads the goal
--      ("Перестрой в шлюп") and the "Верфь" row, then rebuilds:
--      the server takes boat 2, the first ship at its dock;
--   3. checks coins (one price), classes, items, the sloop's level cards and
--      buys a sloop cargo level through boat 2 (Ship_Upgrade);
--   4. sends the sloop (sea 3, its cargo) and, with boat 1 still away, asks
--      for a second rebuild: the row says "в рейсе", the server ship_at_sea.
-- On a profile where one ship is a sloop already (a second run), it does the
-- rest for boat 1: spends below the sloop's price on sea-1 eggs, earns
-- while logging "Копи на шлюп", keeps boat 1 docked once the coins are
-- there and rebuilds it; then every ship is a sloop and the row is gone.
-- Sales pause while a purchase is checked, so the coins tell its price.
-- The runner (tools/play/run_rebuild_check.py) opens "Верфь" first and
-- reads shared.ppRebuild.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local Strings = require(Shared.data.strings)
local Ships = require(Shared.logic.Ships)
local Shipyard = require(Shared.logic.Shipyard)
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local devRemotes = ReplicatedStorage:WaitForChild("DevRemotes")
local gui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")

if shared.ppRebuild and shared.ppRebuild.connection then
	shared.ppRebuild.stop = true
	shared.ppRebuild.connection:Disconnect()
end
local pp = {
	log = {},
	rows = {},
	failures = 0,
	data = nil,
	stop = false,
	done = false,
	phase = "start",
	refused = {},
	t0 = os.clock(),
}
shared.ppRebuild = pp

local function log(text: string)
	table.insert(pp.log, string.format("%6.1fs %s", os.clock() - pp.t0, text))
end
local function check(label: string, ok: boolean, detail: string)
	if not ok then
		pp.failures += 1
	end
	table.insert(pp.rows, string.format("| %s | %s | %s |", label, detail, if ok then "PASS" else "FAIL"))
	log((if ok then "PASS " else "FAIL ") .. label .. ": " .. detail)
end

pp.connection = remotes:WaitForChild("State_Sync").OnClientEvent:Connect(function(payload)
	if payload.full or pp.data == nil then
		pp.data = {}
	end
	for key, value in payload.changed do
		pp.data[key] = value
	end
	for _, event in payload.events do
		if event.kind == "refused" then
			table.insert(pp.refused, event.reason)
			log("refused: " .. tostring(event.reason))
		elseif event.kind == "purchase" then
			log("purchase " .. tostring(event.what) .. " " .. tostring(event.classId or event.track or event.itemId))
		end
	end
end)

local function fire(name: string, ...)
	log(name .. " " .. table.concat(table.pack(...) :: any, " ", 1, select("#", ...)))
	remotes:WaitForChild(name):FireServer(...)
end

local function goalText(): string
	local bar = gui:FindFirstChild("GoalBar", true)
	if bar == nil or not bar.Visible then
		return "(no goal)"
	end
	local text = bar:FindFirstChild("Text") :: TextLabel?
	local value = bar:FindFirstChild("Value", true) :: TextLabel?
	return (if text then text.Text else "?") .. (if value and value.Text ~= "" then " [" .. value.Text .. "]" else "")
end

local function shopCard(name: string): (string?, GuiButton?)
	local window = gui:FindFirstChild("Windows") and gui.Windows:FindFirstChild("Shipyard")
	local frame = window and window:FindFirstChild(name, true)
	if frame == nil then
		return nil, nil
	end
	local texts = {}
	for _, label in frame:GetChildren() do
		if label:IsA("TextLabel") then
			table.insert(texts, label.Text)
		end
	end
	return table.concat(texts, " · "), frame:FindFirstChild("Buy") :: GuiButton?
end

local lastAction = {}
local function ready(key: string, gap: number): boolean
	if lastAction[key] and os.clock() - lastAction[key] < gap then
		return false
	end
	lastAction[key] = os.clock()
	return true
end

local SLOOP = config.shipClasses.sloop.price
local function levelPrice(d): number
	return Shipyard.upgradePrice(d, "sloop", "cargo", config)
end

local lastGoalLog = 0
local snapshot = nil
-- The ship kept at its dock in each phase (nil: every ship sails).
local HOLD = {
	rebuild = "ship_2",
	bought = "ship_2",
	levelled = "ship_2",
	rebuildB = "ship_1",
	boughtB = "ship_1",
}
local QUIET = { bought = true, levelled = true, boughtB = true }
local function step(d)
	local now = workspace:GetServerTimeNow() - 0.25
	if pp.phase == "start" then
		local classes = { d.ships.ship_1.class, d.ships.ship_2 and d.ships.ship_2.class }
		pp.phase = if classes[1] == "boat" and classes[2] == "boat" then "earn" else "spend"
		log(`start: ship_1 {classes[1]}, ship_2 {tostring(classes[2])}, coins {d.coins} -> {pp.phase}`)
	end
	-- Voyages: claim when back, send at once, except the held ship.
	for shipId, ship in d.ships do
		local state = Ships.state(ship, now)
		if state == "Ready" and ready("claim" .. shipId, 2) then
			fire("Voyage_Claim", shipId)
		elseif state == "Idle" and HOLD[pp.phase] ~= shipId and pp.phase ~= "spend" and ready("send" .. shipId, 2) then
			fire("Voyage_Send", shipId)
		end
	end
	for _, seaDef in config.seas do
		local entry = d.warehouse[seaDef.resourceId]
		if
			not QUIET[pp.phase]
			and entry
			and entry.units + entry.goldUnits + entry.rainbowUnits > 0
			and ready("sell" .. seaDef.resourceId, 4)
		then
			fire("Warehouse_Sell", seaDef.resourceId, "all")
		end
	end

	if pp.phase == "spend" then
		-- No ship sails while spending: income would match the eggs.
		if d.coins >= SLOOP then
			if ready("egg", 1) then
				fire("Egg_Open", "egg_s1_basic", 1)
			end
		else
			pp.phase = "earnB"
			log("spent down to " .. d.coins)
		end
	elseif pp.phase == "earnB" then
		if os.clock() - lastGoalLog > 10 then
			lastGoalLog = os.clock()
			local goal = goalText()
			log("goal: " .. goal)
			if pp.savingGoal == nil and d.coins < SLOOP then
				pp.savingGoal = goal
			end
		end
		if d.coins >= SLOOP then
			pp.phase = "rebuildB"
			log("enough coins: " .. d.coins)
		end
	elseif pp.phase == "rebuildB" then
		local ship = d.ships.ship_1
		if Ships.state(ship, now) == "Idle" and ship.voyage == nil then
			task.wait(1)
			check(
				"coins below the price: the goal is «Копи на шлюп» with coins / 2K",
				pp.savingGoal ~= nil
					and string.find(pp.savingGoal, "Копи на шлюп [", 1, true) ~= nil
					and string.find(pp.savingGoal, "/ 2K]", 1, true) ~= nil,
				tostring(pp.savingGoal)
			)
			local goal = goalText()
			check(
				"coins there and boat 1 docked: the goal turns to «Перестрой в шлюп»",
				string.find(goal, "Перестрой в шлюп", 1, true) ~= nil,
				goal
			)
			local row = shopCard("Rebuild")
			check(
				"the Верфь row offers boat 1",
				row ~= nil and string.find(row, "Перестроить корабль 1 в шлюп", 1, true) ~= nil,
				tostring(row)
			)
			snapshot = { coins = d.coins }
			fire("Shipyard_Buy", "sloop")
			pp.phase = "boughtB"
			pp.boughtAt = os.clock()
		end
	elseif pp.phase == "boughtB" and os.clock() - pp.boughtAt > 2 then
		check(
			"coins down by exactly the sloop's price (sales paused)",
			snapshot.coins - d.coins == SLOOP,
			`{snapshot.coins} -> {d.coins}`
		)
		check(
			"both ships are sloops now",
			d.ships.ship_1.class == "sloop" and d.ships.ship_2.class == "sloop",
			`ship_1 {d.ships.ship_1.class}, ship_2 {d.ships.ship_2.class}`
		)
		task.wait(1)
		local goal = goalText()
		check(
			"no rebuild row and no rebuild goal any more",
			shopCard("Rebuild") == nil and string.find(goal, "шлюп", 1, true) == nil,
			`row {tostring(shopCard("Rebuild"))}; goal «{goal}»`
		)
		pp.done = true
	elseif pp.phase == "earn" then
		if os.clock() - lastGoalLog > 15 then
			lastGoalLog = os.clock()
			log("goal: " .. goalText())
			if pp.savingGoal == nil and d.coins < SLOOP then
				pp.savingGoal = goalText()
			end
			pp.startCoins = pp.startCoins or d.coins
		end
		if d.coins >= SLOOP + levelPrice(d) + 200 then
			pp.phase = "rebuild"
			log("enough coins: " .. d.coins)
		end
	elseif pp.phase == "rebuild" then
		local s1, s2 = Ships.state(d.ships.ship_1, now), Ships.state(d.ships.ship_2, now)
		if s1 == "AtSea" and s2 == "Idle" and d.ships.ship_2.voyage == nil then
			task.wait(1) -- the goal bar and the window refresh on the sync
			if pp.savingGoal ~= nil then
				check(
					"while saving, the goal is «Копи на шлюп» with coins / 2K",
					string.find(pp.savingGoal, "Копи на шлюп", 1, true) ~= nil,
					pp.savingGoal
				)
			else
				log(`info: started with {pp.startCoins} coins, no saving phase to see`)
			end
			local goal = goalText()
			check(
				"boat 2 docked, coins there: the goal is «Перестрой в шлюп»",
				string.find(goal, "Перестрой в шлюп", 1, true) ~= nil,
				goal
			)
			local row, button = shopCard("Rebuild")
			check(
				"the Верфь row offers boat 2 for 2K with coins a minute was -> will be",
				row ~= nil
					and string.find(row, "Перестроить корабль 2 в шлюп", 1, true) ~= nil
					and string.find(row, "монет/мин", 1, true) ~= nil
					and button ~= nil
					and button.Text == "2K",
				string.format("«%s», button «%s»", tostring(row), if button then button.Text else "none")
			)
			snapshot = {
				coins = d.coins,
				equipped1 = d.ships.ship_1.equipped,
				equipped2 = d.ships.ship_2.equipped,
				boatLevels = d.upgrades.boat,
			}
			fire("Shipyard_Buy", "sloop")
			pp.phase = "bought"
			pp.boughtAt = os.clock()
		end
	elseif pp.phase == "bought" and os.clock() - pp.boughtAt > 2 then
		local spent = snapshot.coins - d.coins
		check("coins down by the sloop's price once (sales paused)", spent == SLOOP, `spent {spent}`)
		check(
			"boat 2 (docked) became the sloop, boat 1 (at sea) is still a boat",
			d.ships.ship_2.class == "sloop" and d.ships.ship_1.class == "boat",
			`ship_1 {d.ships.ship_1.class}, ship_2 {d.ships.ship_2.class}`
		)
		local same = true
		for slot, item in snapshot.equipped2 do
			local now2 = d.ships.ship_2.equipped[slot]
			same = same and now2 ~= nil and now2.id == item.id and now2.variant == item.variant
		end
		check("the rebuilt ship keeps its items in their slots", same, "")
		task.wait(1)
		local cargoCard = shopCard("Cargo_sloop")
		local boatCard = shopCard("Cargo_boat")
		check(
			"the window has the sloop's level cards (first) and still the boat's",
			cargoCard ~= nil and boatCard ~= nil,
			`sloop «{tostring(cargoCard)}»; boat «{tostring(boatCard)}»`
		)
		pp.levelBefore = (d.upgrades.sloop and d.upgrades.sloop.cargo) or 0
		pp.coinsBeforeLevel = d.coins
		pp.levelPrice = levelPrice(d)
		fire("Ship_Upgrade", "ship_2", "cargo")
		pp.phase = "levelled"
		pp.levelAt = os.clock()
	elseif pp.phase == "levelled" and os.clock() - pp.levelAt > 2 then
		local level = (d.upgrades.sloop and d.upgrades.sloop.cargo) or 0
		check(
			"a sloop cargo level bought through boat 2",
			level == pp.levelBefore + 1 and pp.coinsBeforeLevel - d.coins >= pp.levelPrice,
			`level {pp.levelBefore} -> {level}, price {pp.levelPrice}`
		)
		pp.expectedCargo = Ships.cargoUnits(d, d.ships.ship_2, 3, config, items)
		pp.phase = "after"
		pp.afterAt = os.clock()
	elseif pp.phase == "after" then
		local voyage = d.ships.ship_2.voyage
		if voyage ~= nil and pp.checkedVoyage == nil then
			pp.checkedVoyage = true
			check(
				"the sloop sails to sea 3 with floor(168 x k x its multipliers)",
				voyage.seaId == 3 and voyage.cargo == pp.expectedCargo,
				`sea {voyage.seaId}, cargo {voyage.cargo} (expected {pp.expectedCargo}, k {config.shipClasses.sloop.cargoFactor})`
			)
		end
		local s1 = Ships.state(d.ships.ship_1, now)
		-- At sea with time to spare: a boat back meanwhile stands at its dock
		-- and would be rebuilt (stage 3 plan, commit 5.6a).
		local left = if s1 == "AtSea" then Ships.readyAt(d.ships.ship_1.voyage) - now else 0
		if pp.checkedVoyage and s1 == "AtSea" and left > 5 and pp.askedAgain == nil then
			pp.askedAgain = true
			task.wait(0.5)
			local row = shopCard("Rebuild")
			check(
				"boat 1 at sea: the row says «в рейсе» and is off",
				row ~= nil and string.find(row, Strings.shipyard.rebuildAtSea, 1, true) ~= nil,
				tostring(row)
			)
			pp.refused = {}
			fire("Shipyard_Buy", "sloop")
			pp.askedAt = os.clock()
		end
		if pp.askedAt ~= nil and os.clock() - pp.askedAt > 2 then
			check(
				"the server answers ship_at_sea, no strike, nothing changes",
				pp.refused[1] == "ship_at_sea" and d.ships.ship_1.class == "boat",
				`refused {table.concat(pp.refused, ",")}, ship_1 {d.ships.ship_1.class}`
			)
			pp.done = true
		end
		if os.clock() - pp.afterAt > 240 then
			check("boat 1 at sea within 4 minutes for the ship_at_sea case", false, "timed out")
			pp.done = true
		end
	end
	if os.clock() - pp.t0 > 900 and not pp.done then
		check("the check finished within 15 minutes", false, "phase " .. pp.phase)
		pp.done = true
	end
end

devRemotes:WaitForChild("Dev_Resync"):FireServer()
log("resync requested")
task.spawn(function()
	while not pp.stop and not pp.done do
		local d = pp.data
		if d and d.ships and d.stats then
			local ok, err = pcall(step, d)
			if not ok then
				log("check error: " .. tostring(err))
			end
		end
		task.wait(0.25)
	end
	pp.connection:Disconnect()
	log(if pp.done then "done" else "stopped")
end)
return "started"
