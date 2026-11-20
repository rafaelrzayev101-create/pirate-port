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
  5. a normal, a gold and a rainbow copy of the longest-named item in the
     hold (stage 4 plan, V2): no variant words; the gold name carries the
     gradient and a gold mark, the rainbow one turns and has a turning
     mark, the normal one none; the three names the same size, 14 px or
     more, the title as wide as before V2; a secret item's gold and rainbow
     copies differ by their marks; the hold is captured (the interface
     only: MCP gives no 3D world here, so the harbour's shot is the
     owner's);
  6. Studio's log: no errors.
Only DECISIONS' allowed tools.

usage: python3 tools/play/run_look_check.py [--phone]
  --phone: only step 5, in Studio's 667 x 375 device emulator, which the
           owner switches on (MCP can't); the viewport is printed.
"""
import os
import re
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
from mcp_session import Session, Checks, TOOLS, flag, script, shots_dir  # noqa: E402

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
# The longest item name (37 letters) and a secret item (stage 4 plan, V2).
ITEM = "plank_s4_legendary"
SECRET = "crew_sailor_s4_secret"
# Before V2, on the 1272 x 757 window: the hold's title 338 px wide, the
# normal copy's name of ITEM 22 px (the worded gold and rainbow ones 15).
BASE_VIEW, BASE_WIDTH, BASE_PX = "1272x757", 338, 22
WORDS = ("версия", "золот", "радуж")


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


def names_check(s, step, checks):
    """Step 5: the variants' names and marks in the hold, then its capture."""
    step("grant")
    time.sleep(1.5)
    s.click("LocalPlayer.PlayerGui.Hud.Menu.Inventory")
    time.sleep(1.5)
    lines = step("names").strip().splitlines()
    view = lines[0].removeprefix("view ") if lines and lines[0].startswith("view ") else "?"
    checks.info("the viewport", view)
    rows = []
    for line in lines[1:]:
        if line.count("|") < 2:
            continue
        item, text, *fields = line.split("|")
        row = dict(field.split("=", 1) for field in fields)
        row.update(item=item, text=text)
        rows.append(row)
    item_rows = [row for row in rows if row["item"] == ITEM]
    secret_rows = [row for row in rows if row["item"] == SECRET]
    by_mark = {row["mark"]: row for row in item_rows}
    worded = [row["text"] for row in rows if any(word in row["text"] for word in WORDS)]
    sizes = sorted({int(row["px"]) for row in item_rows})
    widths = sorted({int(row["w"]) for row in item_rows})
    looks = (set(by_mark) == {"none", "gold", "rainbow"}
             and by_mark["none"]["gradient"] == "false" and by_mark["none"]["rainbow"] == "false"
             and by_mark["gold"]["gradient"] == "true" and by_mark["rainbow"]["rainbow"] == "true")
    checks.check("variant marks instead of words: gold gradient and mark, rainbow turning and mark, none on a normal copy",
                 looks and not worded and len(item_rows) == 3,
                 " / ".join(f"{row['text']} mark={row['mark']}" for row in item_rows) + (f"; words: {worded}" if worded else ""))
    same = len(sizes) == 1 and sizes[0] >= 14
    detail = f"{sizes} px, title {widths} px wide"
    if view == BASE_VIEW:
        same = same and widths == [BASE_WIDTH]
        detail += f" (before V2: {BASE_WIDTH} px wide, the normal name {BASE_PX} px, the worded ones 15)"
    checks.check("the three names one size, 14 px or more, the title as wide as before V2", same, detail)
    secret_marks = sorted(row["mark"] for row in secret_rows)
    checks.check("a secret item's gold and rainbow copies differ by the mark", secret_marks == ["gold", "rainbow"],
                 " / ".join(f"{row['text']} mark={row['mark']} rainbow={row['rainbow']}" for row in secret_rows) or "no rows")
    step("scroll")
    time.sleep(0.5)
    shots = s.capture(shots_dir(), "look-hold")
    checks.info("the hold's capture", ", ".join(shots))
    # The pets (from the hold's header) and the book: no variant words left.
    s.click("LocalPlayer.PlayerGui.Windows.Inventory.Pets")
    time.sleep(1.5)
    pets = step("windows", WINDOW="Pets").strip()
    s.click("LocalPlayer.PlayerGui.Windows.Pets.Close")
    time.sleep(1)
    s.click("LocalPlayer.PlayerGui.Hud.Menu.Catalog")
    time.sleep(1.5)
    book = step("windows", WINDOW="Catalog").strip()
    checks.info("the book's capture", ", ".join(s.capture(shots_dir(), "look-book")))
    s.click("LocalPlayer.PlayerGui.Windows.Catalog.Close")
    checks.check("the pets and the book: no variant words, marks where painted",
                 pets.startswith("rows=") and book.startswith("rows=") and pets.endswith("words=")
                 and book.endswith("words="), f"pets {pets}; book {book}")
    # The egg card's centred title, reused: gold, then normal.
    gold_line, normal_line = (step("reuse").strip().splitlines() + ["", ""])[:2]
    found = re.search(r"markRight=([\d.]+) textLeft=([\d.]+) markLeft=([\d.]+) cardLeft=([\d.]+)", gold_line)
    checks.check("the egg card's centred title, the longest name: the mark just before the text and on the card; "
                 "gold then normal leaves neither",
                 "mark=true gradient=true" in gold_line and found is not None
                 and 0 <= float(found.group(2)) - float(found.group(1)) <= 12
                 and float(found.group(3)) >= float(found.group(4))
                 and normal_line == "normal: mark=false gradient=false", f"{gold_line}; {normal_line}")


def main():
    rows = sheet()
    with Session(on_exit="leave") as s:
        s.wait_studio(60)
        if flag("--phone"):
            s.ensure_play(settle=4)
            step = s.scenario(script("look_check.lua"), ITEM=ITEM, SECRET=SECRET, ALLOWED="")
            checks = Checks(live=True)
            names_check(s, step, checks)
            checks.report()
            return
        s.restart(start_settle=11)
        step = s.scenario(script("look_check.lua"), ITEM=ITEM, SECRET=SECRET, ALLOWED="")
        checks = Checks(live=True)

        # 1-2. The light, the sky, the water.
        values = dict(line.split("=", 1) for line in step("light").strip().splitlines() if "=" in line)
        low, high = rows["sunElevation"]
        elevation = float(values.get("sunElevation", "nan"))
        checks.check("the sun over the horizon", low <= elevation <= high, f"{elevation:.1f} degrees ({low:.0f}-{high:.0f})")
        # The engine's water and terrain colours are the calibration's
        # (owner's answer 32; stage 4 plan, L2): the sheet's are the targets
        # on the snapshot (tools/build/palette.py).
        engine = {"waterColor": "engineWater", "sand": "engineSand", "grass": "engineGrass", "ground": "engineGrass"}
        keys = ["clockTime", "geographicLatitude", "brightness", "sunColor", "shadowColor", "ambient", "outdoorAmbient",
                "environmentDiffuseScale", "environmentSpecularScale", "exposureCompensation",
                "hazeDensity", "hazeOffset", "haze", "hazeGlare", "hazeColor", "hazeDecay", "cloudCover", "cloudDensity",
                "cloudColor", "sunAngularSize", "waterColor", "waterTransparency", "waterReflectance", "waterWaveSize",
                "waterWaveSpeed", "sand", "grass", "ground"]
        wrong = [f"{key} {values.get(key)} (sheet {rows.get(engine.get(key, key))})" for key in keys
                 if key not in values or not same(values[key], rows[engine.get(key, key)])]
        checks.check("light, sky, water and terrain as in the sheet", not wrong, "; ".join(wrong) or f"{len(keys)} values")
        checks.check("the place's post effects off, a Sky", values.get("effectsOn") == "none" and "Sky" in values.get("children", ""),
                     f"on: {values.get('effectsOn')}; children: {values.get('children', '?')}")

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

        # 5. The variants' names and marks in the hold.
        names_check(s, step, checks)

        # 6. The log of this Play.
        log = subprocess.run([sys.executable, os.path.join(TOOLS, "studio_log.py")], capture_output=True, text=True).stdout
        summary = re.search(r"== warnings: (\d+), errors: (\d+)", log)
        checks.check("Studio's log: no errors", summary is not None and summary.group(2) == "0",
                     summary.group(0) if summary else "no summary")
        checks.report()


if __name__ == "__main__":
    main()
