#!/bin/bash
# Build and package PaneShift for Mac App Store submission.
#
# Usage:
#   ./scripts/package-mas.sh --dry-run   # build universal app bundle, validate Info.plist, icon, & entitlements
#   APP_SIGN_IDENTITY="3rd Party Mac Developer Application: ..." \
#   INSTALLER_SIGN_IDENTITY="3rd Party Mac Developer Installer: ..." \
#   PROVISIONING_PROFILE="/path/to/PaneShift_MAS.provisionprofile" \
#   BUNDLE_ID="com.alexwait.PaneShift" \
#   ./scripts/package-mas.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

DRY_RUN=0
UNIVERSAL=1
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    --arm64-only) UNIVERSAL=0 ;;
    *) echo "Unknown argument: $arg" >&2; exit 2 ;;
  esac
done

# Single source of truth for CFBundleShortVersionString and CFBundleVersion
# shellcheck source=../version.env
source "$ROOT/version.env"

NAME="PaneShift"
BUNDLE_ID="${BUNDLE_ID:-com.alexwait.PaneShift}"
APP="$ROOT/dist/${NAME}-MAS.app"
PKG="$ROOT/dist/${NAME}-${MARKETING_VERSION}-MAS.pkg"
ENTITLEMENTS="$ROOT/PaneShift.entitlements"
GIT_SHA=$(git rev-parse --short HEAD 2>/dev/null || echo "dev")
BUILD_DATE=$(date "+%Y-%m-%d %H:%M %Z")

echo "→ Building $NAME $MARKETING_VERSION ($BUILD_VERSION) for Mac App Store"

rm -rf "$APP" "$PKG"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

if [[ "$UNIVERSAL" -eq 1 ]]; then
  echo "→ Compiling universal binary (arm64 + x86_64)"
  swift build -c release --arch arm64 --arch x86_64
  BIN_PATH="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/PaneShift"
else
  echo "→ Compiling arm64 release binary"
  swift build -c release --arch arm64
  BIN_PATH="$(swift build -c release --arch arm64 --show-bin-path)/PaneShift"
fi

cp "$BIN_PATH" "$APP/Contents/MacOS/PaneShift"
echo "→ Binary architectures: $(lipo -info "$APP/Contents/MacOS/PaneShift")"

# Generate full Retina AppIcon.icns (16..1024px)
if [[ ! -f "$ROOT/docs/assets/icon.png" ]]; then
  echo "Missing docs/assets/icon.png" >&2
  exit 1
fi
ICONSET="$(mktemp -d)/AppIcon.iconset"
mkdir -p "$ICONSET"
for size in 16 32 128 256 512; do
  sips -z "$size" "$size" "$ROOT/docs/assets/icon.png" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
  double=$((size * 2))
  sips -z "$double" "$double" "$ROOT/docs/assets/icon.png" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$(dirname "$ICONSET")"

# Bundle Apple-signed helper shortcut
if [[ ! -f "$ROOT/Resources/PaneShift Move.shortcut" ]]; then
  echo "Missing Resources/PaneShift Move.shortcut — run scripts/generate-helper-shortcut.py first" >&2
  exit 1
fi
cp "$ROOT/Resources/PaneShift Move.shortcut" "$APP/Contents/Resources/PaneShift Move.shortcut"

# Embed MAS provisioning profile when supplied
if [[ -n "${PROVISIONING_PROFILE:-}" ]]; then
  cp "$PROVISIONING_PROFILE" "$APP/Contents/embedded.provisionprofile"
fi

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>${BUNDLE_ID}</string>
<key>CFBundleDisplayName</key><string>${NAME}</string>
<key>CFBundleName</key><string>${NAME}</string>
<key>CFBundleExecutable</key><string>${NAME}</string>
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

plutil -lint "$APP/Contents/Info.plist"
plutil -lint "$ENTITLEMENTS"

# Verify zero temporary-exception entitlements and strict App Sandbox
if grep -q "temporary-exception" "$ENTITLEMENTS"; then
  echo "ERROR: temporary-exception entitlement detected in $ENTITLEMENTS" >&2
  exit 1
fi

if [[ "$DRY_RUN" -eq 1 ]]; then
  SIGN_ID="-"
  if security find-identity -p codesigning | grep -q "PaneShift Local Signing"; then
    SIGN_ID="PaneShift Local Signing"
  fi
  codesign --force --sign "$SIGN_ID" --entitlements "$ENTITLEMENTS" "$APP"
  codesign --verify --deep --strict "$APP"
  echo "✓ Dry-run MAS bundle verified: $APP ($MARKETING_VERSION · build $BUILD_VERSION · $GIT_SHA)"
  exit 0
fi

: "${APP_SIGN_IDENTITY:?Set APP_SIGN_IDENTITY to your '3rd Party Mac Developer Application: ...' identity}"
: "${INSTALLER_SIGN_IDENTITY:?Set INSTALLER_SIGN_IDENTITY to your '3rd Party Mac Developer Installer: ...' identity}"

codesign --force --options runtime --timestamp --sign "$APP_SIGN_IDENTITY" --entitlements "$ENTITLEMENTS" "$APP"
codesign --verify --deep --strict "$APP"

productbuild \
  --component "$APP" /Applications \
  --sign "$INSTALLER_SIGN_IDENTITY" \
  "$PKG"

pkgutil --check-signature "$PKG"
echo "✓ Mac App Store package ready: $PKG"
echo "  Upload via Transporter or: xcrun altool --upload-app -f \"$PKG\" -t macos -u <apple-id>"
