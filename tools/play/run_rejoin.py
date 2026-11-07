#!/usr/bin/env python3
"""Rejoin check through Studio's built-in MCP (Stop / Play): leave while a
boat is at sea, stay away longer than its voyage, come back.

Expected (SPEC_SYSTEMS §6.1, §3): the boat at sea is back, Ready, with the
same cargo; boats idle at their docks sailed on leave (departedAt = leave
time) and are back too; coins, equipped items, inventory and chest pity are
unchanged; no "Корабли вернулись" window (away < 10 minutes).

Needs a Play in progress after tools/play/run_ftue.py (its driver keeps a
copy of the profile in shared.ppDriver).

usage: python3 tools/play/run_rejoin.py [--restart] [--shots DIR]
  --restart: a fresh Play first (the latest code)
"""
import json
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from mcp_session import Session  # noqa: E402

# The profile copy: from this Play's full sync (run_rejoin's listener) or,
# right after run_ftue, from its driver.
DATA = "((shared.ppRejoin and shared.ppRejoin.full and shared.ppRejoin.data) or (shared.ppDriver and shared.ppDriver.data) or nil)"

SNAPSHOT = """
local d = DATA
if not d then return "no data" end
local now = workspace:GetServerTimeNow()
local ships = {}
for id, ship in d.ships do
	local v = ship.voyage
	local planks = {}
	for slot, e in ship.equipped do table.insert(planks, slot .. "=" .. e.id .. ":" .. e.variant) end
	table.sort(planks)
	table.insert(ships, string.format("%s|%s|%s|%s", id,
		v and string.format("%.0f", v.departedAt) or "-",
		v and string.format("%.1f", v.duration) or "-",
		v and tostring(v.cargo) or "-") .. "|" .. table.concat(planks, ","))
end
table.sort(ships)
local inv = {}
for id, c in d.inventory do table.insert(inv, string.format("%s=%d/%d/%d", id, c.normal, c.gold, c.rainbow)) end
table.sort(inv)
return table.concat({ string.format("now=%.0f", now), "coins=" .. d.coins, "pity=" .. d.chestPity,
	"voyages=" .. d.stats.voyages, "ships=" .. table.concat(ships, ";"), "inv=" .. table.concat(inv, ",") }, "\\n")
"""

LISTEN = """
shared.ppRejoin = shared.ppRejoin or {}
local r = shared.ppRejoin
if r.connection then r.connection:Disconnect() end
r.data, r.full = nil, false
r.connection = game:GetService("ReplicatedStorage"):WaitForChild("Remotes"):WaitForChild("State_Sync").OnClientEvent:Connect(function(payload)
	if payload.full or r.data == nil then r.data = {} end
	if payload.full then r.full = true end
	for k, v in payload.changed do r.data[k] = v end
end)
-- The join's own full sync has passed by now: ask for another (Studio only).
game:GetService("ReplicatedStorage"):WaitForChild("DevRemotes"):WaitForChild("Dev_Resync"):FireServer()
return "listening"
"""

AFTER = SNAPSHOT.replace("DATA", "(shared.ppRejoin and shared.ppRejoin.full and shared.ppRejoin.data or nil)")
SNAPSHOT = SNAPSHOT.replace("DATA", DATA)

# Test actions before leaving (the intents a player sends): sell, unload
# the boats that are back, send boat 1 only -- boat 2 stays at its dock, so
# the send on leave is checked too.
PREP = """
local RS = game:GetService("ReplicatedStorage")
local Remotes = RS:WaitForChild("Remotes")
local config = require(RS.Shared.data.config)
local Ships = require(RS.Shared.logic.Ships)
local function data() return DATA end
-- Sell and unload until no boat that is back still has cargo on board.
for _ = 1, 8 do
	local d = data()
	for _, sea in config.seas do
		local e = d.warehouse[sea.resourceId]
		if e and e.units + e.goldUnits + e.rainbowUnits > 0 then Remotes.Warehouse_Sell:FireServer(sea.resourceId, "all") end
	end
	task.wait(1.2)
	local now, pending = workspace:GetServerTimeNow() - 0.25, false
	for id, ship in data().ships do
		if ship.voyage and Ships.state(ship, now) == "Ready" then Remotes.Voyage_Claim:FireServer(id); pending = true end
	end
	task.wait(1.2)
	if not pending then break end
end
if data().ships.ship_1.voyage == nil then Remotes.Voyage_Send:FireServer("ship_1") end
task.wait(1)
local ship2 = data().ships.ship_2
return "prepared; ship_2 " .. (ship2 and (ship2.voyage and "has a voyage" or "idle at its dock") or "missing")
"""

