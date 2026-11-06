#!/usr/bin/env bash
# Static type check of the Roblox code (src) with luau-lsp: Roblox API
# types at the "None" security level (what game scripts may use), the
# DataModel from Rojo's sourcemap, and require-by-string resolved like
# Lune and Roblox both do for sibling modules; then tools/check_props.py
# for properties set through the code-built UI/world helpers. Exit code 1
# on any problem.
#
# Usage: tools/typecheck.sh
set -euo pipefail
cd "$(dirname "$0")/.."

version=$(sed -n 's/^luau-lsp = "JohnnyMorganz\/luau-lsp@\(.*\)"$/\1/p' rokit.toml)
defs=".luau-lsp/globalTypes.None-$version.d.luau"
if [ ! -f "$defs" ]; then
	mkdir -p .luau-lsp
	curl -fsSL -o "$defs" \
		"https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/$version/scripts/globalTypes.None.d.luau"
fi

rojo sourcemap default.project.json --output sourcemap.json >/dev/null
luau-lsp analyze --platform=roblox --sourcemap=sourcemap.json --definitions="@roblox=$defs" src
python3 tools/check_props.py "$defs"
