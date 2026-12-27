#!/usr/bin/env bash
# Starts the build made by release.sh and takes a screenshot, to catch launch crashes.
set -euo pipefail
cd "$(dirname "$0")/../.."
OUT="build/$1-store"
if [ "$1" = ios ]; then
  xcodebuild -project "$OUT/EternalEmber.xcodeproj" -scheme EternalEmber -configuration Release -sdk iphonesimulator \
    -destination 'generic/platform=iOS Simulator' -derivedDataPath "$OUT/sim" CODE_SIGNING_ALLOWED=NO -quiet
  APP=$(ls -d "$OUT"/sim/Build/Products/*-iphonesimulator/*.app)
  ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Info.plist")
  DEV=$(xcrun simctl list devices available | grep -m1 -E 'iPhone .*Pro ' | grep -oE '[0-9A-F-]{36}')
  xcrun simctl boot "$DEV"; xcrun simctl bootstatus "$DEV" -b >/dev/null
  xcrun simctl install "$DEV" "$APP"
  xcrun simctl launch "$DEV" "$ID"
  sleep 45
  xcrun simctl io "$DEV" screenshot "$OUT/shot.png"
  xcrun simctl spawn "$DEV" launchctl list | grep "$ID" || { echo "The game is no longer running" >&2; exit 1; }
else
  APP=$(ls -d "$OUT"/EternalEmber.xcarchive/Products/Applications/*.app)
  BIN="$APP/Contents/MacOS/$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Contents/Info.plist")"
  "$BIN" > "$OUT/run.log" 2>&1 & PID=$!
  sleep 30
  screencapture -x "$OUT/shot.png" || true
  cat "$OUT/run.log"
  kill -0 $PID || { echo "The game is no longer running" >&2; exit 1; }
  kill $PID
  ! grep -q 'SCRIPT ERROR' "$OUT/run.log"
fi
