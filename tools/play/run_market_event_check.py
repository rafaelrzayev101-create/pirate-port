#!/usr/bin/env python3
"""Play check through Studio's MCP, stage 4 plan, M2 (the market event;
tools/play/market_event_check.lua on the client), on the Studio profile
(sea 7 open):
  1. Dev_ForceServerEvent("market", "fur") -- sea 7, a long price: the
     folder's Event is fur with its 20 minutes; the banner ("Ярмарка:
     меха ×2 ...");
  2. the warehouse's fur line: a gold "×2" pill outside the panel's right
     edge, its text not under 14 px, over no other text or button; the
     price gold, its font as before the event; the boosts bar has the
     event's line with the time left;
  3. a sale of 100 fur pays at the shown price (the folder's x2) -- the
     coins within 1% of 100 x price x 2 x the sale multiplier;
  4. the event on banana, then the profile before 10:00 of play for 61 s:
     no pill, the price not gold and with no down arrow from the event
     (the server's prices and samples are without it), no line in the
     boosts bar; a sale at x1; no banner of a new event;
  5. Studio's log: no errors.
The profile is put past 10:00 first, its play seconds put back at the end.
Only DECISIONS' allowed tools.

usage: python3 tools/play/run_market_event_check.py
"""
import os
import re
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Checks, Session, parse, script  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.dirname(HERE)
PAST, QUIET, UNITS = 700, 300, 100
GOLD = "FFC83D"  # Theme.gold
NAMES = {"fur": "меха", "banana": "бананы"}  # Strings.resources


def fields(text):
    return parse(text.replace(" ", "\n"))


def lines_of(step, res):
    return dict(part.split("=", 1) for part in step("lines", res=res).split("|"))


def sale_ratio(s, step, res):
    """Sells UNITS of `res`; the coins against the expected at the shown price."""
    s.fire(f'r.DevRemotes.Dev_GrantStock:FireServer("{res}", {UNITS})')
    time.sleep(1.5)
    expect = fields(step("expect", res=res, units=UNITS))
    before = fields(step("state"))
    s.fire(f'r.Remotes.Warehouse_Sell:FireServer("{res}", {UNITS})')
    deadline = time.monotonic() + 5
    after = before
    while time.monotonic() < deadline and after["coinEvents"] == before["coinEvents"]:
        time.sleep(0.5)
        after = fields(step("state"))
    coins = float(after["lastCoins"]) if after["coinEvents"] != before["coinEvents"] else 0.0
    return coins / float(expect["expect"]), coins, expect


def main():
    checks = Checks(live=True)
    with Session(on_exit="leave") as s:
        s.restart()
        step = s.scenario(script("market_event_check.lua"))
        ready = fields(step("setup"))
        print(ready)
        play_before = int(ready["play"])
        s.fire(f"r.DevRemotes.Dev_SetPlaySeconds:FireServer({PAST})")
        s.at_exit(lambda: s.fire(f"r.DevRemotes.Dev_SetPlaySeconds:FireServer({play_before})"))
        time.sleep(1.5)
        for res in ("fur", "banana"):
            s.fire(f'r.DevRemotes.Dev_GrantStock:FireServer("{res}", {UNITS})')
        time.sleep(1.5)
        plain = lines_of(step, "fur")

        # 1. The event on fur and its banner.
        s.fire('r.DevRemotes.Dev_ForceServerEvent:FireServer("market", "fur")')
        time.sleep(2)
        market = fields(step("market", res="fur"))
        left = float(market["left"]) if market["left"] not in ("nil", "") else 0
        checks.check("the event on fur for 20 minutes", market["event"] == "fur" and 1150 <= left <= 1200, f"event={market['event']} left={market['left']}")
        toast = step("toast")
        checks.check("the banner", toast.startswith(f"Ярмарка: {NAMES['fur']} ×2") and toast.endswith("|true"), toast)

        # 2. The warehouse's line and the boosts bar.
        lines = lines_of(step, "fur")
        checks.check(
            "the price line: the x2 pill outside the panel, over nothing",
            lines["tag"] == "true" and lines["tagtext"] == "×2" and int(lines["tagpx"]) >= 14 and lines["overlap"] == "none",
            f"pill {lines['tagtext']} shown={lines['tag']}, {lines['tagpx']} px, overlaps: {lines['overlap']}",
        )
        checks.check(
            "the price: gold, its font as before the event",
            lines["color"] == GOLD and lines["px"] == plain["px"],
            f"{lines['price']} ({lines['color']}), {lines['px']} px against {plain['px']} before",
        )
        checks.check("the boosts bar: the event with the time left", re.search(rf"Ярмарка: {NAMES['fur']} ×2 · \d+:\d\d", lines["boosts"]) is not None, lines["boosts"])

        # 3. A sale at x2.
        ratio, coins, expect = sale_ratio(s, step, "fur")
        checks.check("a sale pays at the shown price (x2)", abs(ratio - 1) <= 0.01, f"{coins:.0f} coins against {expect['expect']} (price {expect['price']}, x{expect['mult']}): {ratio:.4f}")

        # 4. The event on banana; the profile before 10:00 for over a minute.
        s.fire('r.DevRemotes.Dev_ForceServerEvent:FireServer("market", "banana")')
        time.sleep(1)
        s.fire(f"r.DevRemotes.Dev_SetPlaySeconds:FireServer({QUIET})")
        time.sleep(62)
        lines = lines_of(step, "banana")
        checks.check(
            "before 10:00, a minute into the event: no pill, no gold, no down arrow",
            lines["tag"] == "false" and lines["color"] != GOLD and "▼" not in lines["price"] and "Ярмарка" not in lines["boosts"],
            f"{lines['price']} ({lines['color']}) pill={lines['tag']}; boosts: {lines['boosts']}",
        )
        ratio, coins, expect = sale_ratio(s, step, "banana")
        checks.check("before 10:00: a sale at x1", abs(ratio - 1) <= 0.01, f"{coins:.0f} coins against {expect['expect']} at price {expect['price']}: {ratio:.4f}")
        before_toast = step("toast")
        s.fire('r.DevRemotes.Dev_ForceServerEvent:FireServer("market", "banana")')
        time.sleep(2)
        after_toast = step("toast")
        checks.check("before 10:00: no banner of a new event", not (after_toast.startswith("Ярмарка") and after_toast.endswith("|true") and after_toast != before_toast), after_toast)
        s.fire(f"r.DevRemotes.Dev_SetPlaySeconds:FireServer({play_before})")
        time.sleep(1)

    log = subprocess.run([sys.executable, os.path.join(TOOLS, "studio_log.py")], capture_output=True, text=True).stdout
    errors = re.search(r"errors: (\d+)", log)
    checks.check("Studio's log: no errors", errors is not None and errors.group(1) == "0", (log.strip().splitlines() or ["?"])[-1])
    checks.report()


if __name__ == "__main__":
    main()
