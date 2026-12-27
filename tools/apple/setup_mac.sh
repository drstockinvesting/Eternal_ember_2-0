#!/usr/bin/env bash
# Prepares a Mac to build the game: downloads Godot and its Apple export templates into ~/godot, then imports the project.
# Safe to run again; it does not replace anything already there.
set -euo pipefail
cd "$(dirname "$0")/../.."
V=4.7.2-stable
B="https://github.com/godotengine/godot/releases/download/$V/Godot_v$V"
[ "$(uname)" = Darwin ] || { echo "This script is for macOS" >&2; exit 1; }
xcodebuild -version || { echo "Install Xcode 26 or later from the App Store, open it once, then run this again" >&2; exit 1; }
mkdir -p ~/godot
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
if [ ! -d ~/godot/Godot.app ]; then
  echo "Downloading Godot $V"
  curl -fL --retry 8 --retry-all-errors --retry-delay 5 -C - -o "$TMP/e.zip" "${B}_macos.universal.zip"
  ditto -x -k "$TMP/e.zip" ~/godot
fi
GODOT="$HOME/godot/Godot.app/Contents/MacOS/Godot"
"$GODOT" --version | grep -q "^${V/-/.}" || { echo "$HOME/godot/Godot.app is not version $V" >&2; exit 1; }
if [ ! -s ~/godot/templates/ios.zip ] || [ ! -s ~/godot/templates/macos.zip ]; then
  echo "Downloading export templates (over 1 GB)"
  curl -fL --retry 8 --retry-all-errors --retry-delay 5 -C - -o "$TMP/t.zip" "${B}_export_templates.tpz"
  unzip -qo "$TMP/t.zip" templates/ios.zip templates/macos.zip templates/version.txt -d ~/godot
fi
T="$HOME/Library/Application Support/Godot/export_templates/${V/-/.}"
mkdir -p "$T"
for f in ios.zip macos.zip version.txt; do [ -e "$T/$f" ] || ln -s ~/godot/templates/$f "$T/$f"; done
"$GODOT" --headless --import
echo "Ready. Play it with: $GODOT --path \"$PWD\""
