-- The client's read-only copy of its profile, kept current by State_Sync
-- (SPEC_SYSTEMS §3: only the server changes a profile). Also the single
-- place the UI sends intents from.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = require(ReplicatedStorage:WaitForChild("Shared").logic.Ships)

local State = {}

export type ChangedListener = (data: { [string]: any }, changedKeys: { [string]: boolean }, full: boolean) -> ()
export type EventListener = (event: { [string]: any }) -> ()

State.data = nil :: { [string]: any }?

local remotes: Instance
local changedListeners: { ChangedListener } = {}
local eventListeners: { EventListener } = {}

function State.init()
	remotes = ReplicatedStorage:WaitForChild("Remotes")
	local sync = remotes:WaitForChild("State_Sync") :: RemoteEvent
	sync.OnClientEvent:Connect(function(payload)
		if payload.full or State.data == nil then
			State.data = {}
		end
		local data = State.data :: { [string]: any }
		local keys = {}
		for key, value in payload.changed do
			data[key] = value
			keys[key] = true
		end
		for _, listener in changedListeners do
			task.spawn(listener, data, keys, payload.full == true)
		end
		for _, event in payload.events do
			for _, listener in eventListeners do
				task.spawn(listener, event)
			end
		end
	end)
end

-- Called on every sync; immediately too if data is already here.
function State.onChanged(listener: ChangedListener)
	table.insert(changedListeners, listener)
	if State.data ~= nil then
		task.spawn(listener, State.data, {}, true)
	end
end

function State.onEvent(listener: EventListener)
	table.insert(eventListeners, listener)
end

-- Called when a ship comes back to its dock or leaves it: that changes
-- with time alone, with no sync, and the windows that offer "Снять", a
-- replacement or the rebuild at the dock (a ship back with its cargo
-- stands there, stage 3 plan, commit 5.6a) draw again.
local dockListeners: { () -> () } = {}
local DOCK_CHECK_SECONDS = 0.5
function State.onDockChanged(listener: () -> ())
	table.insert(dockListeners, listener)
	if #dockListeners > 1 then
		return
	end
	task.spawn(function()
		local last = nil
		while true do
			task.wait(DOCK_CHECK_SECONDS)
			local data = State.data
			if data ~= nil and data.ships ~= nil then
				local now = State.gameNow()
				local parts = {}
				for shipId, ship in data.ships do
					table.insert(parts, shipId .. (if Ships.atDock(ship, now) then "+" else "-"))
				end
				table.sort(parts)
				local signature = table.concat(parts, ",")
				if last ~= nil and signature ~= last then
					for _, each in dockListeners do
						task.spawn(each)
					end
				end
				last = signature
			end
		end
	end)
end

-- Server-synchronised Unix time, for voyage timers (profiles store os.time()).
function State.serverNow(): number
	return workspace:GetServerTimeNow()
end

-- Server time as the server's os.time() will see it when a request lands:
-- GetServerTimeNow can run a fraction of a second ahead, so anything that
-- lights a button for a server-side check (a boat ready to claim) uses
-- this, and the server never answers "not ready" to the first press.
State.CLOCK_MARGIN = 0.25
function State.gameNow(): number
	return workspace:GetServerTimeNow() - State.CLOCK_MARGIN
end

-- Sends an intent; the server decides the outcome (CLAUDE.md, rule 2).
function State.send(remoteName: string, ...: any)
	local event = remotes:FindFirstChild(remoteName) :: RemoteEvent?
	assert(event ~= nil, `unknown Remote {remoteName}`)
	event:FireServer(...)
end

return State
