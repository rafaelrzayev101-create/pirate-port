--# selene: allow(global_usage) -- `shared` carries the check between MCP calls
-- Play check through Studio's MCP (execute_luau on the Client), stage 4
-- plan, P1 (every Remote under garbage), by steps (the runner
-- run_remote_fuzz.py does the rest):
--   "start"    keeps the synced profile in shared.ppFuzz (Dev_Resync);
--   "sea"      "<seaUnlocked>/<config.launchLastSea>" from a full sync;
--   "names"    the client -> server Remotes, sorted, comma-separated;
--   "snapshot" one hash per top-level profile key, "key=hash" a line;
--              stats.playSeconds and daily.playSeconds are zeroed and
--              `market` left out (they change with time alone);
--   "rounds"   rounds %FIRST%..%LAST%: every Remote once a round, a second
--              apart -- about one call a second each, below the bucket
--              (10, 5 a second) and the strikes (20 in 10 s), so the
--              garbage reaches the schema and, if it passes, the handler;
--   "autosell" settings.autoSell.common of the synced profile;
--   "honest"   Item_AutoSell("common", %VALUE%) once;
--   "strikes"  %COUNT% invalid Item_AutoSell calls, 3 a second (below the
--              refill, so each one strikes);
--   "units"    the warehouse's %RESOURCE% units;
--   "richest"  the warehouse's resource with the most units, "id=units";
--   "flood"    %COUNT% honest Warehouse_Sell(%RESOURCE%, 1) in one frame.
-- Garbage: the plan's set -- nil, true, 0, -1, 0.5, NaN, +-huge, 2^53, "",
-- 10 000 characters, "../x", {}, {1, 2}, a Vector3, workspace -- plus
-- foreign ids ("ship_9", "pet_7", "egg_s9_basic", sea 8). A tuple of these
-- passes a schema only through ids and positive integers, and those are
-- foreign, so a passing call is a foreign request, never an honest one.
-- Each Remote also gets its own foreign call (FOREIGN below) every sixth
-- round: the right types with ids that aren't the player's, to reach the
-- handlers behind variant and enum arguments. Item_AutoSell has none: any
-- call that passes its schema is an honest one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemoteSchemas = require(Shared.logic.RemoteSchemas)
local STEP = "%STEP%"

local VALUES = {
	function()
		return nil
	end,
	function()
		return true
	end,
	function()
		return 0
	end,
	function()
		return -1
	end,
	function()
		return 0.5
	end,
	function()
		return 0 / 0
	end,
	function()
		return math.huge
	end,
	function()
		return -math.huge
	end,
	function()
		return 2 ^ 53
	end,
	function()
		return ""
	end,
	function()
		return string.rep("x", 10000)
	end,
	function()
		return "../x"
	end,
	function()
		return {}
	end,
	function()
		return { 1, 2 }
	end,
	function()
		return Vector3.new(1, 2, 3)
	end,
	function()
		return workspace
	end,
	function()
		return "ship_9"
	end,
	function()
		return "pet_7"
	end,
	function()
		return "egg_s9_basic"
	end,
	function()
		return 8
	end,
}

local FOREIGN = {
	Voyage_Send = { "ship_9" },
	Voyage_Claim = { "ship_9" },
	Warehouse_Sell = { "ship_9", "all" },
	Egg_Open = { "egg_s9_basic", 1 },
	Item_Merge = { "pet_7", "gold" },
	Item_Sell = { "pet_7", "normal", 1 },
	Ship_Equip = { "ship_9", "slot_9", "pet_7", "normal" },
	Ship_Unequip = { "ship_9", "slot_9" },
	Gate_Unlock = { 8 },
	Shipyard_Buy = { "ship_9" },
	Ship_Upgrade = { "ship_9", "cargo" },
	Boss_Fight = { "ship_9" },
	Reward_Claim = { "ship_9", "pet_7" },
	Pet_Equip = { "slot_9", "pet_7", "normal" },
	Pet_Unequip = { "slot_9" },
	Tavern_Buy = { 8, 8 },
	Catalog_Seen = { 8 },
	Forge_Rarity = { "pet_7", "normal" },
	Forge_Kind = { "pet_7", "pet_7", "pet_7", "normal", "ship_9" },
}

local function names(): { string }
	local list = {}
	for name in RemoteSchemas do
		table.insert(list, name)
	end
	table.sort(list)
	return list
end

