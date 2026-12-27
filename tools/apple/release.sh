#!/usr/bin/env bash
# Builds the App Store versions on a Mac. Usage: tools/apple/release.sh <ios|macos> <check|upload>
#   check   builds without an Apple account
#   upload  also signs and sends the build to App Store Connect (TestFlight). Needs APPLE_TEAM_ID, and either
#           Xcode signed in to your Apple account (Xcode > Settings > Accounts), or an Admin API key given as
#           ASC_KEY_ID, ASC_ISSUER_ID and ASC_KEY_PATH (the .p8 file)
# BUNDLE_ID overrides the preset. BUILD_NUMBER must rise with every upload.
set -euo pipefail
cd "$(dirname "$0")/../.."
PLATFORM=$1 MODE=$2
GODOT="${GODOT:-$HOME/godot/Godot.app/Contents/MacOS/Godot}"
BUILD_NUMBER="${BUILD_NUMBER:-$(date -u +%Y%m%d%H%M)}"
AUTH=()
if [ "$MODE" = upload ]; then
  [ -n "${APPLE_TEAM_ID:-}" ] || { echo "Missing APPLE_TEAM_ID" >&2; exit 1; }
  if [ -n "${CI:-}${ASC_KEY_PATH:-}" ]; then
    for v in ASC_KEY_ID ASC_ISSUER_ID ASC_KEY_PATH; do
      [ -n "${!v:-}" ] || { echo "Missing $v" >&2; exit 1; }
    done
    AUTH=(-authenticationKeyPath "$ASC_KEY_PATH" -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID")
  fi
fi
TEAM="${APPLE_TEAM_ID:-ABCDE12XYZ}"   # the exporter insists on a team even for an unsigned build

# Export from edited presets, then put the originals back.
cp export_presets.cfg export_presets.cfg.orig
trap 'mv -f export_presets.cfg.orig export_presets.cfg' EXIT
sed -i '' -e "s/^application\/version=.*/application\/version=\"$BUILD_NUMBER\"/" export_presets.cfg
sed -i '' -e "s/^application\/targeted_device_family=.*/&\\
application\/app_store_team_id=\"$TEAM\"/" export_presets.cfg
[ -z "${BUNDLE_ID:-}" ] || sed -i '' -e "s/^application\/bundle_identifier=.*/application\/bundle_identifier=\"$BUNDLE_ID\"/" export_presets.cfg

OUT="build/$PLATFORM-store"; ARCHIVE="$OUT/EternalEmber.xcarchive"
rm -rf "$OUT"; mkdir -p "$OUT"
touch build/.gdignore   # or Godot imports the other platform's build and packs it into this one

if [ "$PLATFORM" = ios ]; then
  "$GODOT" --headless --export-release iOS "$OUT/EternalEmber.ipa"
  xcodebuild archive -project "$OUT/EternalEmber.xcodeproj" -scheme EternalEmber -configuration Release \
    -destination 'generic/platform=iOS' -archivePath "$ARCHIVE" CODE_SIGNING_ALLOWED=NO -quiet
else
  "$GODOT" --headless --export-release "macOS Store" "$OUT/EternalEmber.zip"
  mkdir -p "$ARCHIVE/Products/Applications"
  ditto -x -k "$OUT/EternalEmber.zip" "$ARCHIVE/Products/Applications"
  APP=$(ls -d "$ARCHIVE"/Products/Applications/*.app); PLIST="$APP/Contents/Info.plist"
  # Godot only writes a minimum per chip; the App Store wants one LSMinimumSystemVersion. Use the higher (Apple silicon) one.
  MIN=$(/usr/libexec/PlistBuddy -c "Print :LSMinimumSystemVersionByArchitecture:arm64" "$PLIST")
  /usr/libexec/PlistBuddy -c "Delete :LSMinimumSystemVersionByArchitecture" -c "Add :LSMinimumSystemVersion string ${MIN%%.*}.0" "$PLIST"
  xattr -cr "$APP"
  # Godot does not sign here, so attach the sandbox entitlements; the upload re-signs and keeps them.
  codesign --force --deep --options runtime --entitlements tools/apple/macos.entitlements --sign - "$APP"
  get() { /usr/libexec/PlistBuddy -c "Print :$1" "$PLIST"; }
  cat > "$ARCHIVE/Info.plist" <<X
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>ApplicationProperties</key><dict>
<key>ApplicationPath</key><string>Applications/$(basename "$APP")</string>
<key>Architectures</key><array><string>arm64</string><string>x86_64</string></array>
<key>CFBundleIdentifier</key><string>$(get CFBundleIdentifier)</string>
<key>CFBundleShortVersionString</key><string>$(get CFBundleShortVersionString)</string>
<key>CFBundleVersion</key><string>$(get CFBundleVersion)</string>
<key>SigningIdentity</key><string>-</string>
</dict>
<key>ArchiveVersion</key><integer>2</integer>
<key>CreationDate</key><date>$(date -u +%Y-%m-%dT%H:%M:%SZ)</date>
<key>Name</key><string>EternalEmber</string>
<key>SchemeName</key><string>EternalEmber</string>
</dict></plist>
X
  plutil -lint "$ARCHIVE/Info.plist"
fi
echo "Built $ARCHIVE"
[ "$MODE" = upload ] || exit 0

cat > "$OUT/options.plist" <<X
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>method</key><string>app-store-connect</string>
<key>destination</key><string>upload</string>
<key>signingStyle</key><string>automatic</string>
<key>teamID</key><string>$TEAM</string>
<key>manageAppVersionAndBuildNumber</key><false/>
</dict></plist>
X
xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportPath "$OUT/export" -exportOptionsPlist "$OUT/options.plist" \
  -allowProvisioningUpdates ${AUTH[@]+"${AUTH[@]}"}
echo "Uploaded $PLATFORM build $BUILD_NUMBER"
