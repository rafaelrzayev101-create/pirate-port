#!/usr/bin/env python3
"""Play check through Studio's MCP, stage 3 commit 5.3: pets on the Studio
profile (sea 3 or later). Restarts Play and, on the client
(tools/play/pets_check.lua): notes the menu, gives three copies of a pet
of sea 3 through the Studio-only Dev remote, opens «Инвентарь» and «Питомцы» by
the button in its header (commit G), presses «Надеть»,
checks the worn pet and its model, merges the worn pet's tier (Item_Merge,
as the merge window sends it) and checks it stays worn in gold with the
toast; then times an egg's ceremony without and with a mythic crab (open
speed +100%: the wobble and crack twice as short). Only DECISIONS' allowed
tools (mcp_session.ALLOWED).

usage: python3 tools/play/run_pets_check.py
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session  # noqa: E402

HERE = os.path.dirname(__file__)
GUI = "LocalPlayer.PlayerGui"
PET = "pet_s3_rare"
CRAB = "pet_s5_mythic"
AWAY_OPEN = """
local away = game:GetService("Players").LocalPlayer.PlayerGui.Windows:FindFirstChild("AwayWindow")
return tostring(away ~= nil and away.Visible)
"""


def click(s, path):
    s.call("user_mouse_input", {"datamodel_type": "Client", "actions": [
        {"action": "moveTo", "instance_path": path},
        {"action": "mouseButtonClick", "mouse_button": "left"},
    ]})


def main():
    s = Session()
    with open(os.path.join(HERE, "pets_check.lua"), encoding="utf-8") as f:
        source = f.read()

    def step(name, pet=PET):
        return s.client(source.replace("%STEP%", name).replace("%PET%", pet))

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
            click(s, f"{GUI}.Windows.AwayWindow.Content.ClaimAll")
            time.sleep(2)
        print(step("start"))
        time.sleep(2)
        # Free the pet slots: a worn pet would keep «Надеть» off the new one.
        # Only the open slots: a closed one is a strike (wrong_slot).
        fire('local Pets = require(r.Shared.logic.Pets) local config = require(r.Shared.data.config) '
             'local sea = shared.ppPets.data.seaUnlocked '
             'for n = 1, Pets.slotCount(sea, config) do r.Remotes.Pet_Unequip:FireServer("pet_" .. n) task.wait(0.3) end')
        time.sleep(1.5)
        # One or two copies in the hold: three make a merge, and a ready
        # merge comes before «Надеть».
        count = int(step("count"))
        while count >= 3:
            fire(f'r.Remotes.Item_Merge:FireServer("{PET}", "normal")')
            time.sleep(1.5)
            count = int(step("count"))
        if count == 0:
            fire(f'r.DevRemotes.Dev_GrantItem:FireServer("{PET}", "normal")')
            time.sleep(1.5)
            count = 1
        print(f"copies in the hold: {count}")
        print("\n## «Инвентарь»'s header\n")
        click(s, f"{GUI}.Hud.Menu.Inventory")
        time.sleep(1.5)
        print(step("menu"))
        click(s, f"{GUI}.Windows.Inventory.Pets")
        time.sleep(1.5)
        print("\n## «Питомцы»\n")
        print(step("window"))
        click(s, f"{GUI}.Windows.Pets.Content.Hold_{PET}_normal.Equip")
        time.sleep(2)
        print("\n## Worn\n")
        print(step("worn"))
        # Two in the hold besides the worn one: the merge takes it as one.
        for _ in range(3 - count):
            fire(f'r.DevRemotes.Dev_GrantItem:FireServer("{PET}", "normal")')
            time.sleep(0.5)
        time.sleep(1)
        fire(f'r.Remotes.Item_Merge:FireServer("{PET}", "normal")')
        time.sleep(1.5)
        print("\n## Merged\n")
        print(step("merged"))
        click(s, f"{GUI}.Windows.Pets.Close")
        time.sleep(1)
        # The ceremony: without an open-speed pet, then with the crab.
        fire('r.DevRemotes.Dev_GrantCoins:FireServer(100000000000)')
        time.sleep(1)
        times = {}
        for label in ("without", "with"):
            if label == "with":
                fire(f'r.DevRemotes.Dev_GrantItem:FireServer("{CRAB}", "normal") task.wait(1) '
                     f'r.Remotes.Pet_Equip:FireServer("pet_2", "{CRAB}", "normal")')
                time.sleep(2)
            seconds, ok = step("time").strip().split("|")
            times[label] = seconds
            time.sleep(1)
            if ok != "none":
                # Players.<name>.PlayerGui... -> LocalPlayer.PlayerGui...
                click(s, "LocalPlayer." + ok.split(".", 2)[2])
            time.sleep(1.5)
        print("\n## Ceremony\n")
        print("| Crab (open speed +100%) | Egg shown -> card shown, s |")
        print("| --- | --- |")
        for label, seconds in times.items():
            print(f"| {label} | {seconds} |")
    finally:
        try:
            s.stop_play()
        finally:
            s.close()


if __name__ == "__main__":
    main()
