#!/usr/bin/env python3
"""Play check through Studio's MCP, stage 4 plan, M1 (prices and trends
in the warehouse; tools/play/market_check.lua on the client), on the
Studio profile at sea 7 (its line: fur):
  1. ReplicatedStorage.Market: a price now and a minute ago for every
     shared resource, none for fish (an own market);
  2. Dev_MarketSale with garbage or a refused resource sells nothing;
  3. Dev_MarketSale(fur, 20000) from "another player": the price falls to
     base / (1 + 20000 / K), the line shows it with ▼ in Theme.priceDown;
  4. the profile's fish market is untouched by it;
  5. a minute later decay alone lifts the price past the 1% dead zone
     (S >= 0.25 K): ▲ in Theme.priceUp.
Fresh Play first (the server's market starts empty). Nothing in the
profile changes. Only DECISIONS' allowed tools.

usage: python3 tools/play/run_market_check.py
"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session, Checks, script  # noqa: E402

RESOURCE = "fur"
BASE = 15625
K = 50000
UNITS = 20000
DOWN = "214,72,60"   # Theme.priceDown = Theme.red
UP = "76,196,104"    # Theme.priceUp = Theme.green


def short_price(value):
    """NumberFormat.price for values of 1000 and more (fur's)."""
    for suffix, scale in (("M", 1e6), ("K", 1e3)):
        if value >= scale:
            magnitude = value / scale
            decimals = 0 if magnitude >= 100 else 1 if magnitude >= 10 else 2
            text = f"{int(magnitude * 10 ** decimals + 1e-9) / 10 ** decimals:.{decimals}f}"
            if "." in text:
                text = text.rstrip("0").rstrip(".")
            return text + suffix
    return str(int(value))


def main():
    with Session(on_exit="leave") as s:
        s.restart(start_settle=11)
        step = s.scenario(script("market_check.lua"), resource=RESOURCE, units=0)
        checks = Checks(live=True)

        verdict, detail = step("attrs").strip().split("|", 1)
        checks.check("ReplicatedStorage.Market: every shared resource priced, fish not", verdict == "ok", detail)

        step("start")
        time.sleep(3)
        fish_before = step("fish").strip()
        price0 = float(step("price").strip())
        text0, color0 = step("label").strip().split("|")
        checks.check("the fur line shows the empty market's price, no arrow",
                     abs(price0 - BASE) < 1e-6 and text0 == short_price(BASE),
                     f"attribute {price0}, label '{text0}' ({color0})")

        # 2. Garbage sells nothing.
        before = str(s.call("get_console_output")).count("[Dev] market sale")
        step("garbage")
        time.sleep(2)
        after = str(s.call("get_console_output")).count("[Dev] market sale")
        price1 = float(step("price").strip())
        checks.check("Dev_MarketSale with garbage or a refused resource: no sale", after == before and price1 > BASE * 0.99,
                     f"{after - before} sale line(s); fur {price1:.1f}")

        # 3. A sale from another player.
        step("sale", units=UNITS)
        time.sleep(2)
        price2 = float(step("price").strip())
        expected = BASE / (1 + UNITS / K)
        text2, color2 = step("label").strip().split("|")
        checks.check(f"{UNITS} fur sold by another player: the price falls", abs(price2 - expected) / expected < 0.01,
                     f"{price2:.1f}, expected about {expected:.1f}")
        checks.check("the line shows it with ▼ in Theme.priceDown", text2.endswith("▼") and color2 == DOWN,
                     f"'{text2}' ({color2})")

        # 4. Fish is an own market.
        step("start")
        time.sleep(3)
        fish_after = step("fish").strip()
        checks.check("the profile's fish market is untouched", fish_after == fish_before, f"{fish_before} -> {fish_after}")

        # 5. Decay alone lifts it past the dead zone a minute later.
        time.sleep(66)
        text3, color3 = step("label").strip().split("|")
        price3 = float(step("price").strip())
        checks.check("a minute later decay lifts it: ▲ in Theme.priceUp", text3.endswith("▲") and color3 == UP,
                     f"'{text3}' ({color3}), fur {price3:.1f} ({100 * (price3 / price2 - 1):+.2f}% in a minute)")
        checks.report()


if __name__ == "__main__":
    main()
