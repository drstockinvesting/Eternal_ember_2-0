#!/usr/bin/env bash
# Prepares a Debian/Ubuntu box to export the (non-Gradle) Android APK: apksigner, adb and a debug key.
# Godot's prebuilt-template export does not need the full Android SDK, only this folder layout.
set -euo pipefail
SDK="${ANDROID_HOME_MIN:-$HOME/android-sdk-min}"
command -v apksigner >/dev/null && command -v adb >/dev/null || { apt-get update && apt-get install -y apksigner adb; }
mkdir -p "$SDK/platform-tools" "$SDK/build-tools/35.0.0"
ln -sf "$(command -v adb)" "$SDK/platform-tools/adb"
ln -sf "$(command -v apksigner)" "$SDK/build-tools/35.0.0/apksigner"
KEY="$SDK/debug.keystore"
[ -f "$KEY" ] || keytool -genkeypair -keyalg RSA -alias androiddebugkey -keypass android -keystore "$KEY" -storepass android -dname "CN=Android Debug,O=Android,C=US" -validity 9999
JAVA="$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}/godot"; mkdir -p "$CFG"
VER="$(godot --version | cut -d. -f1,2)"
cat > "$CFG/editor_settings-$VER.tres" <<EOF
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "$SDK"
export/android/java_sdk_path = "$JAVA"
export/android/debug_keystore = "$KEY"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
EOF
echo "Android export ready: SDK=$SDK java=$JAVA"