-- Round k's arguments for the Remote `index` of `names()` with an
-- n-argument schema: n most rounds, one extra, one short, none.
local LENGTHS = { 0, 0, 0, 1, -1, false }
local function garbage(k: number, index: number, n: number): { n: number, [number]: any }
	local delta = LENGTHS[k % #LENGTHS + 1]
	local length = if delta == false then 0 else math.max(0, n + delta)
	local args = { n = length }
	for i = 1, length do
		args[i] = VALUES[(k * 7 + i * 13 + index * 3) % #VALUES + 1]()
	end
	return args
end

if STEP == "sea" then
	-- Asked before "start": the profile's furthest open sea from a fresh
	-- full sync, against the launch's last sea.
	local config = require(Shared.data.config)
	local got = nil
	local connection = ReplicatedStorage.Remotes.State_Sync.OnClientEvent:Connect(function(payload)
		if payload.full then
			got = payload.changed
		end
	end)
	ReplicatedStorage.DevRemotes.Dev_Resync:FireServer()
	for _ = 1, 50 do
		if got ~= nil then
			break
		end
		task.wait(0.1)
	end
	connection:Disconnect()
	return `{got and got.seaUnlocked or "none"}/{config.launchLastSea}`
end

if STEP == "names" then
	return table.concat(names(), ",")
end

if STEP == "rounds" then
	local remotes = ReplicatedStorage.Remotes
	local first, last = tonumber("%FIRST%") :: number, tonumber("%LAST%") :: number
	local fired = 0
	for k = first, last do
		for index, name in names() do
			local foreign = FOREIGN[name]
			local args = if foreign ~= nil and k % 6 == 5
				then table.pack(table.unpack(foreign))
				else garbage(k, index, #RemoteSchemas[name])
			remotes[name]:FireServer(table.unpack(args, 1, args.n))
			fired += 1
		end
		task.wait(1)
	end
	return `fired={fired}`
end

if STEP == "honest" then
	ReplicatedStorage.Remotes.Item_AutoSell:FireServer("common", "%VALUE%" == "true")
	return "sent"
end

if STEP == "strikes" then
	local count = tonumber("%COUNT%") :: number
	for _ = 1, count do
		ReplicatedStorage.Remotes.Item_AutoSell:FireServer("x", true)
		task.wait(1 / 3)
	end
	return `struck={count}`
end

if STEP == "flood" then
	local remote = ReplicatedStorage.Remotes.Warehouse_Sell
	local count = tonumber("%COUNT%") :: number
	for _ = 1, count do
		remote:FireServer("%RESOURCE%", 1)
	end
	return `flooded={count}`
end

if STEP == "start" then
	local old = shared.ppFuzz
	if old ~= nil and old.connection ~= nil then
		old.connection:Disconnect()
	end
	local pp = { data = nil }
	shared.ppFuzz = pp
	pp.connection = ReplicatedStorage.Remotes.State_Sync.OnClientEvent:Connect(function(payload)
		if payload.full or pp.data == nil then
			pp.data = {}
		end
		for key, value in payload.changed do
			pp.data[key] = value
		end
	end)
	ReplicatedStorage.DevRemotes.Dev_Resync:FireServer()
	return "started"
end

local pp = shared.ppFuzz
local data = pp and pp.data
if data == nil then
	return "FAIL: no synced profile"
end

-- A value as text, keys sorted: the same table gives the same text.
local function serialize(value: any, out: { string })
	if typeof(value) == "table" then
		local keys = {}
		for key in value do
			table.insert(keys, key)
		end
		table.sort(keys, function(a, b)
			return tostring(a) < tostring(b)
		end)
		table.insert(out, "{")
		for _, key in keys do
			table.insert(out, tostring(key))
			table.insert(out, "=")
			serialize(value[key], out)
			table.insert(out, ";")
		end
		table.insert(out, "}")
	else
		table.insert(out, typeof(value))
		table.insert(out, ":")
		table.insert(out, if typeof(value) == "number" then string.format("%.17g", value) else tostring(value))
	end
end

-- djb2 mod 2^32: every step stays far below 2^53, exact in a double.
local function hash(text: string): number
	local h = 5381
	for i = 1, #text do
		h = (h * 33 + string.byte(text, i)) % 4294967296
	end
	return h
end

if STEP == "snapshot" then
	local lines = {}
	for key, value in data do
		if key ~= "market" then
			local copy = value
			if (key == "stats" or key == "daily") and typeof(value) == "table" then
				copy = table.clone(value)
				copy.playSeconds = 0
			end
			local out = {}
			serialize(copy, out)
			table.insert(lines, `{key}={hash(table.concat(out))}`)
		end
	end
	table.sort(lines)
	return table.concat(lines, "\n")
end

if STEP == "autosell" then
	return tostring(data.settings.autoSell.common)
end

if STEP == "units" then
	local entry = data.warehouse["%RESOURCE%"]
	return tostring(entry and entry.units or 0)
end

if STEP == "richest" then
	local best, units = "", 0
	for id, entry in data.warehouse do
		if entry.units > units then
			best, units = id, entry.units
		end
	end
	return `{best}={units}`
end
return "unknown step"