PREP = PREP.replace("DATA", DATA)

AWAY_WINDOW = """
local w = game:GetService("Players").LocalPlayer.PlayerGui.Windows:FindFirstChild("AwayWindow")
return w and tostring(w.Visible) or "missing"
"""


def parse(text):
    out = {}
    for line in text.splitlines():
        key, _, value = line.partition("=")
        out[key] = value
    return out


def ships(snapshot):
    rows = {}
    for row in snapshot["ships"].split(";"):
        sid, departed, duration, cargo, planks = row.split("|")
        rows[sid] = {"departed": departed, "duration": duration, "cargo": cargo, "planks": planks}
    return rows


def main():
    shots = sys.argv[sys.argv.index("--shots") + 1] if "--shots" in sys.argv else os.path.join(os.getcwd(), "play-shots")
    s = Session()
    results = []
    try:
        s.wait_studio()
        if "--restart" in sys.argv:
            s.stop_play()
            s.start_play()
        assert s.playing(), "no Play to rejoin"
        # A profile copy for this Play: the listener asks for a full sync.
        if s.client(SNAPSHOT) == "no data":
            print(s.client(LISTEN))
            for _ in range(40):
                if s.client(SNAPSHOT) != "no data":
                    break
                time.sleep(0.5)
        print(s.client(PREP))
        # Leave while a boat is at sea with at least 20 s to go.
        while True:
            before = parse(s.client(SNAPSHOT))
            now = float(before["now"])
            at_sea = [sid for sid, r in ships(before).items() if r["departed"] != "-" and float(r["departed"]) + float(r["duration"]) - now >= 20]
            if at_sea:
                break
            time.sleep(2)
        print("before:\n" + "\n".join(f"  {k}={v}" for k, v in before.items()))
        rows = ships(before)
        wait = max([float(r["departed"]) + float(r["duration"]) - now for r in rows.values() if r["departed"] != "-"]
                   + [float(r["duration"]) if r["duration"] != "-" else 0 for r in rows.values()] + [0])
        idle = [sid for sid, r in rows.items() if r["departed"] == "-"]
        print(f"at sea: {at_sea}; idle at docks: {idle}")
        s.stop_play()
        leave = time.time()
        # Idle boats sail on leave: wait for their whole voyage too (their
        # duration is at most the longest voyage of this sea).
        longest = max(float(r["duration"]) for r in rows.values() if r["duration"] != "-")
        wait = max(wait, longest) + 8
        print(f"away for {wait:.0f} s")
        time.sleep(wait)
        s.call("start_stop_play", {"is_start": True})
        # Listen as early as possible, to catch the join's full sync.
        for _ in range(240):
            try:
                print(s.client(LISTEN))
                break
            except RuntimeError:
                time.sleep(0.25)
        for _ in range(60):
            text = s.client(AFTER)
            if text != "no data":
                break
            time.sleep(0.5)
        if text == "no data":
            raise SystemExit("missed the join's full sync; rerun")
        after = parse(text)
        print("after:\n" + "\n".join(f"  {k}={v}" for k, v in after.items()))
        a_rows = ships(after)
        now_after = float(after["now"])

        def check(name, ok, detail=""):
            results.append((name, ok, detail))
            print(("PASS " if ok else "FAIL ") + name + (f" ({detail})" if detail else ""))

        for sid in at_sea:
            r, a = rows[sid], a_rows.get(sid, {})
            back = a.get("departed") == r["departed"] and float(a["departed"]) + float(a["duration"]) <= now_after
            check(f"{sid} at sea on leave is back with its cargo", back and a.get("cargo") == r["cargo"], f"cargo {r['cargo']} -> {a.get('cargo')}")
        for sid in idle:
            a = a_rows.get(sid, {})
            sailed = a.get("departed", "-") != "-" and abs(float(a["departed"]) - leave) <= 5
            check(f"{sid} idle at its dock sailed on leave", sailed, f"departed {a.get('departed')} vs leave {leave:.0f}")
        check("coins unchanged", after["coins"] == before["coins"], f"{before['coins']} -> {after['coins']}")
        check("equipped items unchanged", all(a_rows[sid]["planks"] == rows[sid]["planks"] for sid in rows), "")
        check("inventory unchanged", after["inv"] == before["inv"], "")
        check("no 'Корабли вернулись' window after a short absence", s.client(AWAY_WINDOW) != "true", "")
        print("capture:", s.capture(shots, "after-rejoin"))
        print("== console")
        print(s.call("get_console_output"))
    finally:
        s.close()
    failed = [r for r in results if not r[1]]
    print(f"{len(results) - len(failed)} passed, {len(failed)} failed")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
