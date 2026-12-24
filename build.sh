#!/bin/bash
# ./build.sh           build dist/PaneShift.app
# ./build.sh install   also copy it to /Applications and relaunch it
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=version.env
source "$PWD/version.env"
NAME="PaneShift"
IDENTITY="PaneShift Local Signing"
APP="$PWD/dist/$NAME.app"

swift build -c release
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/PaneShift "$APP/Contents/MacOS/PaneShift"

if [ -f "$PWD/docs/assets/icon.png" ]; then
  ICONSET="$(mktemp -d)/AppIcon.iconset"
  mkdir -p "$ICONSET"
  for size in 16 32 128 256 512; do
    sips -z $size $size "$PWD/docs/assets/icon.png" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
    double=$((size * 2))
    sips -z $double $double "$PWD/docs/assets/icon.png" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
  done
  iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
  rm -rf "$(dirname "$ICONSET")"
fi

if [ -f "$PWD/Resources/PaneShift Move.shortcut" ]; then
  cp "$PWD/Resources/PaneShift Move.shortcut" "$APP/Contents/Resources/PaneShift Move.shortcut"
fi

GIT_SHA=$(git rev-parse --short HEAD 2>/dev/null || echo "dev")
BUILD_DATE=$(date "+%Y-%m-%d %H:%M %Z")

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.alexwait.PaneShift</string>
<key>CFBundleDisplayName</key><string>PaneShift</string>
<key>CFBundleName</key><string>PaneShift</string>
<key>CFBundleExecutable</key><string>PaneShift</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>${MARKETING_VERSION}</string>
<key>CFBundleVersion</key><string>${BUILD_VERSION}</string>
<key>PaneShiftGitSHA</key><string>${GIT_SHA}</string>
<key>PaneShiftBuildDate</key><string>${BUILD_DATE}</string>
<key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
<key>ITSAppUsesNonExemptEncryption</key><false/>
<key>NSHumanReadableCopyright</key><string>Copyright © 2026 Alex Wait. All rights reserved.</string>
<key>NSAppleEventsUsageDescription</key><string>PaneShift runs its bundled 'PaneShift Move' Shortcut via Shortcuts Events to move and snap windows inside the macOS App Sandbox.</string>
</dict></plist>
PLIST

ENTITLEMENTS="$PWD/PaneShift.entitlements"
if security find-identity -p codesigning | grep -q "$IDENTITY"; then
  codesign --force --sign "$IDENTITY" --entitlements "$ENTITLEMENTS" "$APP"
else
  echo "No '$IDENTITY' identity; signing ad hoc with App Sandbox entitlements."
  echo "Run scripts/make-signing-cert.sh once so Automation permissions persist across rebuilds."
  codesign --force --sign - --entitlements "$ENTITLEMENTS" "$APP"
fi
echo "Built: $APP ($GIT_SHA · $BUILD_DATE)"

if [[ "${1:-}" == "install" ]]; then
  shift
  pkill -x WindowsLikeWindows || true
  pkill -x PaneShift || true
  rm -rf "/Applications/Windows Like Windows.app"
  rm -rf "/Applications/$NAME.app"
  ditto "$APP" "/Applications/$NAME.app"
  if [[ "$#" -gt 0 ]]; then
    open "/Applications/$NAME.app" --args "$@"
  else
    open "/Applications/$NAME.app"
  fi
  echo "Installed and launched: /Applications/$NAME.app"
fi
