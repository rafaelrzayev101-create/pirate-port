#!/usr/bin/env python3
"""Play check through Studio's MCP, stage 3 commit 5.6b: the common engine
of sea 7 at the shipyard, on the Studio profile at sea 7 with ship 1 a
ship of the line (after tools/play/run_autosend_check.py). Restarts Play,
keeps the synced profile with tools/play/autosend_check.lua, waits until
ship 1 is back, takes its engine off at the dock (an empty engine slot),
opens «Верфь», checks the engine's row (its texts at 14 px or more, the
button 44 x 44 or more, «куплено N из M»), presses «Купить» through
user_mouse_input and checks the slot, the counter, the coins and the row
afterwards. Only DECISIONS' allowed tools (mcp_session.ALLOWED).

usage: python3 tools/play/run_shipyard_engine_check.py
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session  # noqa: E402

HERE = os.path.dirname(__file__)
ROW = "LocalPlayer.PlayerGui.Windows.Shipyard.Content.Engine"
AWAY_OPEN = """
local away = game:GetService("Players").LocalPlayer.PlayerGui.Windows:FindFirstChild("AwayWindow")
return tostring(away ~= nil and away.Visible)
"""
STATE = """
local pp = shared.ppAuto
local d = pp.data
local Ships = require(game:GetService("ReplicatedStorage").Shared.logic.Ships)
local Slots = require(game:GetService("ReplicatedStorage").Shared.logic.Slots)
local config = require(game:GetService("ReplicatedStorage").Shared.data.config)
local ship = d.ships.ship_1
local now = workspace:GetServerTimeNow() - 0.25
local worn = ship.equipped.engine_1
return string.format("%s|%s|%d|%d|%d|%s", Ships.state(ship, now), worn and worn.id or "empty",
\td.shipyard.enginesBought or 0, Slots.fleetCount(d, "engine", config), d.coins, table.concat(pp.refused, ","))
"""
ROW_TEXT = """
local TextService = game:GetService("TextService")
local content = game:GetService("Players").LocalPlayer.PlayerGui.Windows.Shipyard.Content
local row = content:FindFirstChild("Engine")
if row == nil then return "none" end
local top = row.AbsolutePosition.Y - content.AbsolutePosition.Y + content.CanvasPosition.Y
content.CanvasPosition = Vector2.new(0, math.max(0, top - 4))
task.wait(0.3)
local parts, smallest = {}, math.huge
for _, label in row:GetDescendants() do
\tif (label:IsA("TextLabel") or label:IsA("TextButton")) and label.Text ~= "" then
\t\tlocal w, h = label.AbsoluteSize.X, label.AbsoluteSize.Y
\t\tlocal size = label.TextSize
\t\tif label.TextScaled then
\t\t\tlocal limit = label:FindFirstChildOfClass("UITextSizeConstraint")
\t\t\tsize = 1
\t\t\tfor s = (limit and limit.MaxTextSize or 100), 1, -1 do
\t\t\t\tlocal b = TextService:GetTextSize(label.Text, s, label.Font, Vector2.new(w, 1e5))
\t\t\t\tif b.Y <= h + 0.5 and b.X <= w + 0.5 then size = s break end
\t\t\tend
\t\tend
\t\tsmallest = math.min(smallest, size)
\t\ttable.insert(parts, string.format("%s «%s» %d px", label.Name, label.Text, size))
\tend
end
local buy = row:FindFirstChild("Buy", true)
local bw, bh = 0, 0
if buy then bw, bh = buy.AbsoluteSize.X, buy.AbsoluteSize.Y end
-- The card's button is gold when it can be bought (ShipyardShop.card).
local player = game:GetService("Players").LocalPlayer
local Theme = require(player:WaitForChild("PlayerScripts"):FindFirstChild("Theme", true))
local enabled = buy ~= nil and buy.BackgroundColor3 == Theme.gold
return string.format("%d|%dx%d|%s|%s", smallest, bw, bh, tostring(enabled), table.concat(parts, "; "))
"""


def click(s, path):
    s.call("user_mouse_input", {"datamodel_type": "Client", "actions": [
        {"action": "moveTo", "instance_path": path},
        {"action": "mouseButtonClick", "mouse_button": "left"},
    ]})


def main():
    s = Session()
    rows, failures = [], 0

    def check(label, ok, detail):
        nonlocal failures
        if not ok:
            failures += 1
        rows.append(f"| {label} | {detail} | {'PASS' if ok else 'FAIL'} |")

    def state():
        return s.client(STATE).strip().split("|")

    try:
        s.wait_studio()
        if s.playing():
            s.stop_play()
            time.sleep(10)
        s.start_play()
        time.sleep(11)
        for _ in range(5):
            if s.client(AWAY_OPEN).strip() != "true":
                break
            click(s, "LocalPlayer.PlayerGui.Windows.AwayWindow.Content.ClaimAll")
            time.sleep(2)
        with open(os.path.join(HERE, "autosend_check.lua"), encoding="utf-8") as f:
            print(s.client(f.read()))
        time.sleep(2)
        deadline = time.monotonic() + 10 * 60
        while time.monotonic() < deadline and state()[0] == "AtSea":
            time.sleep(3)
        if state()[1] != "empty":
            s.client('game:GetService("ReplicatedStorage").Remotes.Ship_Unequip:FireServer("ship_1", "engine_1") '
                     'return "off"')
            time.sleep(1.5)
        ship_state, worn, bought, slots, coins, _ = state()
        click(s, "LocalPlayer.PlayerGui.Hud.Menu.Shipyard")
        time.sleep(1.5)
        smallest, button, active, texts = s.client(ROW_TEXT).strip().split("|", 3)
        bw, bh = (int(v) for v in button.split("x"))
        check("the engine's row in «Верфь»: an empty engine slot, «куплено N из M»",
              worn == "empty" and f"куплено {bought} из {slots}" in texts and active == "true",
              f"ship 1 {ship_state}, engine slot {worn}; {texts}")
        check("its texts at 14 px or more, the button 44 x 44 or more", int(smallest) >= 14 and bw >= 44 and bh >= 44,
              f"smallest {smallest} px, button {button}")
        click(s, f"{ROW}.Buy")
        time.sleep(2.5)
        _, worn2, bought2, slots2, coins2, refused = state()
        price = int(coins) - int(coins2)
        check("«Купить»: the engine in ship 1's engine slot, counted, paid once",
              worn2 == "engine_s7_common" and int(bought2) == int(bought) + 1 and price == 1735938,
              f"slot {worn} -> {worn2}; bought {bought} -> {bought2} of {slots2}; paid {price}; "
              f"refusals: {refused or 'none'}")
        _, _, active2, texts2 = s.client(ROW_TEXT).strip().split("|", 3)
        full = int(bought2) >= int(slots2)
        check("the row after: «куплено N+1 из M», off at the limit", f"куплено {bought2} из {slots2}" in texts2
              and (active2 == "false") == full, f"{texts2}; button active {active2}")
        click(s, "LocalPlayer.PlayerGui.Hud.Menu.Shipyard")
        print("| Check | Detail | OK |")
        print("| --- | --- | --- |")
        print("\n".join(rows))
        print()
        print("PASS" if failures == 0 else f"FAIL ({failures})")
    finally:
        s.close()


if __name__ == "__main__":
    main()
