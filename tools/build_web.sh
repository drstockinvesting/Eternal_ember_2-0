#!/usr/bin/env bash
# Builds the browser version into build/web-site, ready to upload to any static host.
# Needs Godot 4.7.2 and its web export templates. Set GODOT if it is not on PATH.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
RAW=build/web OUT=build/web-site
rm -rf "$RAW" "$OUT"; mkdir -p "$RAW" "$OUT"
"$GODOT" --headless --import
"$GODOT" --headless --export-release Web "$RAW/index.html"
test -s "$RAW/index.wasm" && test -s "$RAW/index.pck"
cp "$RAW"/index.js "$RAW"/index.audio*.js web/cover.jpg "$OUT/"
# Some hosts cap file size, so engine and game data ship in two parts each; web/index.html joins them while loading.
size() { wc -c < "$1" | tr -d ' '; }
HALF=20000000
split2() {
  test "$(size "$1")" -le $((HALF * 2)) || { echo "$1 no longer fits in two parts; update web/index.html" >&2; exit 1; }
  head -c $HALF "$1" > "$OUT/$2-0.bin"
  tail -c +$((HALF + 1)) "$1" > "$OUT/$2-1.bin"
}
split2 "$RAW/index.wasm" engine
split2 "$RAW/index.pck" game
sed -e "s/__PCK_SIZE__/$(size "$RAW/index.pck")/" -e "s/__WASM_SIZE__/$(size "$RAW/index.wasm")/" web/index.html > "$OUT/index.html"
echo "Built $OUT"
