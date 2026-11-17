-- Player profiles on ProfileStore (SPEC_SYSTEMS §3, §10) and their
-- replication to the owning client through State_Sync.
--
-- Only the server changes a profile, through PlayerData.update or a
-- before-sync hook (PlayerData.beforeSync: the book's section rewards,
-- commit H), so every change reaches the client. Sync is a delta at
-- section level: each flush runs the before-sync hooks, then sends the
-- top-level profile sections that differ from what the client last got,
-- plus queued `events` for popups and sounds.
--
-- Studio writes to a separate store (STORE_NAME .. "_Studio"), so Play
-- tests never touch live player data.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local ProfileStore = require(ServerScriptService:WaitForChild("ServerPackages"):WaitForChild("ProfileStore"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local ProfileSchema = require(Shared.logic.ProfileSchema)
local Catalog = require(Shared.logic.Catalog)
local config = require(Shared.data.config)
local Strings = require(Shared.data.strings)
local Remotes = require(script.Parent.Remotes)

local PlayerData = {}

local STORE_NAME = "PlayerData_v1" .. (if RunService:IsStudio() then "_Studio" else "")
-- Sections the client never needs.
local PRIVATE_SECTIONS = { purchases = true }

type Profile = any -- ProfileStore's Profile<T>
type Listener = (player: Player, data: ProfileSchema.Profile) -> ()

local store = ProfileStore.New(STORE_NAME, ProfileSchema.template())
local profiles: { [Player]: Profile } = {}
local lastSent: { [Player]: { [string]: any } } = {}
local pendingEvents: { [Player]: { any } } = {}
local dirty: { [Player]: boolean } = {}
local loadedListeners: { Listener } = {}
local resetListeners: { Listener } = {}
local unloadListeners: { (player: Player) -> () } = {}
local beforeReleaseHooks: { (player: Player, data: any) -> () } = {}
-- Hooks run on every flush before the sections are compared; what they
-- change and the events they push go out in the same State_Sync.
local beforeSyncHooks: { (player: Player, data: any) -> () } = {}
local playCarry: { [Player]: number } = {}

local function deepEqual(a: any, b: any): boolean
	if type(a) ~= type(b) then
		return false
	end
	if type(a) ~= "table" then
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

-- Sends the sections that changed since the last sync (all of them when
-- `full`), plus queued events.
local function flush(player: Player, full: boolean?)
	local profile = profiles[player]
	if profile == nil then
		return
	end
	-- The before-sync hooks (a failing one never stops the sync).
	for _, hook in beforeSyncHooks do
		local ok, err = pcall(hook, player, profile.Data)
		if not ok then
			warn(`[PlayerData] before-sync hook failed for {player.Name}: {err}`)
		end
	end
	local sent = lastSent[player] or {}
	local changed = {}
	local any = false
	for key, value in profile.Data do
		if not PRIVATE_SECTIONS[key] and (full or not deepEqual(value, sent[key])) then
			local copy = ProfileSchema.deepCopy(value)
			changed[key] = copy
			sent[key] = ProfileSchema.deepCopy(copy)
			any = true
		end
	end
	lastSent[player] = sent
	local events = pendingEvents[player]
	pendingEvents[player] = nil
	dirty[player] = nil
	if any or events ~= nil or full then
		Remotes.fire(player, "State_Sync", { full = full == true, changed = changed, events = events or {} })
	end
end

-- Runs the before-release hooks on a profile about to be saved and
-- ended. Synchronous and guarded: a failing hook must not stop the save.
local function runBeforeRelease(player: Player, profile)
	for _, hook in beforeReleaseHooks do
		local ok, err = pcall(hook, player, profile.Data)
		if not ok then
			warn(`[PlayerData] before-release hook failed for {player.Name}: {err}`)
		end
	end
end

local function onPlayerAdded(player: Player)
	local profile = store:StartSessionAsync(`Player_{player.UserId}`, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	if profile == nil then
		player:Kick(Strings.kick.loadFailed)
		return
	end

	profile:AddUserId(player.UserId)
	local ok, reason = ProfileSchema.migrate(profile.Data)
	if not ok then
		warn(`[PlayerData] {player.Name}: {reason}`)
		profile:EndSession()
		player:Kick(Strings.kick.newerVersion)
		return
	end
	-- The book's start marks (commit G): new and old profiles alike.
	Catalog.startMarks(profile.Data, config)

	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		player:Kick(Strings.kick.sessionEnded)
	end)

	if player.Parent ~= Players then
		profile:EndSession()
		return
	end

	-- The before-release hooks run inside ProfileStore's last save, right
	-- before it writes -- whether the session ends on leave, on shutdown
	-- (ProfileStore's own BindToClose may run before ours) or by hand. Not
	-- when another server took the session ("External").
	profile.OnLastSave:Connect(function(saveReason)
		if saveReason ~= "External" then
			runBeforeRelease(player, profile)
		end
	end)

	profiles[player] = profile
	if profile.Data.offers.firstJoinAt == 0 then
		profile.Data.offers.firstJoinAt = os.time()
	end
	flush(player, true)
	for _, listener in loadedListeners do
		task.spawn(listener, player, profile.Data)
	end
end

local function onPlayerRemoving(player: Player)
	for _, listener in unloadListeners do
		task.spawn(listener, player)
	end
	local profile = profiles[player]
	profiles[player] = nil
	lastSent[player] = nil
	pendingEvents[player] = nil
	dirty[player] = nil
	playCarry[player] = nil
	if profile ~= nil then
		profile:EndSession()
	end
end

-- The loaded profile data, or nil while loading / after the session ended.
function PlayerData.get(player: Player): ProfileSchema.Profile?
	local profile = profiles[player]
	if profile == nil or not profile:IsActive() then
		return nil
	end
	return profile.Data
end

-- Runs `fn` on the player's data and schedules a sync. Returns whatever
-- `fn` returns, or nil if the profile isn't loaded. `fn` must not yield.
function PlayerData.update(player: Player, fn: (data: ProfileSchema.Profile) -> ...any): ...any
	local data = PlayerData.get(player)
	if data == nil then
		return nil
	end
	dirty[player] = true
	return fn(data)
end

-- Queues a UI event (popup, sound, flash) for the next sync.
function PlayerData.pushEvent(player: Player, event: { [string]: any })
	if profiles[player] == nil then
		return
	end
	local queue = pendingEvents[player]
	if queue == nil then
		queue = {}
		pendingEvents[player] = queue
	end
	table.insert(queue, event)
	dirty[player] = true
end

function PlayerData.onLoaded(listener: Listener)
	table.insert(loadedListeners, listener)
	for player, profile in profiles do
		task.spawn(listener, player, profile.Data)
	end
end

function PlayerData.onReset(listener: Listener)
	table.insert(resetListeners, listener)
end

function PlayerData.onUnloading(listener: (player: Player) -> ())
	table.insert(unloadListeners, listener)
end

-- Registers a hook run on every flush, before the delta (commit H). It
-- must not yield; PlayerData.pushEvent from it joins the same sync.
function PlayerData.beforeSync(hook: (player: Player, data: ProfileSchema.Profile) -> ())
	table.insert(beforeSyncHooks, hook)
end

-- `hook(player, data)` changes the profile as its session ends, inside
-- the last save before it writes (profile.OnLastSave): on leave, on server
-- shutdown, in Studio when Play stops. It must not yield.
function PlayerData.beforeRelease(hook: (player: Player, data: ProfileSchema.Profile) -> ())
	table.insert(beforeReleaseHooks, hook)
end

-- Studio only: wipes the player's profile back to a new player.
function PlayerData.resetForStudio(player: Player)
	assert(RunService:IsStudio(), "profile reset is Studio-only")
	local profile = profiles[player]
	if profile == nil then
		return
	end
	profile.Data = ProfileSchema.template()
	profile.Data.offers.firstJoinAt = os.time()
	Catalog.startMarks(profile.Data, config)
	pendingEvents[player] = nil
	for _, listener in resetListeners do
		listener(player, profile.Data)
	end
	flush(player, true)
end

-- Studio only: the cost of a flush (stage 3 plan, commit M; the owner's
-- audit: before stage 6). `count` flushes of each case -- a full sync, a
-- delta of a small change (the coins +1 / -1 in turn: every Heartbeat's
-- path), a delta of the book (one catalog row's flag off / on in turn: the
-- catalog section copied twice) -- timed by os.clock with the before-sync
-- hooks; a yield every 100 flushes and between the cases (Studio's script
-- timeout is 10 s). Nothing stays changed: the coins and the row come back,
-- the rewards are claimed already. Returns { [case] = { median, p90, max }
-- in ms }, the profile's keys (all levels) and its catalog rows found.
local measuring: { [Player]: boolean } = {}

function PlayerData.measureFlushForStudio(player: Player, count: number)
	assert(RunService:IsStudio(), "the flush measure is Studio-only")
	local profile = profiles[player]
	-- One measure at a time: a second one would mix the undoing.
	if profile == nil or measuring[player] then
		return nil
	end
	measuring[player] = true
	local data = profile.Data
	-- A found row to turn off and on (any), else none: the book's case is
	-- the small change then.
	local rowId, rowVariant = nil, nil
	for itemId, entry in data.catalog do
		for variant, found in entry do
			if found == true then
				rowId, rowVariant = itemId, variant
				break
			end
		end
		if rowId ~= nil then
			break
		end
	end
	local function stats(times: { number })
		table.sort(times)
		local function at(share: number): number
			return times[math.clamp(math.ceil(share * #times), 1, #times)] * 1000
		end
		return { median = at(0.5), p90 = at(0.9), max = times[#times] * 1000 }
	end
	local cases = {
		full = function(_index: number)
			flush(player, true)
		end,
		delta = function(index: number)
			data.coins += if index % 2 == 1 then 1 else -1
			flush(player)
		end,
		catalog = function(index: number)
			if rowId ~= nil then
				data.catalog[rowId][rowVariant] = index % 2 == 0
			else
				data.coins += if index % 2 == 1 then 1 else -1
			end
			flush(player)
		end,
	}
	local result = {}
	for _, name in { "full", "delta", "catalog" } do
		local times = table.create(count)
		for index = 1, count do
			local started = os.clock()
			cases[name](index)
			times[index] = os.clock() - started
			if index % 100 == 0 then
				task.wait()
				-- The player left while it yielded: stop, nothing to undo.
				if profiles[player] ~= profile then
					measuring[player] = nil
					return nil
				end
			end
		end
		-- An odd count leaves the change on: undo it.
		if count % 2 == 1 and name ~= "full" then
			if name == "catalog" and rowId ~= nil then
				data.catalog[rowId][rowVariant] = true
			else
				data.coins -= 1
			end
			flush(player)
		end
		result[name] = stats(times)
		task.wait()
		if profiles[player] ~= profile then
			measuring[player] = nil
			return nil
		end
	end
	measuring[player] = nil
	local function keys(value: any): number
		local total = 0
		if type(value) == "table" then
			for _, inner in value do
				total += 1 + keys(inner)
			end
		end
		return total
	end
	local rows = 0
	for _, entry in data.catalog do
		for _, found in entry do
			rows += if found == true then 1 else 0
		end
	end
	result.keys = keys(data)
	result.rows = rows
	return result
end

-- Studio only: sends the whole profile copy again (a full State_Sync), for
-- checks that connect after the join's own full sync (tools/play, MCP).
function PlayerData.resyncForStudio(player: Player)
	assert(RunService:IsStudio(), "resync is Studio-only")
	if profiles[player] ~= nil then
		flush(player, true)
	end
end

function PlayerData.init()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	RunService.Heartbeat:Connect(function()
		for player in dirty do
			flush(player)
		end
	end)

	-- Play time (stats.playSeconds) drives the first-minutes script. It
	-- changes every second, so it rides along with other syncs instead of
	-- triggering its own.
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(1)
			local now = os.clock()
			local elapsed = now - last
			last = now
			for player, profile in profiles do
				if profile:IsActive() then
					local total = (playCarry[player] or 0) + elapsed
					local whole = math.floor(total)
					playCarry[player] = total - whole
					profile.Data.stats.playSeconds += whole
				end
			end
		end
	end)

	-- Ending each session saves it; the before-release hooks run inside
	-- that last save (profile.OnLastSave), so their order against
	-- ProfileStore's own BindToClose doesn't matter.
	game:BindToClose(function()
		for player, profile in profiles do
			profiles[player] = nil
			profile:EndSession()
		end
	end)
end

return PlayerData
