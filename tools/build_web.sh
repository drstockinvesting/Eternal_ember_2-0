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
cp "$RAW/index.pck" "$OUT/game.bin"
# Some hosts cap file size, so the engine ships in two parts that web/index.html joins while loading.
size() { wc -c < "$1" | tr -d ' '; }
WASM=$(size "$RAW/index.wasm") HALF=20000000
test "$WASM" -le $((HALF * 2)) || { echo "Engine no longer fits in two parts; update web/index.html" >&2; exit 1; }
head -c $HALF "$RAW/index.wasm" > "$OUT/engine-0.bin"
tail -c +$((HALF + 1)) "$RAW/index.wasm" > "$OUT/engine-1.bin"
sed -e "s/__PCK_SIZE__/$(size "$OUT/game.bin")/" -e "s/__WASM_SIZE__/$WASM/" web/index.html > "$OUT/index.html"
echo "Built $OUT"
