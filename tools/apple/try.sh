#!/usr/bin/env bash
# Starts the build made by release.sh and takes a screenshot, to catch launch crashes.
# iOS needs an Intel Mac: Godot ships its simulator library for x86_64 only.
set -euo pipefail
cd "$(dirname "$0")/../.."
OUT="build/$1-store"
# Puts a small copy of the screenshot in the log, readable without downloading the artifact.
show() {
  sips -s format jpeg -s formatOptions 45 -Z 900 "$OUT/shot.png" --out "$OUT/shot.jpg" >/dev/null
  echo "SHOT-BEGIN"; base64 -b 200 -i "$OUT/shot.jpg"; echo "SHOT-END"
}
if [ "$1" = ios ]; then
  xcodebuild -project "$OUT/EternalEmber.xcodeproj" -scheme EternalEmber -configuration Release -sdk iphonesimulator \
    -destination 'generic/platform=iOS Simulator' -derivedDataPath "$OUT/sim" ARCHS=x86_64 CODE_SIGNING_ALLOWED=NO -quiet 2>&1 | { grep -v "ld: warning" || true; }
  APP=$(ls -d "$OUT"/sim/Build/Products/*-iphonesimulator/*.app)
  ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Info.plist")
  DEV=$(xcrun simctl list devices available | awk '/iPhone .*Pro \(/ && !d {match($0, /[0-9A-F-]{36}/); d = substr($0, RSTART, 36)} END {print d}')
  echo "Simulator: $DEV"
  xcrun simctl boot "$DEV"; xcrun simctl bootstatus "$DEV" -b >/dev/null
  xcrun simctl install "$DEV" "$APP"
  xcrun simctl launch "$DEV" "$ID"
  sleep 45
  xcrun simctl io "$DEV" screenshot "$OUT/shot.png"
  show
  plutil -p "$APP/Info.plist"
  xcrun simctl spawn "$DEV" launchctl list | grep -F "$ID" || { echo "The game is no longer running" >&2; exit 1; }
else
  APP=$(ls -d "$OUT"/EternalEmber.xcarchive/Products/Applications/*.app)
  BIN="$APP/Contents/MacOS/$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Contents/Info.plist")"
  "$BIN" > "$OUT/run.log" 2>&1 & PID=$!
  sleep 30
  screencapture -x "$OUT/shot.png" && show || echo "No screenshot"
  plutil -p "$APP/Contents/Info.plist"
  codesign -d --entitlements - "$APP"
  xcrun vtool -show-build "$BIN"
  ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")
  find "$HOME/Library/Containers/$ID/Data/Library/Application Support" -maxdepth 4 | head -20
  cat "$OUT/run.log"
  kill -0 $PID || { echo "The game is no longer running" >&2; exit 1; }
  kill $PID
  ! grep -q 'SCRIPT ERROR' "$OUT/run.log"
fi
