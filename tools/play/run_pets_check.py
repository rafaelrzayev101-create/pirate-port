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
from mcp_session import Session, script  # noqa: E402

GUI = "LocalPlayer.PlayerGui"
PET = "pet_s3_rare"
CRAB = "pet_s5_mythic"


def main():
    with Session() as s:
        step = s.scenario(script("pets_check.lua"), pet=PET)

        s.restart(stop_settle=5, start_settle=11)
        print(step("start"))
        time.sleep(2)
        # Free the pet slots: a worn pet would keep «Надеть» off the new one.
        # Only the open slots: a closed one is a strike (wrong_slot).
        s.fire('local Pets = require(r.Shared.logic.Pets) local config = require(r.Shared.data.config) '
             'local sea = shared.ppPets.data.seaUnlocked '
             'for n = 1, Pets.slotCount(sea, config) do r.Remotes.Pet_Unequip:FireServer("pet_" .. n) task.wait(0.3) end')
        time.sleep(1.5)
        # One or two copies in the hold: three make a merge, and a ready
        # merge comes before «Надеть».
        count = int(step("count"))
        while count >= 3:
            s.fire(f'r.Remotes.Item_Merge:FireServer("{PET}", "normal")')
            time.sleep(1.5)
            count = int(step("count"))
        if count == 0:
            s.fire(f'r.DevRemotes.Dev_GrantItem:FireServer("{PET}", "normal")')
            time.sleep(1.5)
            count = 1
        print(f"copies in the hold: {count}")
        print("\n## «Инвентарь»'s header\n")
        s.click(f"{GUI}.Hud.Menu.Inventory")
        time.sleep(1.5)
        print(step("menu"))
        s.click(f"{GUI}.Windows.Inventory.Pets")
        time.sleep(1.5)
        print("\n## «Питомцы»\n")
        print(step("window"))
        s.click(f"{GUI}.Windows.Pets.Content.Hold_{PET}_normal.Equip")
        time.sleep(2)
        print("\n## Worn\n")
        print(step("worn"))
        # Two in the hold besides the worn one: the merge takes it as one.
        for _ in range(3 - count):
            s.fire(f'r.DevRemotes.Dev_GrantItem:FireServer("{PET}", "normal")')
            time.sleep(0.5)
        time.sleep(1)
        s.fire(f'r.Remotes.Item_Merge:FireServer("{PET}", "normal")')
        time.sleep(1.5)
        print("\n## Merged\n")
        print(step("merged"))
        s.click(f"{GUI}.Windows.Pets.Close")
        time.sleep(1)
        # The ceremony: without an open-speed pet, then with the crab.
        s.fire('r.DevRemotes.Dev_GrantCoins:FireServer(100000000000)')
        time.sleep(1)
        times = {}
        for label in ("without", "with"):
            if label == "with":
                s.fire(f'r.DevRemotes.Dev_GrantItem:FireServer("{CRAB}", "normal") task.wait(1) '
                     f'r.Remotes.Pet_Equip:FireServer("pet_2", "{CRAB}", "normal")')
                time.sleep(2)
            seconds, ok = step("time").strip().split("|")
            times[label] = seconds
            time.sleep(1)
            if ok != "none":
                # Players.<name>.PlayerGui... -> LocalPlayer.PlayerGui...
                s.click("LocalPlayer." + ok.split(".", 2)[2])
            time.sleep(1.5)
        print("\n## Ceremony\n")
        print("| Crab (open speed +100%) | Egg shown -> card shown, s |")
        print("| --- | --- |")
        for label, seconds in times.items():
            print(f"| {label} | {seconds} |")


if __name__ == "__main__":
    main()
