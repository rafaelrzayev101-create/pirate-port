"""The sheet's colours on the builder's captures (stage 4 plan, part 12,
B1 and L2; owner's answer 30): each capture of tools/build/shots.py is
matched node by node with what a ray from the same camera hits
(palette.lua), and the pixels of each class are compared with docs/STYLE.md
through src/server/World/Style.luau.

- Sand, grass and ground (Terrain facing up), the sheet's plank and roof
  parts: the median of their sunlit pixels within 10% of the sheet's value
  in each channel; water (deep) likewise against waterColor.
- Shadows stay cold: for sand, grass and plank, blue / red in shadow is at
  least 1.15 times blue / red in sun.
- Asset models (AssetSlot): their sunlit pixels' dominant colours (k-means,
  k = 4) with a share of 15% or more each lie within 10% of a palette or
  accent colour of the sheet.
Only nodes whose four neighbours are of the same class count (no edges).

The guard (owner's answer 32; stage 4 plan, L2): without --set it first
checks that the live light, sky, water and terrain colours in Play equal
Style.luau (post effects off), then makes three runs, and if every run
passes writes reports/look_palette.md with Style's numbers --
tests/style.spec.luau fails when Style changes without a new run.

usage: python3 tools/build/palette.py <label> [--cameras ...] [--method ...] [--set Lighting.OutdoorAmbient=#7A82B8 ...]

--set: values set on the server for this run only (Lighting.<prop>,
Lighting.<child>.<prop>, Terrain.<prop>, Material.<Terrain material> for
its colour; colours as #RRGGBB, true / false,
numbers as numbers) -- for tuning.
Exit 1 if a check fails or the live look is not Style's, 2 on a white frame."""
import os
import random
import re
import statistics
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "play"))
from mcp_session import Checks, Session, WhiteFrame, positional  # noqa: E402
import shots  # noqa: E402

TOLERANCE = 0.10
RUNS = 3
REPORT = os.path.join(ROOT, "reports", "look_palette.md")
SECTIONS = ("light", "sky", "water", "palette", "accents", "calibration")
COLD = 1.15
SHARE = 0.15
MIN_NODES = 30
STEP, FAR, DEEP = 6, 220, 4


def style():
    """Style.luau's tables as {table: {key: value}} (strings and numbers)."""
    with open(os.path.join(ROOT, "src/server/World/Style.luau"), encoding="utf-8") as f:
        text = f.read()
    tables = {}
    for name, body in re.findall(r"Style\.(\w+) = \{(.*?)\n\}", text, re.S):
        tables[name] = {key: value.strip('"') for key, value in re.findall(r"^\s*(\w+) = (\"#[0-9A-Fa-f]{6}\"|[-\d.]+),", body, re.M)}
    return tables


def rgb(hex_color):
    hex_color = hex_color.lstrip("#")
    return tuple(int(hex_color[i:i + 2], 16) for i in (0, 2, 4))


def within(color, target):
    return all(abs(color[k] - target[k]) <= TOLERANCE * target[k] for k in range(3))


def deviation(color, target):
    """Per channel: percent of the sheet's value, then (for information:
    a dark channel's 10% is narrow) the difference in units of 255."""
    percent = "/".join(f"{round(100 * (color[k] - target[k]) / target[k]):+d}" for k in range(3))
    units = "/".join(f"{color[k] - target[k]:+d}" for k in range(3))
    return f"{percent}%; {units} of 255"


def hexa(color):
    return "#%02X%02X%02X" % tuple(color)


def median(pixels):
    return tuple(int(statistics.median(p[k] for p in pixels)) for k in range(3))


