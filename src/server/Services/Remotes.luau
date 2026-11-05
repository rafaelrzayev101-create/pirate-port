-- Creates every RemoteEvent (SPEC_SYSTEMS §9) and runs each client call
-- through RemoteGuard before its handler: blocked -> throttled -> invalid
-- arguments. Rejected calls are dropped quietly; invalid ones are logged.
--
-- A handler returns (ok, reason, invalid). `invalid = true` marks a
-- foreign or impossible request (someone else's ship, a step that isn't
-- available) and counts as a strike; a plain game refusal ("not enough
-- coins") returns ok = false without it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RemoteGuard = require(Shared.logic.RemoteGuard)
local config = require(Shared.data.config)

local G = RemoteGuard

local Remotes = {}

export type Handler = (player: Player, ...any) -> (boolean, string?, boolean?)

-- Client -> server intents and the exact arguments each one takes.
Remotes.SCHEMAS = {
	Voyage_Send = { G.id }, -- shipId
	Voyage_Claim = { G.id }, -- shipId
	Warehouse_Sell = { G.id, G.oneOf(G.positiveInteger, G.literal("all")) }, -- resourceId, amount | "all"
	Egg_Open = { G.id, G.positiveInteger }, -- eggId, count
	Item_Merge = { G.id, G.variant }, -- itemId, variant
	Ship_Equip = { G.id, G.id, G.id, G.variant }, -- shipId, slot, itemId, variant
	Gate_Unlock = { G.positiveInteger }, -- seaId
	Shipyard_Buy = { G.id }, -- buildingId | classId | goodsId
	Ship_Upgrade = { G.id, G.enum({ "cargo", "speed" }) }, -- shipId, track
	Boss_Fight = { G.id }, -- bossId
	Reward_Claim = { G.id, G.id }, -- kind, id
} :: { [string]: { RemoteGuard.Validator } }

-- Server -> client.
Remotes.SERVER_TO_CLIENT = { "State_Sync" }

local events: { [string]: RemoteEvent } = {}
local handlers: { [string]: Handler } = {}
local guardStates: { [Player]: RemoteGuard.State } = {}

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
	local verdict = RemoteGuard.check(state, name, os.clock(), Remotes.SCHEMAS[name], args, config.remotes)
	if verdict == "invalid" then
		warn(`[Remotes] {name} from {player.Name}: invalid arguments`)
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
		RemoteGuard.strike(state, name, os.clock(), config.remotes)
		warn(`[Remotes] {name} from {player.Name}: {reason or "refused"}`)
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
		event.Parent = folder
		events[name] = event
	end
	folder.Parent = ReplicatedStorage

	Players.PlayerRemoving:Connect(function(player)
		guardStates[player] = nil
	end)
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

return Remotes
