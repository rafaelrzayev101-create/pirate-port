#!/usr/bin/env python3
"""Play check through Studio's MCP: the rebuild into the sea's class
(tools/play/rebuild_check.lua), on the Studio profile past gate 3 with two
boats (after tools/play/run_ftue.py). Restarts Play so the client runs the
latest code, opens "Верфь" by its menu button, runs the check in the
background and waits for it, then rejoins (Stop, Play) and reads the class
and the dock model on the server. Only DECISIONS' allowed tools
(mcp_session.ALLOWED).

usage: python3 tools/play/run_rebuild_check.py [--minutes 16]
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session, script, arg  # noqa: E402


POLL = 'local pp = shared.ppRebuild; return (pp and pp.done) and "done" or (pp and pp.phase or "-")'
REPORT = """
local pp = shared.ppRebuild
local out = { "| Check | Detail | OK |", "| --- | --- | --- |" }
for _, row in pp.rows do table.insert(out, row) end
table.insert(out, "")
table.insert(out, "Failures: " .. pp.failures)
table.insert(out, "")
table.insert(out, "Log:")
for _, line in pp.log do table.insert(out, line) end
return table.concat(out, "\\n")
"""
AFTER_REJOIN = """
local plots = workspace:WaitForChild("Port"):WaitForChild("Plots")
local out = {}
for _, plot in plots:GetChildren() do
\tlocal boats = plot:FindFirstChild("Boats", true)
\tif boats and plot:GetAttribute("OwnerUserId") then
\t\tfor _, boat in boats:GetChildren() do
\t\t\tlocal masts, cannons = 0, 0
\t\t\tfor _, p in boat:GetDescendants() do
\t\t\t\tif p.Name == "Mast" then masts += 1 elseif p.Name == "Cannon" then cannons += 1 end
\t\t\tend
\t\t\ttable.insert(out, string.format("%s: Class %s, hull %.0f long, %d masts, %d cannons",
\t\t\t\tboat.Name, tostring(boat:GetAttribute("Class")), boat.PrimaryPart and boat.PrimaryPart.Size.Z or -1, masts, cannons))
\t\tend
\tend
end
table.sort(out)
return table.concat(out, "\\n")
"""


def main():
    minutes = float(arg("--minutes", "16"))
    with Session() as s:
        s.restart(stop_settle=10, start_settle=5, claim_away=False)
        s.click("LocalPlayer.PlayerGui.Hud.Menu.Shipyard")
        time.sleep(1.5)
        print(s.client(script("rebuild_check.lua")))
        deadline = time.monotonic() + minutes * 60
        state = ""
        while time.monotonic() < deadline:
            time.sleep(10)
            state = s.client(POLL).strip()
            if state == "done":
                break
        print("state:", state)
        print(s.client(REPORT))
        # Rejoin: the class and the dock model come back from the profile.
        s.stop_play()
        # Studio needs a moment after a long Play: a Play started too soon
        # once left it stuck on "Start play hasn't finished yet".
        time.sleep(10)
        s.start_play_retry()
        time.sleep(8)
        print("== after rejoin (server)")
        print(s.server(AFTER_REJOIN))


if __name__ == "__main__":
    main()
