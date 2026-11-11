#!/usr/bin/env python3
"""Play check through Studio's MCP, stage 3 commit H (review): the book's
figurehead on the Studio profile at sea 7 (after run_catalog_rewards_check.py:
sea 2's figurehead worn). On the client: each ship's Figurehead, built
with its model, touches neither Bow nor Hull, stands at the bow's tip;
then ship 1 is sent out and sea 4's section is filled to 100%
(Dev_GrantItem) in the session -- the figurehead of sea 4 shows on the
live models -- and its offset from the Hull on this client is the one it
was built with (on the Studio profile the voyage is a second or two, so
the ship is usually back by then); the title fits.
Only DECISIONS' allowed tools.

usage: python3 tools/play/run_figurehead_check.py
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session  # noqa: E402

HERE = os.path.dirname(__file__)
GUI = "LocalPlayer.PlayerGui"
AWAY_OPEN = """
local away = game:GetService("Players").LocalPlayer.PlayerGui.Windows:FindFirstChild("AwayWindow")
return tostring(away ~= nil and away.Visible)
"""
SHIP1 = """
local Ships = require(game:GetService("ReplicatedStorage").Shared.logic.Ships)
local d = shared.ppRewards.data
return Ships.state(d.ships.ship_1, workspace:GetServerTimeNow() - 0.25)
"""


def main():
    s = Session()
    with open(os.path.join(HERE, "catalog_rewards_check.lua"), encoding="utf-8") as f:
        source = f.read()

    def step(name, sea=1, count=0, variants="normal"):
        return s.client(source.replace("%STEP%", name).replace("%SEA%", str(sea)).replace("%SINCE%", "0")
                        .replace("%COUNT%", str(count)).replace("%VARIANTS%", variants))

    def fire(code):
        return s.client(f'local r = game:GetService("ReplicatedStorage") {code} return "ok"')

    try:
        s.wait_studio()
        if s.playing():
            s.stop_play()
            time.sleep(5)
        s.start_play()
        time.sleep(11)
        for _ in range(5):
            if s.client(AWAY_OPEN).strip() != "true":
                break
            s.call("user_mouse_input", {"datamodel_type": "Client", "actions": [
                {"action": "moveTo", "instance_path": f"{GUI}.Windows.AwayWindow.Content.ClaimAll"},
                {"action": "mouseButtonClick", "mouse_button": "left"}]})
            time.sleep(2)
        step("start")
        time.sleep(2)
        print("## At the docks\n")
        print(step("geometry"))
        # Ship 1 to sea, then sea 4 to 100% while it sails.
        for _ in range(40):
            state = s.client(SHIP1).strip()
            if state == "AtSea":
                break
            if state == "Ready":
                fire('r.Remotes.Voyage_Claim:FireServer("ship_1")')
            elif state == "Idle":
                fire('r.Remotes.Voyage_Send:FireServer("ship_1")')
            time.sleep(3)
        time.sleep(4)
        _, total, listed = step("rows", sea=4, count=1000, variants="normal gold rainbow").strip().split("|")
        ids = [x for x in listed.split(",") if x]
        for start in range(0, len(ids), 40):
            chunk = ids[start:start + 40]
            fire(" ".join(f'r.DevRemotes.Dev_GrantItem:FireServer("{x.split(".")[0]}", "{x.split(".")[1]}") task.wait(0.03)' for x in chunk))
        time.sleep(5)
        print(f"\n## Sea 4 to 100% while ship 1 sails ({len(ids)} rows given, ship 1 {s.client(SHIP1).strip()})\n")
        print(step("state").strip().split("|")[3])
        print(step("geometry"))
    finally:
        try:
            s.stop_play()
        finally:
            s.close()


if __name__ == "__main__":
    main()
