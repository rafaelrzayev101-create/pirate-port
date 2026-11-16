#!/usr/bin/env python3
"""Runs the first-minutes pass in Studio through its built-in MCP: from the
Studio profile reset to gate 3 and one voyage sent after 10:00 of play.

The driver (tools/play/ftue_driver.lua) plays on the client; this script
presses "Отлично" on egg cards (a player would), takes screen captures of
egg and chest cards and every 90 s, and prints the driver's log and
Studio's console at the end.

usage: python3 tools/play/run_ftue.py [--minutes 14] [--restart] [--shots DIR]
  --restart: Stop and Play first, so the client runs the latest code.
"""
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from mcp_session import Session, script, arg, flag, shots_dir  # noqa: E402

PROBE = """
local gui = game:GetService("Players").LocalPlayer.PlayerGui
local overlay = gui:FindFirstChild("Overlay")
local card = overlay and overlay:FindFirstChild("Card", true)
local chest = overlay and overlay:FindFirstChild("ChestReveal", true)
local pp = shared.ppDriver
local play = pp and pp.data and pp.data.stats and pp.data.stats.playSeconds or 0
return table.concat({
	(card ~= nil and card.Visible and overlay.EggWindow.Visible) and "card" or "-",
	(chest ~= nil and chest.Visible) and "chest" or "-",
	(pp ~= nil and pp.done) and "done" or "-",
	tostring(play),
}, " ")
"""


def main():
    minutes = float(arg("--minutes", "14"))
    shots = shots_dir()
    with Session(on_exit="leave") as s:
        s.wait_studio()
        if flag("--restart"):
            s.stop_play()
            # A Play started too soon after a stop once left Studio stuck.
            time.sleep(10)
            s.start_play()
            print("Play restarted")
            time.sleep(6)
        print(s.client(script("ftue_driver.lua")))
        deadline = time.monotonic() + minutes * 60
        last_shot, chest_shot = 0.0, False
        while time.monotonic() < deadline:
            time.sleep(2)
            if not s.playing():
                print("Play was stopped from Studio; the pass ends here")
                break
            card, chest, done, play = s.client(PROBE).split()
            if chest == "chest" and not chest_shot:
                print("capture:", s.capture(shots, f"chest-play{play}"))
            chest_shot = chest == "chest"
            if card == "card":
                print("capture:", s.capture(shots, f"eggcard-play{play}"))
                s.press_egg_ok()
                print(f"pressed Отлично on an egg card at play {play}")
            if time.monotonic() - last_shot >= 90:
                print("capture:", s.capture(shots, f"play{play}"))
                last_shot = time.monotonic()
            if done == "done":
                break
        if s.playing():
            print("== driver log")
            print(s.client('return table.concat(shared.ppDriver.log, "\\n")'))
        print("== console")
        print(s.call("get_console_output"))


if __name__ == "__main__":
    main()
