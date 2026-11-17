-- The rejected-call log of Remotes, folded (stage 4 plan, reading 11): at
-- most one line per player and Remote every `windowSeconds`. Every
-- rejected call used to warn on its own -- 20 lines until a block, 20
-- again after it, for each of 20 Remotes.
--
-- The first rejection after a quiet window is logged at once and opens a
-- window; the rest are counted. When the window ends with rejections in
-- it, one line gives their count, reasons and the window's real length
-- (a late flush makes it longer), and a new window opens then; a window
-- that ends with none closes, and the next rejection is logged at once
-- again. Under steady garbage: one line per window; the lines' counts
-- add up to every rejection. A player who leaves gets their open
-- windows' lines at once. A block is always logged at once: it can't
-- repeat within the window it starts. No Roblox API, so Lune tests it.

local RemoteLog = {}

export type Window = { who: string, remote: string, openedAt: number, count: number, reasons: { [string]: number } }
export type State = { windowSeconds: number, windows: { [string]: Window } }

function RemoteLog.new(windowSeconds: number): State
	return { windowSeconds = windowSeconds, windows = {} }
end

local function key(who: string, remote: string): string
	return `{who}\0{remote}`
end

local function summary(window: Window, seconds: number): string
	seconds = math.floor(seconds + 0.5)
	local reasons = {}
	for reason, count in window.reasons do
		table.insert(reasons, `{reason} x{count}`)
	end
	table.sort(reasons)
	local reasonText = table.concat(reasons, ", ")
	return `[Remotes] {window.remote} from {window.who}: {window.count} more rejected in {seconds} s ({reasonText})`
end

-- A rejected call of `remote` from `who` (a player's name) for `reason`
-- at `now`; returns the line to log now, or nil while it's counted.
function RemoteLog.reject(state: State, who: string, remote: string, reason: string, now: number): string?
	local id = key(who, remote)
	local window = state.windows[id]
	if window == nil then
		state.windows[id] = { who = who, remote = remote, openedAt = now, count = 0, reasons = {} }
		return `[Remotes] {remote} from {who}: {reason}`
	end
	window.count += 1
	window.reasons[reason] = (window.reasons[reason] or 0) + 1
	return nil
end

-- A block began: logged at once, whatever the window holds.
function RemoteLog.blocked(_state: State, who: string, remote: string, seconds: number): string
	return `[Remotes] {remote} from {who}: blocked for {seconds} s`
end

-- The lines of every window that ended by `now`, sorted. A window with
-- rejections gives its line and opens the next one now; an empty one
-- closes.
function RemoteLog.flush(state: State, now: number): { string }
	local lines = {}
	for id, window in state.windows do
		if now - window.openedAt >= state.windowSeconds then
			if window.count > 0 then
				table.insert(lines, summary(window, now - window.openedAt))
				window.openedAt = now
				window.count = 0
				window.reasons = {}
			else
				state.windows[id] = nil
			end
		end
	end
	table.sort(lines)
	return lines
end

-- A player left: their windows close, and those with rejections counted
-- give their lines now (sorted) -- the last of a garbage stream is not
-- lost with the player.
function RemoteLog.forget(state: State, who: string, now: number): { string }
	local lines = {}
	for id, window in state.windows do
		if window.who == who then
			if window.count > 0 then
				table.insert(lines, summary(window, now - window.openedAt))
			end
			state.windows[id] = nil
		end
	end
	table.sort(lines)
	return lines
end

return RemoteLog
