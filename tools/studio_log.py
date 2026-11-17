"""Script output of the latest Studio Play, from Studio's own log file.

Studio under Vinegar writes one log per Studio launch, live, to
~/.var/app/org.vinegarhq.Vinegar/data/vinegar/appdata/Roblox/logs/
(*_Studio_*_last.log). What Output shows comes in three channels:
print -> "[FLog::CreatorOutput]", warn() and engine warnings (failed assets,
style rules) -> "[FLog::CreatorWarning]", script and engine errors ->
"[FLog::CreatorError]" (followed by Info lines with the stack).

Prints all three for the last Play -- from a little before the last
"[RequireCheck server]" or "[PiratePort] server ready" line -- and counts
warnings and errors. Known warnings that don't come from this project
(EXTERNAL below) are marked and counted apart. With no Play in the log,
the last 80 lines.

Usage: python3 tools/studio_log.py [log file]
"""
import glob
import os
import re
import sys
from datetime import datetime, timedelta

LOG_DIR = os.path.expanduser("~/.var/app/org.vinegarhq.Vinegar/data/vinegar/appdata/Roblox/logs")
MARKERS = ("[RequireCheck server]", "[PiratePort] server ready")
LINE = re.compile(r"^(\S+?),[^,]*,[^,]*,[^,\s]*,?(\w*) \[FLog::Creator(Output|Warning|Error)\] (.*)$")
# Warnings and errors Studio shows that our code can't fix: (substring, source).
EXTERNAL = (
    # The Rojo plugin's notification sound (Rojo.Plugin.Assets, line 67 in
    # Rojo 7.7.1); the asset no longer loads as audio. Rojo -> Settings ->
    # Play Sounds stops it on notifications, but Rojo.Plugin.preloadAssets
    # still preloads it once per Play.
    ("rbxassetid://203785492", "Rojo plugin notification sound (Rojo -> Settings -> Play Sounds)"),
    # The Rojo plugin while `rojo serve` isn't running.
    ("[Rojo-Warn]", "Rojo plugin"),
    # Studio's built-in Assistant plugin when Play starts: its networking
    # asks the Edit window for a name that a Play window can't answer.
    ("[Roblox][Assistant.", "Studio Assistant plugin"),
    # Studio's own built-in UI style sheet.
    ("'>> .RoundedCorner8 ::UICorner'", "Studio UI"),
    # Studio's own web requests when the network hiccups.
    ("Failed loading universe parameters", "Studio network"),
    ("Failed to store camera position", "Studio network"),
    # Pressing Stop: Studio cancels every task still scheduled after its
    # shutdown deadline (our play-time loop included). ProfileStore reports
    # a failed save with its own warning, which is not matched here.
    ("Not running script because past shutdown deadline", "Studio stop"),
    ("Cancelling remaining scheduled operations due to shutdown deadline", "Studio stop"),
)


def external_source(message):
    for needle, source in EXTERNAL:
        if needle in message:
            return source
    return None

if len(sys.argv) > 1:
    path = sys.argv[1]
else:
    logs = glob.glob(os.path.join(LOG_DIR, "*_Studio_*.log"))
    if not logs:
        sys.exit(f"no Studio logs in {LOG_DIR}")
    path = max(logs, key=os.path.getmtime)

entries = []
with open(path, encoding="utf-8", errors="replace") as handle:
    for raw in handle:
        match = LINE.match(raw.rstrip("\n"))
        if match:
            stamp, level, channel, message = match.groups()
            if channel in ("Warning", "Error"):
                level = channel
            message = re.sub(r"^(Info|Warning|Error): ", "", message)
            try:
                when = datetime.strptime(stamp, "%Y-%m-%dT%H:%M:%S.%fZ")
            except ValueError:
                when = None
            entries.append((when, level or "Info", message))

start = max(0, len(entries) - 80)
marks = [i for i, (_, _, message) in enumerate(entries) if any(m in message for m in MARKERS)]
if marks:
    start = marks[-1]
    # Lines printed just before the marker (Main runs alongside the check).
    first = entries[start][0]
    while start > 0 and first and entries[start - 1][0] and first - entries[start - 1][0] <= timedelta(seconds=15):
        start -= 1

shown = entries[start:]
print(f"== {path}")
print(f"== {len(shown)} script output lines" + ("" if marks else " (no Play marker found: last lines)"))
warnings = errors = external = 0
for when, level, message in shown:
    source = external_source(message) if level != "Info" else None
    if source:
        external += 1
        tag = f"EXTERNAL ({source}) {level.upper()}: "
    else:
        tag = "" if level == "Info" else f"{level.upper()}: "
        warnings += level == "Warning"
        errors += level == "Error"
    print(f"{when.strftime('%H:%M:%S') if when else '--:--:--'} {tag}{message}")
print(f"== warnings: {warnings}, errors: {errors}" + (f" (plus {external} external, not ours)" if external else ""))
