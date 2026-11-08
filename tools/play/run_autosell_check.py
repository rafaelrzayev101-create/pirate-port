#!/usr/bin/env python3
"""Play check through Studio's MCP: auto-sell (tools/play/autosell_check.lua)
on the Studio profile past 10:00 (after tools/play/run_ftue.py). Restarts
Play, opens "Инвентарь", presses the "commons" checkbox through
user_mouse_input (and checks its size and text), runs the opening check
while pressing "Отлично" on the egg cards, then rejoins (Stop, Play) and
checks that the checkbox stayed on. Only DECISIONS' allowed tools
(mcp_session.ALLOWED).

usage: python3 tools/play/run_autosell_check.py
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session  # noqa: E402

HERE = os.path.dirname(__file__)
TOGGLE = "LocalPlayer.PlayerGui.Windows.Inventory.Content.AutoSell_common"
WINDOW_OPEN = 'return tostring(game:GetService("Players").LocalPlayer.PlayerGui.Windows.Inventory.Visible)'
# The checkbox: its text, whether it fits at 14 px, its size.
TOGGLE_STATE = """
local toggle = game:GetService("Players").LocalPlayer.PlayerGui.Windows.Inventory.Content:FindFirstChild("AutoSell_common")
if toggle == nil then return "none|false|0x0" end
local clone = toggle:Clone()
clone.TextScaled = false
clone.TextSize = 14
clone.TextWrapped = true
clone.Parent = toggle.Parent
task.wait(0.1)
local fits = clone.TextFits
clone:Destroy()
return string.format("%s|%s|%.0fx%.0f", toggle.Text, tostring(fits), toggle.AbsoluteSize.X, toggle.AbsoluteSize.Y)
"""
# The saved setting, after a full sync.
SETTING = """
local RS = game:GetService("ReplicatedStorage")
local got = nil
local c = RS.Remotes.State_Sync.OnClientEvent:Connect(function(p)
\tif p.changed.settings then got = p.changed.settings end
end)
RS.DevRemotes.Dev_Resync:FireServer()
local t = os.clock()
while got == nil and os.clock() - t < 10 do task.wait(0.2) end
c:Disconnect()
return got and tostring(got.autoSell.common) or "no sync"
"""
CARD_OPEN = """
local w = game:GetService("Players").LocalPlayer.PlayerGui.Overlay:FindFirstChild("EggWindow")
local card = w and w:FindFirstChild("Card", true)
return tostring(w ~= nil and w.Visible and card ~= nil and card.Visible)
"""
POLL = 'local pp = shared.ppAuto; return (pp and pp.report) and "done" or (pp and pp.phase or "-")'


def restart(s):
    if s.playing():
        s.stop_play()
        # A Play started too soon after a stop once left Studio stuck.
        time.sleep(10)
    try:
        s.start_play()
    except Exception as error:  # Studio sometimes answers late after a long Play
        print("start_play failed once:", error)
        time.sleep(10)
        if not s.playing():
            s.start_play()
    time.sleep(8)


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

    try:
        s.wait_studio()
        restart(s)
        if s.client(WINDOW_OPEN).strip() != "true":
            click(s, "LocalPlayer.PlayerGui.Hud.Menu.Inventory")
            time.sleep(1.5)
        text, fits, size = s.client(TOGGLE_STATE).split("|")
        if text.endswith("вкл") and not text.endswith("выкл"):
            # Left on by an earlier run: off first, so the press below turns it on.
            click(s, TOGGLE)
            time.sleep(1.5)
            text, fits, size = s.client(TOGGLE_STATE).split("|")
        w, h = (float(v) for v in size.split("x"))
        u_text, u_fits, u_size = s.client(TOGGLE_STATE.replace("AutoSell_common", "AutoSell_uncommon")).split("|")
        uw, uh = (float(v) for v in u_size.split("x"))
        check("the uncommons checkbox", u_fits == "true" and uw >= 44 and uh >= 44,
              f"«{u_text}», fits at 14 px: {u_fits}, button {u_size}")
        check("the commons checkbox (off)", text.endswith("выкл") and fits == "true" and w >= 44 and h >= 44,
              f"«{text}», fits at 14 px: {fits}, button {size}")
        click(s, TOGGLE)
        time.sleep(1.5)
        text_on = s.client(TOGGLE_STATE).split("|")[0]
        setting = s.client(SETTING).strip()
        check("a press turns it on, the server saves it", text_on.endswith(": вкл") and setting == "true",
              f"«{text_on}», settings.autoSell.common = {setting}")
        # Close the window by its own button: the window covers the menu,
        # so a press on "Инвентарь" could land on the checkbox.
        click(s, "LocalPlayer.PlayerGui.Windows.Inventory.Close")
        time.sleep(1)
        check("closing the window leaves it on", s.client(SETTING).strip() == "true", "settings.autoSell.common after closing")

        with open(os.path.join(HERE, "autosell_check.lua"), encoding="utf-8") as f:
            print(s.client(f.read()))
        deadline = time.monotonic() + 8 * 60
        state = ""
        while time.monotonic() < deadline:
            time.sleep(1)
            if s.client(CARD_OPEN).strip() == "true":
                time.sleep(0.5)
                click(s, "LocalPlayer.PlayerGui.Overlay.EggWindow.Content.Card.Ok")
            state = s.client(POLL).strip()
            if state == "done":
                break
        print("state:", state)
        print(s.client("return shared.ppAuto.report"))

        restart(s)
        setting = s.client(SETTING).strip()
        check("after Stop/Play the checkbox is still on", setting == "true", f"settings.autoSell.common = {setting}")
        print()
        print("| Check | Detail | OK |")
        print("| --- | --- | --- |")
        print("\n".join(rows))
        print()
        print("PASS" if failures == 0 else f"FAIL ({failures})")
    finally:
        s.close()


if __name__ == "__main__":
    main()
