#!/usr/bin/env bash
# Opens the project headless and prints only errors and warnings, or "OK".
# Godot binary: $GODOT, otherwise the usual macOS install locations.
set -u
cd "$(git rev-parse --show-toplevel)" || exit 1
if [ -z "${GODOT:-}" ]; then
  for c in "$HOME/Downloads/Godot.app/Contents/MacOS/Godot" \
           "/Applications/Godot.app/Contents/MacOS/Godot" \
           "$HOME/Applications/Godot.app/Contents/MacOS/Godot" \
           "$(command -v godot 2>/dev/null)"; do
    [ -n "$c" ] && [ -x "$c" ] && GODOT="$c" && break
  done
fi
[ -z "${GODOT:-}" ] && { echo "Godot not found: set GODOT=/path/to/Godot"; exit 2; }
# --import builds the .godot cache and reports script/scene errors without opening a window.
out=$("$GODOT" --headless --path . --import 2>&1; "$GODOT" --headless --path . --quit-after 10 2>&1)
issues=$(printf '%s\n' "$out" | grep -iE "error|warning|parse|failed" | sort -u | head -40)
if [ -n "$issues" ]; then printf '%s\n' "$issues"; exit 1; fi
echo OK
