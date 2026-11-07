#!/bin/sh
# Starts Roblox Studio's built-in MCP server (StudioMCP.exe) for an MCP
# client such as Claude Code, under Vinegar on Linux.
#
# Studio ships StudioMCP.exe in its version folder and writes a launcher,
# appdata/Roblox/mcp.bat, naming the current one. StudioMCP.exe hosts a
# WebSocket on 127.0.0.1:13469 (token in appdata/Roblox/StudioMCP/), and
# Studio connects to it once "MCP" is switched on in Studio (the "MCP off"
# indicator in the status bar / Assistant settings). No plugin is needed.
#
# StudioMCP.exe is a Windows program, so this runs it with Vinegar's Wine
# inside the running Vinegar sandbox (flatpak enter), sharing Studio's
# prefix and wineserver. stdin/stdout are the MCP stdio transport.
#
# Register (local scope; the path is machine-specific):
#   claude mcp add Roblox_Studio -- "$PWD/tools/studio_mcp.sh" --stdio
set -eu

VINEGAR="$HOME/.var/app/org.vinegarhq.Vinegar/data/vinegar"
BAT="$VINEGAR/appdata/Roblox/mcp.bat"
[ -f "$BAT" ] || { echo "studio_mcp: $BAT not found (open Studio once)" >&2; exit 1; }

# Z:\home\...\StudioMCP.exe from mcp.bat -> /home/.../StudioMCP.exe
EXE=$(sed -n 's/.*"\(Z:[^"]*StudioMCP\.exe\)".*/\1/p' "$BAT" | head -n 1 | sed 's#^Z:##; s#\\#/#g')
[ -n "$EXE" ] && [ -f "$EXE" ] || { echo "studio_mcp: StudioMCP.exe not found via $BAT" >&2; exit 1; }

# The Wine build Vinegar runs Studio with (its "kombucha" link), so the
# version matches Studio's wineserver.
WINE="$VINEGAR/kombucha/bin/wine"
[ -x "$WINE" ] || { echo "studio_mcp: Vinegar's wine not found at $WINE" >&2; exit 1; }

INSTANCE=$(flatpak ps --columns=instance,application | awk '$2 == "org.vinegarhq.Vinegar" { print $1; exit }')
[ -n "$INSTANCE" ] || { echo "studio_mcp: Studio (Vinegar) is not running" >&2; exit 1; }

exec flatpak enter "$INSTANCE" env WINEPREFIX="$VINEGAR/prefixes/studio" WINEDEBUG=-all "$WINE" "$EXE" "$@"