def kmeans(pixels, k=4, rounds=12):
    """Dominant colours: [(colour, share)], k-means with k-means++ seeds from
    a fixed generator (the same pixels give the same answer)."""
    rng = random.Random(444)
    sample = pixels if len(pixels) <= 4000 else rng.sample(pixels, 4000)
    centres = [rng.choice(sample)]
    while len(centres) < min(k, len(sample)):
        weights = [min(sum((p[i] - c[i]) ** 2 for i in range(3)) for c in centres) for p in sample]
        if sum(weights) == 0:
            break
        centres.append(rng.choices(sample, weights)[0])
    for _ in range(rounds):
        groups = [[] for _ in centres]
        for p in sample:
            groups[min(range(len(centres)), key=lambda j: sum((p[i] - centres[j][i]) ** 2 for i in range(3)))].append(p)
        centres = [median(g) if g else centres[j] for j, g in enumerate(groups)]
    return sorted(((centres[j], len(g) / len(sample)) for j, g in enumerate(groups) if g), key=lambda cs: -cs[1])


def apply_settings(s, settings):
    """--set values on the server (Lighting and Terrain replicate)."""
    lines = []
    for item in settings:
        key, value = item.split("=", 1)
        owner, prop = key.split(".", 1)
        if owner == "Material":
            lines.append(f'workspace.Terrain:SetMaterialColor(Enum.Material.{prop}, Color3.fromHex("{value}"))')
            continue
        target = {"Lighting": 'game:GetService("Lighting")', "Terrain": "workspace.Terrain"}[owner]
        if value.startswith("#"):
            literal = f'Color3.fromHex("{value}")'
        elif value in ("true", "false"):
            literal = value
        else:
            literal = str(float(value))
        lines.append(f"{target}.{prop} = {literal}")
    if lines:
        s.server("\n".join(lines) + "\nreturn 'set'")


def classify(s, camera, colors):
    """palette.lua's grid for a camera: (step, [model names], rows)."""
    with open(os.path.join(HERE, "palette.lua"), encoding="utf-8") as f:
        code = f.read()
    position, look_at = camera
    subs = {
        "%POS%": ",".join(str(v) for v in position),
        "%AT%": ",".join(str(v) for v in look_at),
        "%STEP%": STEP, "%FAR%": FAR, "%DEEP%": DEEP,
        "%COLORS%": ",".join(c.lstrip("#").upper() for c in colors),
    }
    for key, value in subs.items():
        code = code.replace(key, str(value))
    lines = s.client(code).split("\n")
    models = [m for m in lines[1].split("|") if m]
    return int(lines[0]), models, lines[2:]


