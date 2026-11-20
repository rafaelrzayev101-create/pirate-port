-- The two- and three-client check (stage 4 plan, P5, reading 15): Studio's
-- MCP drives one window and can't start "Clients and Servers", so the
-- check lives in the game. It runs only in Studio, with two players or
-- more, on "/multicheck" typed in a client's chat (MultiCheck.allowed);
-- that client is A, the next B, a third C. The server hands the clients
-- tasks (DevRemotes.Dev_MultiTask), checks the outcome on the server and
-- prints "[MultiClient] PASS|FAIL <check>: <detail>", then
-- "[MultiClient] done". The owner reads Output; I read every window's log
-- (tools/studio_log.py <file>).
--
-- Checks, in this order (A's garbage last: it blocks A's own Remotes):
--   1. ids are each profile's own: A's Voyage_Send of a ship A hasn't is
--      a strike, A's Item_Sell of B's item is not_in_hold with no strike,
--      A's Voyage_Send("ship_1") sends A's own ship only, and B's ships and
--      hold stay as they were;
--   2. A's banana sale lowers the shared price, A's fish sale leaves B's
--      own fish market alone;
--   3. one barrel, A and B click within 0.1 s: one reward;
--   4. the storm's goal filled by A's and B's sales: an egg to both; with
--      C: C reaches 10:00 of play mid-storm and gets the banner with the
--      time left;
--   5. A's garbage at every Remote and a flood of one (Item_AutoSell, 5 a
--      second: A's bucket empties, 20 strikes block A) don't change B's
--      profile or block B's honest call of the same Remote.
-- Every profile is copied at the start and put back at the end, its play
-- seconds plus the run's time (coins, stock, eggs, the storm's egg mark --
-- the run leaves nothing behind).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.logic.Items)
local ProfileSchema = require(Shared.logic.ProfileSchema)
local Ships = require(Shared.logic.Ships)
local Warehouse = require(Shared.logic.Warehouse)
local MultiCheck = require(Shared.util.MultiCheck)
local config = require(Shared.data.config)
local items = require(Shared.data.items)
local PlayerData = require(script.Parent.PlayerData)
local Remotes = require(script.Parent.Remotes)
local MarketService = require(script.Parent.MarketService)
local StormService = require(script.Parent.StormService)
local BarrelService = require(script.Parent.BarrelService)
local PlotService = require(script.Parent.Parent.World.PlotService)

local DevMultiClient = {}

local PAST, QUIET = 700, 300
local running = false
local taskEvent: RemoteEvent
local nextToken = 0
local replies: { [number]: { any } } = {}
local barrelResults: { [Player]: { any } } = {}

local function report(ok: boolean, name: string, detail: string)
	print(`[MultiClient] {if ok then "PASS" else "FAIL"} {name}: {detail}`)
end

-- A task for one client; waits for its reply (up to 10 s).
local function ask(player: Player, name: string, ...: any): { any }?
	nextToken += 1
	local token = nextToken
	taskEvent:FireClient(player, token, name, ...)
	local deadline = os.clock() + 10
	while replies[token] == nil and os.clock() < deadline do
		task.wait(0.1)
	end
	local reply = replies[token]
	replies[token] = nil
	return reply
end

