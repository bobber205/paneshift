#!/bin/bash
# ./build.sh           build dist/PaneShift.app
# ./build.sh install   also copy it to /Applications and relaunch it
set -euo pipefail
cd "$(dirname "$0")"
NAME="PaneShift"
IDENTITY="PaneShift Local Signing"
APP="$PWD/dist/$NAME.app"

swift build -c release
mkdir -p "$APP/Contents/MacOS"
cp .build/release/PaneShift "$APP/Contents/MacOS/PaneShift"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.alexwait.PaneShift</string>
<key>CFBundleDisplayName</key><string>PaneShift</string>
<key>CFBundleName</key><string>PaneShift</string>
<key>CFBundleExecutable</key><string>PaneShift</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST

if security find-identity -p codesigning | grep -q "$IDENTITY"; then
  codesign --force --sign "$IDENTITY" "$APP"
else
  echo "No '$IDENTITY' identity; signing ad hoc. Accessibility access will reset on each rebuild."
  echo "Run scripts/make-signing-cert.sh once to fix that."
  codesign --force --sign - "$APP"
fi
echo "Built: $APP"

if [[ "${1:-}" == "install" ]]; then
  pkill -x PaneShift || true
  ditto "$APP" "/Applications/$NAME.app"
  open "/Applications/$NAME.app"
  echo "Installed and launched: /Applications/$NAME.app"
fi