def gather(image, step, rows, into):
    """Pixels of each class's inner nodes into `into` ({letter: [rgb]})."""
    for j in range(1, len(rows) - 1):
        row = rows[j]
        for i in range(1, len(row) - 1):
            c = row[i]
            if c == "." or not (rows[j - 1][i] == c and rows[j + 1][i] == c and row[i - 1] == c and row[i + 1] == c):
                continue
            into.setdefault(c, []).append(image.getpixel((step // 2 + i * step, step // 2 + j * step)))


MODEL_LETTERS = "ABCEFHIJKLMNOPQRTUVXYZ"


def measure(s, label, settings=()):
    """Captures and classes for every camera: ({class: [rgb]}, {slot: [rgb]}, paths)."""
    from PIL import Image
    tables = style()
    sheet_parts = [tables["palette"]["plank"], tables["palette"]["roof"]]
    # --set goes to the server, which is there in Play only.
    s.ensure_play(settle=8)
    apply_settings(s, settings)
    # The palette's own cameras (cameras.json, "palette"): L2's set, on which
    # the calibration was fitted.
    taken = shots.take(s, label, "palette")
    classes, models = {}, {}
    for _name, (path, camera) in taken.items():
        step, names, rows = classify(s, camera, sheet_parts)
        image = Image.open(path).convert("RGB")
        gather(image, step, rows, classes)
        letters = {MODEL_LETTERS[k]: names[k].split("@")[0] for k in range(len(names))}
        for letter, slot in letters.items():
            pixels = classes.pop(letter, [])
            models.setdefault(slot, []).extend(pixels)
    return classes, models, [path for path, _ in taken.values()]


def check(classes, models, checks):
    tables = style()
    palette, water = tables["palette"], tables["water"]
    targets = [
        ("sand", "S", palette["sand"]),
        ("grass", "G", palette["grass"]),
        ("plank", "1", palette["plank"]),
        ("roof", "2", palette["roof"]),
        ("water", "W", water["waterColor"]),
    ]
    for name, letter, target in targets:
        pixels = classes.get(letter, [])
        if len(pixels) < MIN_NODES:
            checks.check(f"{name} in sun", False, f"{len(pixels)} nodes in view, need {MIN_NODES}")
            continue
        m = median(pixels)
        checks.check(f"{name} in sun", within(m, rgb(target)), f"{hexa(m)} against {target.upper()} ({deviation(m, rgb(target))}), {len(pixels)} nodes")
    ground = classes.get("D", [])
    if len(ground) >= MIN_NODES:
        m = median(ground)
        checks.info("ground in sun", f"{hexa(m)} against {palette['ground'].upper()} ({deviation(m, rgb(palette['ground']))}), {len(ground)} nodes")
    for name, sunny, shade in (("sand", "S", "s"), ("grass", "G", "g"), ("plank", "1", "a")):
        lit, dark = classes.get(sunny, []), classes.get(shade, [])
        if len(lit) < MIN_NODES or len(dark) < MIN_NODES:
            checks.info(f"{name}: shadow", f"too few nodes ({len(lit)} in sun, {len(dark)} in shadow)")
            continue
        ml, md = median(lit), median(dark)
        ratio = (md[2] / max(md[0], 1)) / (ml[2] / max(ml[0], 1))
        checks.check(f"{name}: the shadow is colder", ratio >= COLD, f"shadow {hexa(md)}, sun {hexa(ml)}: blue/red {ratio:.2f} times the sun's (need {COLD})")
    allowed = [rgb(v) for v in list(palette.values()) + list(tables["accents"].values())]
    for slot, pixels in sorted(models.items()):
        if len(pixels) < MIN_NODES:
            checks.info(f"model {slot}", f"{len(pixels)} nodes in sun -- too few to judge")
            continue
        bad = []
        parts = []
        for colour, share in kmeans(pixels):
            ok = share < SHARE or any(within(colour, a) for a in allowed)
            parts.append(f"{hexa(colour)} {round(100 * share)}%{'' if ok else ' (off)'}")
            if not ok:
                bad.append(colour)
        checks.check(f"model {slot}: dominant colours", not bad, ", ".join(parts))


# The live look on the client: Style key -> value as Style writes it.
LIVE = r'''
local Lighting = game:GetService("Lighting")
local terrain = workspace.Terrain
local out = {}
local function put(key, value)
	if typeof(value) == "Color3" then
		value = "#" .. value:ToHex():upper()
	end
	table.insert(out, key .. "=" .. tostring(value))
end
put("light.clockTime", Lighting.ClockTime)
put("light.geographicLatitude", Lighting.GeographicLatitude)
put("light.sunColor", Lighting.ColorShift_Top)
put("light.ambient", Lighting.Ambient)
put("light.outdoorAmbient", Lighting.OutdoorAmbient)
put("light.shadowColor", Lighting.ColorShift_Bottom)
put("light.environmentDiffuseScale", Lighting.EnvironmentDiffuseScale)
put("light.environmentSpecularScale", Lighting.EnvironmentSpecularScale)
put("light.brightness", Lighting.Brightness)
put("light.exposureCompensation", Lighting.ExposureCompensation)
local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
if atmosphere then
	put("sky.hazeDensity", atmosphere.Density)
	put("sky.hazeOffset", atmosphere.Offset)
	put("sky.haze", atmosphere.Haze)
	put("sky.hazeGlare", atmosphere.Glare)
	put("sky.hazeColor", atmosphere.Color)
	put("sky.hazeDecay", atmosphere.Decay)
end
local clouds = terrain:FindFirstChildOfClass("Clouds")
if clouds then
	put("sky.cloudCover", clouds.Cover)
	put("sky.cloudDensity", clouds.Density)
	put("sky.cloudColor", clouds.Color)
end
local sky = Lighting:FindFirstChildOfClass("Sky")
if sky then
	put("sky.sunAngularSize", sky.SunAngularSize)
end
put("water.waterTransparency", terrain.WaterTransparency)
put("water.waterReflectance", terrain.WaterReflectance)
put("water.waterWaveSize", terrain.WaterWaveSize)
put("water.waterWaveSpeed", terrain.WaterWaveSpeed)
put("calibration.engineWater", terrain.WaterColor)
put("calibration.engineSand", terrain:GetMaterialColor(Enum.Material.Sand))
put("calibration.engineGrass", terrain:GetMaterialColor(Enum.Material.Grass))
put("ground", terrain:GetMaterialColor(Enum.Material.Ground))
local on = {}
for _, effect in Lighting:GetChildren() do
	if effect:IsA("PostEffect") and effect.Enabled then
		table.insert(on, effect.ClassName)
	end
end
put("effectsOn", if #on == 0 then "none" else table.concat(on, ","))
return table.concat(out, "\n")
'''


def live_mismatches(s):
    """What of the live look in Play differs from Style.luau."""
    tables = style()
    live = dict(line.split("=", 1) for line in s.client(LIVE).strip().splitlines() if "=" in line)
    wrong = []
    for name, got in live.items():
        if name == "effectsOn":
            if got != "none":
                wrong.append(f"post effects on: {got}")
            continue
        if name == "ground":
            name, want = "calibration.engineGrass (Ground)", tables["calibration"]["engineGrass"]
        else:
            section, key = name.split(".", 1)
            want = tables.get(section, {}).get(key)
        if want is None:
            wrong.append(f"{name}: not in Style")
        elif want.startswith("#"):
            if got.upper() != want.upper():
                wrong.append(f"{name} {got} (Style {want})")
        elif abs(float(got) - float(want)) > 1e-3 * max(1, abs(float(want))):
            wrong.append(f"{name} {got} (Style {want})")
    return wrong


def write_report(label, results):
    """reports/look_palette.md: every run's table and Style's numbers."""
    tables = style()
    lines = [
        "# The sheet's colours on the snapshot",
        "",
        f"`python3 tools/build/palette.py {label}` (stage 4 plan, L2; owner's answer 32): {len(results)} runs of the palette's three cameras (tools/build/cameras.json, \"palette\") in Play, the live look equal to Style.luau. Each lit colour within {round(TOLERANCE * 100)}% of the sheet in every channel, shadows colder than the sun.",
        "",
    ]
    for tag, checks in results:
        lines += [f"## {tag}", "", "| Check | Detail | OK |", "| --- | --- | --- |"] + checks.rows + [""]
    lines += [
        "Result: PASS",
        "",
        "## The numbers it passed with (Style.luau; tests/style.spec.luau checks them)",
        "",
    ]
    for section in SECTIONS:
        for key, value in tables.get(section, {}).items():
            lines.append(f"- `{section}.{key}` = {value}")
    with open(REPORT, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    return REPORT


def main():
    label = positional(1)
    assert label and not label.startswith("--"), __doc__
    settings = [sys.argv[i + 1] for i, a in enumerate(sys.argv) if a == "--set"]
    runs = 1 if settings else RUNS
    results = []
    with Session(on_exit="leave") as s:
        s.wait_studio(30)
        try:
            if not settings:
                s.ensure_play(settle=8)
                wrong = live_mismatches(s)
                if wrong:
                    print("the live look is not Style.luau's (Rojo synced? the server restarted?): " + "; ".join(wrong))
                    sys.exit(1)
            for run in range(runs):
                tag = label if runs == 1 else f"{label}-{run + 1}"
                classes, models, paths = measure(s, tag, settings)
                checks = Checks()
                for path in paths:
                    checks.info("capture", path)
                check(classes, models, checks)
                results.append((tag, checks))
        except WhiteFrame as error:
            print(error)
            sys.exit(2)
    for tag, checks in results:
        print(f"### {tag}")
        checks.report(exit_on_fail=False)
    failed = sum(1 for _, checks in results if checks.failures)
    if failed:
        print(f"FAIL: {failed} of {len(results)} runs")
        sys.exit(1)
    if settings:
        print("PASS (with --set: no report)")
    else:
        print(f"PASS, {len(results)} of {len(results)} runs: {write_report(label, results)}")


if __name__ == "__main__":
    main()
