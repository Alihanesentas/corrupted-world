#!/bin/bash
# Builds the macOS release (11.4) and checks the packed game for script errors.
# Run from the repo root:  GODOT=/path/to/Godot tools/build/build_macos.sh
# Needs Godot's 4.7.2 export templates (Editor > Manage Export Templates, once).
# Output: build/macos/System of a Down.zip (a universal .app, ad-hoc signed).
set -euo pipefail
: "${GODOT:?set GODOT to the Godot 4.7.2 binary}"
mkdir -p build/macos
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . --export-release "macOS" "build/macos/System of a Down.zip"
echo "built: build/macos/System of a Down.zip"

# Smoke test: export a debug pack and run the game scene from it for ~15 s with no window.
# Any SCRIPT ERROR here would also show up in the real build's console.
tmp=$(mktemp -d)
"$GODOT" --headless --path . --export-pack "macOS" "$tmp/game.pck" >/dev/null 2>&1
( cd "$tmp" && "$GODOT" --headless --main-pack "$tmp/game.pck" res://game/game.tscn \
	--quit-after 900 > "$tmp/run.log" 2>&1 ) || true
if grep -qE "SCRIPT ERROR|^ERROR" "$tmp/run.log"; then
	echo "smoke test: errors in the packed game:"
	grep -E "SCRIPT ERROR|^ERROR" -A2 "$tmp/run.log" | head -20
	exit 1
fi
echo "smoke test: the packed game runs with no errors"
rm -rf "$tmp"
