#!/usr/bin/env python3
"""Play check through Studio's MCP, stage 4 plan, part 10, L1: the look of
docs/STYLE.md (tools/play/look_check.lua on the client), on the Studio
profile:
  1. the sun's elevation within the sheet's range;
  2. Lighting, Atmosphere, Clouds, the water and the terrain's sand and
     grass equal the sheet's rows (Lighting's children are printed: the
     place's own effects change the look against a Rojo build);
  3. every visible part of the port's placeholders is a palette or an
     accent colour of the sheet (the boats and the foam aside);
  4. the foam is there along the shore and its transparency sways within
     the sheet's range;
  4b. rays down over the port (stage 4 plan, L1b): only the palette's
     parts and Terrain's Sand, Grass, Ground and Water in the sheet's
     colours; the land at the plots' height (y 0 +/- 0.5), the yards
     planks, the sand strip at the foam, Water under the foam;
  5. a gold and a rainbow copy in the hold: the gold name carries the
     gradient, the rainbow one turns, each 14 px or more; the hold is
     captured (the interface only: MCP gives no 3D world here, so the
     harbour's shot is the owner's);
  6. Studio's log: no errors.
Only DECISIONS' allowed tools.

usage: python3 tools/play/run_look_check.py
"""
import os
import re
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session, Checks, TOOLS, script, shots_dir  # noqa: E402

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
ITEM = "sail_s7_mythic"


def sheet():
    """docs/STYLE.md's rows: key -> "#RRGGBB" (upper case), a number, or (low, high)."""
    rows = {}
    for line in open(os.path.join(ROOT, "docs", "STYLE.md"), encoding="utf-8"):
        found = re.match(r"^\| `(\w+)` \| ([^|]+) \|", line)
        if not found:
            continue
        key, cell = found.groups()
        colour = re.search(r"`(#[0-9A-Fa-f]{6})`", cell)
        span = re.match(r"^(\d+)–(\d+)", cell)
        number = re.match(r"^([\d.]+)", cell)
        if colour:
            rows[key] = colour.group(1).upper()
        elif span:
            rows[key] = (float(span.group(1)), float(span.group(2)))
        elif number:
            rows[key] = float(number.group(1))
    return rows


def same(actual, expected):
    if isinstance(expected, str):
        return actual.upper() == expected
    try:
        return abs(float(actual) - expected) < 1e-3
    except ValueError:
        return False


def main():
    rows = sheet()
    with Session(on_exit="leave") as s:
        s.wait_studio(60)
        s.restart(start_settle=11)
        step = s.scenario(script("look_check.lua"), ITEM=ITEM, ALLOWED="")
        checks = Checks(live=True)

        # 1-2. The light, the sky, the water.
        values = dict(line.split("=", 1) for line in step("light").strip().splitlines() if "=" in line)
        low, high = rows["sunElevation"]
        elevation = float(values.get("sunElevation", "nan"))
        checks.check("the sun over the horizon", low <= elevation <= high, f"{elevation:.1f} degrees ({low:.0f}-{high:.0f})")
        keys = ["clockTime", "geographicLatitude", "brightness", "sunColor", "shadowColor", "ambient", "outdoorAmbient",
                "hazeDensity", "hazeOffset", "haze", "hazeGlare", "hazeColor", "hazeDecay", "cloudCover", "cloudDensity",
                "cloudColor", "waterColor", "waterTransparency", "waterReflectance", "waterWaveSize", "waterWaveSpeed",
                "sand", "grass", "ground"]
        wrong = [f"{key} {values.get(key)} (sheet {rows.get(key)})" for key in keys
                 if key not in values or not same(values[key], rows[key])]
        checks.check("light, sky, water and terrain as in the sheet", not wrong, "; ".join(wrong) or f"{len(keys)} values")
        checks.info("Lighting's children", values.get("children", "?"))

        # 3. The palette.
        palette = ["roof", "darkWood", "plank", "stone", "sand", "grass", "iron", "belt", "roller", "ember", "awning",
                   "stripe", "stripeDark"]
        allowed = ",".join(rows[key] for key in palette)
        colours = step("colors", ALLOWED=allowed).strip().splitlines()
        off = [line for line in colours if line.startswith("off ")]
        counts = [line for line in colours if not line.startswith("off ")]
        checks.check("the placeholders in the sheet's palette and accents", not off and counts,
                     "; ".join(off[:5]) or ", ".join(counts))

        # 4b. The ground seen from above.
        ground = step("ground", ALLOWED=allowed).strip().splitlines()
        head = ground[0] if ground else ""
        found = dict(item.split("=", 1) for item in head.removeprefix("counts ").replace(" ", ",").split(",") if "=" in item)
        issues = ground[1:]
        checks.check("from above: the palette, the sheet's terrain, the land at the plots' height", head.startswith("counts")
                     and not issues and int(found.get("sand", 0)) > 0 and int(found.get("foamWater", 0)) > 0
                     and int(found.get("plots", 0)) > 0, "; ".join(issues[:6]) or head)

        # 4. The foam.
        count, low_t, high_t, where = step("foam").strip().split("|", 3)
        checks.check("the foam along the shore, swaying", int(count) >= 1
                     and rows["foamTransparencyMin"] - 1e-3 <= float(low_t) < float(high_t)
                     <= rows["foamTransparencyMax"] + rows["foamOuterFade"] + 1e-3,
                     f"{count} parts at z/y {where}; transparency {low_t}-{high_t}")

        # 5. The gold and rainbow names in the hold.
        step("grant")
        time.sleep(1.5)
        s.click("LocalPlayer.PlayerGui.Hud.Menu.Inventory")
        time.sleep(1.5)
        names = step("names").strip().splitlines()
        gold = [line for line in names if "gradient=true" in line]
        rainbow = [line for line in names if "rainbow=true" in line]
        small = [line for line in names if int(line.rsplit("px=", 1)[1]) < 14] if names and names[0] != "closed" else names
        checks.check("the gold name in the gradient, the rainbow one turning, 14 px or more",
                     bool(gold) and bool(rainbow) and not small, " / ".join(names) or "no rows")
        step("scroll")
        time.sleep(0.5)
        shots = s.capture(shots_dir(), "look-hold")
        checks.info("the hold's capture", ", ".join(shots))
        s.click("LocalPlayer.PlayerGui.Hud.Menu.Inventory")

        # 6. The log of this Play.
        log = subprocess.run([sys.executable, os.path.join(TOOLS, "studio_log.py")], capture_output=True, text=True).stdout
        summary = re.search(r"== warnings: (\d+), errors: (\d+)", log)
        checks.check("Studio's log: no errors", summary is not None and summary.group(2) == "0",
                     summary.group(0) if summary else "no summary")
        checks.report()


if __name__ == "__main__":
    main()
