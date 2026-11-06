"""Script output of the latest Studio Play, from Studio's own log file.

Studio under Vinegar writes one log per Studio launch, live, to
~/.var/app/org.vinegarhq.Vinegar/data/vinegar/appdata/Roblox/logs/
(*_Studio_*_last.log). Script output (print/warn/errors) is the
"[FLog::CreatorOutput]" channel, level Info/Warning/Error.

Prints the CreatorOutput lines of the last Play -- from a little before the
last "[RequireCheck server]" or "[PiratePort] server ready" line -- and a
count of warnings and errors. With no Play in the log, the last 80 lines.

Usage: python3 tools/studio_log.py [log file]
"""
import glob
import os
import re
import sys
from datetime import datetime, timedelta

LOG_DIR = os.path.expanduser("~/.var/app/org.vinegarhq.Vinegar/data/vinegar/appdata/Roblox/logs")
MARKERS = ("[RequireCheck server]", "[PiratePort] server ready")
LINE = re.compile(r"^(\S+?),[^,]*,[^,]*,[^,\s]*,?(\w*) \[FLog::CreatorOutput\] (.*)$")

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
            stamp, level, message = match.groups()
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
for when, level, message in shown:
    tag = "" if level == "Info" else f"{level.upper()}: "
    print(f"{when.strftime('%H:%M:%S') if when else '--:--:--'} {tag}{message}")
warnings = sum(1 for _, level, _ in shown if level == "Warning")
errors = sum(1 for _, level, _ in shown if level == "Error")
print(f"== warnings: {warnings}, errors: {errors}")
