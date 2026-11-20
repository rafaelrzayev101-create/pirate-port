-- Creates every RemoteEvent (SPEC_SYSTEMS §9) and runs each client call
-- through RemoteGuard before its handler: blocked -> throttled -> invalid
-- arguments. Rejected calls are dropped quietly; invalid ones and strikes
-- are logged through RemoteLog -- at most a line per player and Remote
-- every 10 s, and every block at once (stage 4 plan, reading 11).
--
-- A handler returns (ok, reason, invalid). `invalid = true` marks a
-- foreign or impossible request (someone else's ship, a step that isn't
-- available) and counts as a strike; a plain game refusal ("not enough
-- coins") returns ok = false without it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemoteGuard = require(Shared.logic.RemoteGuard)
local RemoteSchemas = require(Shared.logic.RemoteSchemas)
local config = require(Shared.data.config)
local RemoteLog = require(script.Parent.RemoteLog)

local Remotes = {}

export type Handler = (player: Player, ...any) -> (boolean, string?, boolean?)

-- Client -> server intents and the exact arguments each one takes.
Remotes.SCHEMAS = RemoteSchemas

-- Server -> client (SPEC_SYSTEMS §9: no checks -- the server never listens
-- to them). Announce(kind, playerName, data): a server's announcement
-- (commit J: "catalog_master", { seaId }; stage 4: "storm", { secondsLeft },
-- and "find").
Remotes.SERVER_TO_CLIENT = { "State_Sync", "Announce" }

local events: { [string]: RemoteEvent } = {}
local handlers: { [string]: Handler } = {}
local guardStates: { [Player]: RemoteGuard.State } = {}
-- The log's window: a garbage stream of 20 Remotes from one player is a
-- line a Remote every 10 s, not 20 lines in the first 4 s of each.
local LOG_WINDOW_SECONDS = 10
local log = RemoteLog.new(LOG_WINDOW_SECONDS)

-- A rejected call; `blockStarted` -- its strike started a block.
local function logRejected(player: Player, name: string, reason: string, now: number, blockStarted: boolean)
	local line = RemoteLog.reject(log, player.Name, name, reason, now)
	if line ~= nil then
		warn(line)
	end
	if blockStarted then
		warn(RemoteLog.blocked(log, player.Name, name, config.remotes.blockSeconds))
	end
end

local function guardStateFor(player: Player): RemoteGuard.State
	local state = guardStates[player]
	if state == nil then
		state = RemoteGuard.newState()
		guardStates[player] = state
	end
	return state
end

local function reportHandlerError(name: string, player: Player, message: string)
	-- A bug in our own code: show it red in Output without stopping the
	-- dispatcher for everyone else.
	task.spawn(error, `[Remotes] {name} from {player.Name} failed: {message}`, 0)
end

local function dispatch(name: string, player: Player, ...: any)
	local state = guardStateFor(player)
	local args = table.pack(...)
	local now = os.clock()
	local verdict = RemoteGuard.check(state, name, now, Remotes.SCHEMAS[name], args, config.remotes)
	if verdict == "invalid" then
		-- check() struck inside; blocked now means this strike began it
		-- (a call while blocked never gets this far).
		logRejected(player, name, "invalid arguments", now, RemoteGuard.isBlocked(state, name, now))
		return
	elseif verdict ~= "ok" then
		return
	end

	local handler = handlers[name]
	if handler == nil then
		return
	end
	local ran, ok, reason, invalid = xpcall(handler, debug.traceback, player, table.unpack(args, 1, args.n))
	if not ran then
		reportHandlerError(name, player, tostring(ok))
		return
	end
	if not ok and invalid then
		local struckAt = os.clock()
		local blockStarted = RemoteGuard.strike(state, name, struckAt, config.remotes)
		logRejected(player, name, reason or "refused", struckAt, blockStarted)
	end
end

function Remotes.init()
	local folder = Instance.new("Folder")
	folder.Name = "Remotes"
	for name in Remotes.SCHEMAS do
		local event = Instance.new("RemoteEvent")
		event.Name = name
		event.OnServerEvent:Connect(function(player, ...)
			dispatch(name, player, ...)
		end)
		event.Parent = folder
		events[name] = event
	end
	for _, name in Remotes.SERVER_TO_CLIENT do
		local event = Instance.new("RemoteEvent")
		event.Name = name
		-- A client firing it is ignored: without a listener the server
		-- would queue its calls and warn.
		event.OnServerEvent:Connect(function() end)
		event.Parent = folder
		events[name] = event
	end
	folder.Parent = ReplicatedStorage

	Players.PlayerRemoving:Connect(function(player)
		guardStates[player] = nil
		for _, line in RemoteLog.forget(log, player.Name, os.clock()) do
			warn(line)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			for _, line in RemoteLog.flush(log, os.clock()) do
				warn(line)
			end
		end
	end)
end

-- An input that isn't a Remote -- a ClickDetector's MouseClick (stage 4
-- plan, S3: "Barrel_Click") -- through the same bucket and block as the
-- Remotes, under its own name: true when the call may go on. It has no
-- arguments to check, so it never strikes; a refusal by the game is no
-- strike either (reading 7).
function Remotes.input(name: string, player: Player): boolean
	return RemoteGuard.check(guardStateFor(player), name, os.clock(), {}, { n = 0 }, config.remotes) == "ok"
end

-- A refused input of a player that the log should see (BarrelService: a
-- path walking can't make), through the same window as rejected Remotes.
function Remotes.reject(player: Player, name: string, reason: string)
	logRejected(player, name, reason, os.clock(), false)
end

-- Studio-only (DevMultiClient, stage 4 plan, P5): how many strikes this
-- player has on `name` within the strike window, and whether it is blocked.
function Remotes.devStrikes(player: Player, name: string): (number, boolean)
	local state = guardStateFor(player)
	return #(state.strikes[name] or {}), RemoteGuard.isBlocked(state, name, os.clock())
end

function Remotes.handle(name: string, handler: Handler)
	assert(Remotes.SCHEMAS[name] ~= nil, `unknown Remote {name}`)
	assert(handlers[name] == nil, `Remote {name} already has a handler`)
	handlers[name] = handler
end

function Remotes.fire(player: Player, name: string, ...: any)
	local event = events[name]
	assert(event ~= nil, `unknown Remote {name}`)
	event:FireClient(player, ...)
end

-- To every player on the server.
function Remotes.fireAll(name: string, ...: any)
	local event = events[name]
	assert(event ~= nil, `unknown Remote {name}`)
	event:FireAllClients(...)
end

return Remotes
