#!/usr/bin/env python3
"""Play check through Studio's MCP: the egg window on a profile past gate 2
(tools/play/egg_window.lua). Starts Play if Studio is in Edit, opens
"Яйца" by its menu button, reads the row, presses its "Открыть" as a player
would and checks the coins; stops Play again if it started it. Only
DECISIONS' allowed tools (mcp_session.ALLOWED).
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session  # noqa: E402

HERE = os.path.dirname(__file__)
ROW_OPEN = "LocalPlayer.PlayerGui.Windows.Eggs.Content.BasicEgg.Open"

AFTER = """
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local pp = shared.ppEgg
local coins = nil
local c = remotes:WaitForChild("State_Sync").OnClientEvent:Connect(function(payload)
\tif payload.full then coins = payload.changed.coins end
end)
ReplicatedStorage:WaitForChild("DevRemotes"):WaitForChild("Dev_Resync"):FireServer()
local deadline = os.clock() + 10
while coins == nil and os.clock() < deadline do task.wait(0.25) end
c:Disconnect()
local lines, failures = pp.lines, pp.failures
if pp.canBuy then
\tlocal ok = coins ~= nil and pp.before - coins == pp.price
\tif not ok then failures += 1 end
\ttable.insert(lines, string.format("| pressing «Открыть» takes exactly the price | %s -> %s (price %d) | %s |",
\t\ttostring(pp.before), tostring(coins), pp.price, ok and "PASS" or "FAIL"))
else
\ttable.insert(lines, string.format("| purchase | %d coins, below the price %d: not pressed | info |", pp.before, pp.price))
end
table.insert(lines, "")
table.insert(lines, "Failures: " .. failures)
return table.concat(lines, "\\n")
"""


def main():
    session = Session()
    started = False
    try:
        session.wait_studio()
        if not session.playing():
            session.start_play()
            started = True
        time.sleep(4)
        session.call("user_mouse_input", {"datamodel_type": "Client", "actions": [
            {"action": "moveTo", "instance_path": "LocalPlayer.PlayerGui.Hud.Menu.Eggs"},
            {"action": "mouseButtonClick", "mouse_button": "left"},
        ]})
        time.sleep(1.5)
        with open(os.path.join(HERE, "egg_window.lua"), encoding="utf-8") as f:
            first = session.client(f.read()).strip()
        if not first.startswith("ok"):
            print(first)  # FAIL before the purchase: press nothing
            return
        if first == "ok buy":
            session.call("user_mouse_input", {"datamodel_type": "Client", "actions": [
                {"action": "moveTo", "instance_path": ROW_OPEN},
                {"action": "mouseButtonClick", "mouse_button": "left"},
            ]})
            time.sleep(3)
        print(session.client(AFTER))
    finally:
        try:
            if started:
                session.stop_play()
        finally:
            session.close()


if __name__ == "__main__":
    main()