local function deepEqual(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for key, value in a do
		if not deepEqual(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

local function copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for key, inner in value do
		out[key] = copy(inner)
	end
	return out
end

-- What A must not touch in B's profile.
local function snapshot(player: Player)
	local data = PlayerData.get(player) :: any
	return copy({
		coins = data.coins,
		inventory = data.inventory,
		ships = data.ships,
		warehouse = data.warehouse,
		market = data.market,
	})
end

local function setPlaySeconds(player: Player, seconds: number)
	PlayerData.update(player, function(data)
		data.stats.playSeconds = seconds
		return true
	end)
end

local function giveStock(player: Player, resourceId: string, units: number)
	PlayerData.update(player, function(data)
		local entry = data.warehouse[resourceId]
		if entry == nil then
			entry = { units = 0, goldUnits = 0, rainbowUnits = 0 }
			data.warehouse[resourceId] = entry
		end
		entry.units = (entry.units or 0) + units
		return true
	end)
end

local function put(player: Player, cframe: CFrame?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root ~= nil then
		root.Anchored = cframe ~= nil
		if cframe ~= nil then
			root.CFrame = cframe
		end
	end
end

local function checkIds(a: Player, b: Player)
	local dataA = PlayerData.get(a) :: any
	-- A sellable common A hasn't, the same one every run: an unsellable
	-- one would be not_sellable, a strike.
	local ids = {}
	for id, def in items do
		if def.rarity == "common" and Items.count(dataA, id, "normal") == 0 and Items.sellable(id, config, items) then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	local itemId = ids[1]
	local foreignShip = if dataA.ships.ship_3 == nil then "ship_3" else "ship_9"
	if itemId == nil then
		report(false, "ids are each profile's own", "no item A lacks")
		return
	end
	PlayerData.update(b, function(data)
		Items.add(data, itemId, "normal")
		return true
	end)
	local before = snapshot(b)
	ask(a, "fire", "Voyage_Send", foreignShip)
	ask(a, "fire", "Item_Sell", itemId, "normal", 1)
	task.wait(1)
	local sendStrikes = Remotes.devStrikes(a, "Voyage_Send")
	local sellStrikes = Remotes.devStrikes(a, "Item_Sell")
	local same = deepEqual(before, snapshot(b))
	-- A's own ship_1 sails, B's doesn't move (when A's is at its dock).
	-- Not checked is not passed: the owner reruns with A's ship at its dock.
	local ownShip = "NOT CHECKED: A's ship_1 isn't at its dock (Idle)"
	local ownOk = false
	local shipA = (PlayerData.get(a) :: any).ships.ship_1
	if shipA ~= nil and Ships.state(shipA, os.time()) == "Idle" then
		local shipsB = copy((PlayerData.get(b) :: any).ships)
		ask(a, "fire", "Voyage_Send", "ship_1")
		task.wait(1)
		local sailed = Ships.state((PlayerData.get(a) :: any).ships.ship_1, os.time()) == "AtSea"
		local still = deepEqual(shipsB, (PlayerData.get(b) :: any).ships)
		ownOk = sailed and still
		ownShip = `A's ship_1 at sea: {sailed}, B's ships unchanged: {still}`
	end
	report(
		sendStrikes >= 1 and sellStrikes == 0 and same and ownOk,
		"ids are each profile's own",
		`A's Voyage_Send({foreignShip}): {sendStrikes} strike(s); A's Item_Sell({itemId}): {sellStrikes}; B's profile unchanged: {same}; {ownShip}`
	)
	PlayerData.update(b, function(data)
		Items.remove(data, itemId, "normal")
		return true
	end)
end

local function checkMarket(a: Player, b: Player)
	local banana = config.seas[2]
	local priceBefore = MarketService.price(banana.resourceId, banana.baseValue)
	local fish = config.seas[1].resourceId
	local fishBefore = Warehouse.ownSupply(PlayerData.get(b) :: any, fish, os.time(), config)
	giveStock(a, banana.resourceId, 200)
	giveStock(a, fish, 200)
	ask(a, "fire", "Warehouse_Sell", banana.resourceId, "all")
	ask(a, "fire", "Warehouse_Sell", fish, "all")
	task.wait(1.5)
	local priceAfter = MarketService.price(banana.resourceId, banana.baseValue)
	local fishAfter = Warehouse.ownSupply(PlayerData.get(b) :: any, fish, os.time(), config)
	report(
		priceAfter < priceBefore and fishAfter <= fishBefore + 1e-9,
		"the shared market",
		string.format(
			"banana %.3f -> %.3f for everyone; B's own fish S %.1f -> %.1f",
			priceBefore,
			priceAfter,
			fishBefore,
			fishAfter
		)
	)
end

local function checkBarrel(a: Player, b: Player)
	local plot = PlotService.getPlot(a)
	if plot == nil then
		report(false, "one barrel, two clicks", "A has no plot")
		return
	end
	put(a, plot.origin * CFrame.new(-3, 3.5, 24))
	put(b, plot.origin * CFrame.new(3, 3.5, 24))
	-- The server's record of both paths forgets the move (historySeconds).
	task.wait(config.barrels.historySeconds + 1)
	local id = BarrelService.forceFor(a)
	if id == nil then
		report(false, "one barrel, two clicks", "no room for a barrel")
		put(a, nil)
		put(b, nil)
		return
	end
	barrelResults = {}
	local at = workspace:GetServerTimeNow() + 1.5
	task.spawn(ask, a, "click_at", id, at)
	task.spawn(ask, b, "click_at", id, at + 0.05)
	task.wait(4)
	local taken, gone = 0, 0
	local parts = {}
	for player, result in barrelResults do
		if result[1] then
			taken += 1
		elseif result[2] == "gone" then
			gone += 1
		end
		table.insert(parts, `{player.Name}: {if result[1] then "taken" else tostring(result[2])}`)
	end
	report(taken == 1 and gone == 1, "one barrel, two clicks", table.concat(parts, ", "))
	put(a, nil)
	put(b, nil)
end

local function checkStorm(a: Player, b: Player, c: Player?)
	for _, player in { a, b } do
		PlayerData.update(player, function(data)
			data.storms.lastEggStormAt = 0
			return true
		end)
	end
	if c ~= nil then
		setPlaySeconds(c, QUIET)
	end
	if StormService.devGoal() ~= nil then
		report(false, "the storm's goal by two players", "a storm is on already: run /multicheck again after it ends")
		return
	end
	StormService.forceStorm()
	task.wait(1)
	local goal = StormService.devGoal()
	if goal == nil then
		report(false, "the storm's goal by two players", "no storm")
		return
	end
	-- Each sells fish worth about 0.6 of the goal at the base price (its
	-- own market drops the price a little): neither alone, both together.
	local fish = config.seas[1]
	local units = math.ceil(0.6 * goal.goal / fish.baseValue)
	giveStock(a, fish.resourceId, units)
	giveStock(b, fish.resourceId, units)
	ask(a, "fire", "Warehouse_Sell", fish.resourceId, "all")
	task.wait(0.5)
	local half = StormService.devGoal()
	ask(b, "fire", "Warehouse_Sell", fish.resourceId, "all")
	task.wait(2)
	local after = StormService.devGoal()
	local eggA = (PlayerData.get(a) :: any).storms.lastEggStormAt == goal.startedAt
	local eggB = (PlayerData.get(b) :: any).storms.lastEggStormAt == goal.startedAt
	report(
		after ~= nil and after.reached and half ~= nil and not half.reached and eggA and eggB,
		"the storm's goal by two players",
		string.format(
			"goal %.0f; after A %.0f%s; after both reached=%s; eggs A %s, B %s",
			goal.goal,
			half and half.filled or -1,
			if half and half.reached then " (reached by A alone)" else "",
			tostring(after and after.reached),
			tostring(eggA),
			tostring(eggB)
		)
	)
	if c ~= nil then
		ask(c, "announces_reset")
		setPlaySeconds(c, PAST)
		task.wait(3)
		local reply = ask(c, "announces")
		local left = reply and reply[1]
		report(
			type(left) == "number" and left > 0 and left < config.storms.durationMinutes * 60,
			"a third player reaching 10:00 mid-storm",
			`the storm's banner with {tostring(left)} s left`
		)
	end
end

local function checkGarbage(a: Player, b: Player)
	local dataB = PlayerData.get(b) :: any
	local before = snapshot(b)
	local enabled = dataB.settings.autoSell.common
	local sent = ask(a, "garbage")
	-- A flood of one Remote: 25 calls 5 a second -- the bucket holds, 20
	-- strikes within 10 s block A on it.
	ask(a, "flood", "Item_AutoSell", 25, 0.2)
	task.wait(1)
	local _, blockedA = Remotes.devStrikes(a, "Item_AutoSell")
	ask(b, "fire", "Item_AutoSell", "common", not enabled)
	task.wait(1)
	local flipped = (PlayerData.get(b) :: any).settings.autoSell.common == not enabled
	local strikes, blocked = Remotes.devStrikes(b, "Item_AutoSell")
	local same = deepEqual(before, snapshot(b))
	report(
		blockedA and flipped and strikes == 0 and not blocked and same,
		"A's garbage leaves B alone",
		`A sent {sent and sent[1] or "?"} garbage calls and a flood, A blocked on Item_AutoSell: {blockedA}; B's honest Item_AutoSell went through: {flipped} ({strikes} strikes, blocked {blocked}); B's profile unchanged: {same}`
	)
	ask(b, "fire", "Item_AutoSell", "common", enabled)
end

local function run(starter: Player)
	running = true
	print("[MultiClient] start")
	local others = {}
	for _, player in Players:GetPlayers() do
		if player ~= starter then
			table.insert(others, player)
		end
	end
	table.sort(others, function(x, y)
		return x.UserId < y.UserId
	end)
	local a, b, c = starter, others[1], others[2]
	local saved = {}
	local startedAt = os.clock()
	for _, player in { a, b, c } do
		local data = PlayerData.get(player)
		if data ~= nil then
			saved[player] = ProfileSchema.deepCopy(data)
			setPlaySeconds(player, PAST)
		end
	end
	task.wait(1)
	for _, check in
		{
			function()
				checkIds(a, b)
			end,
			function()
				checkMarket(a, b)
			end,
			function()
				checkBarrel(a, b)
			end,
			function()
				checkStorm(a, b, c)
			end,
			function()
				checkGarbage(a, b)
			end,
		}
	do
		local ok, failure = pcall(check)
		if not ok then
			report(false, "a check broke", tostring(failure))
		end
	end
	-- Every profile back as it was, its play seconds plus the run's time.
	local elapsed = math.floor(os.clock() - startedAt)
	for player, copied in saved do
		if player.Parent ~= nil then
			PlayerData.update(player, function(data)
				for key in data do
					data[key] = nil
				end
				for key, value in ProfileSchema.deepCopy(copied) do
					data[key] = value
				end
				data.stats.playSeconds += elapsed
				return true
			end)
			PlayerData.resyncForStudio(player)
			PlotService.syncPlot(player)
			local now = ProfileSchema.deepCopy(PlayerData.get(player)) :: any
			local was = ProfileSchema.deepCopy(copied) :: any
			now.stats.playSeconds, was.stats.playSeconds = 0, 0
			report(deepEqual(now, was), "profile restored", player.Name)
		end
	end
	print("[MultiClient] done")
	running = false
end

local function onCommand(player: Player, text: string?)
	local isCommand = MultiCheck.allowed(true, 2, text)
	if running then
		if isCommand then
			print("[MultiClient] ignored: a check is running")
		end
		return
	end
	if not MultiCheck.allowed(RunService:IsStudio(), #Players:GetPlayers(), text) then
		if isCommand then
			print(`[MultiClient] ignored: {#Players:GetPlayers()} player(s), two or more needed`)
		end
		return
	end
	task.spawn(run, player)
end

function DevMultiClient.init()
	if not RunService:IsStudio() then
		return
	end
	local folder = ReplicatedStorage:WaitForChild("DevRemotes")
	taskEvent = Instance.new("RemoteEvent")
	taskEvent.Name = "Dev_MultiTask"
	taskEvent.Parent = folder
	local replyEvent = Instance.new("RemoteEvent")
	replyEvent.Name = "Dev_MultiReply"
	replyEvent.OnServerEvent:Connect(function(player, token, ...)
		if token == "barrel_click" then
			local id = ...
			if typeof(id) == "number" then
				barrelResults[player] = { BarrelService.click(player, id) }
			end
		elseif typeof(token) == "number" then
			replies[token] = { ... }
		end
	end)
	replyEvent.Parent = folder
	-- The owner's command: a chat command, and the chat message as a
	-- fallback (either way MultiCheck decides).
	local command = Instance.new("TextChatCommand")
	command.Name = "MultiCheckCommand"
	command.PrimaryAlias = MultiCheck.COMMAND
	command.Triggered:Connect(function(source, text)
		local player = Players:GetPlayerByUserId(source.UserId)
		if player ~= nil then
			onCommand(player, text)
		end
	end)
	command.Parent = TextChatService
	local function watch(player: Player)
		player.Chatted:Connect(function(text)
			onCommand(player, text)
		end)
	end
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
end

return DevMultiClient
