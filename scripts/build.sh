#!/usr/bin/env bash
# Build a self-contained macOS .app bundle from source.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="真实地址生成器"
APP_BUNDLE="$ROOT/dist/$APP_NAME.app"
BUILD_DIR="$ROOT/build"

mkdir -p "$BUILD_DIR" "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"

echo "==> Compiling Swift binary"
swiftc -O \
  -framework Cocoa \
  -framework WebKit \
  "$ROOT/src/main.swift" \
  -o "$BUILD_DIR/RealAddressGenerator"

echo "==> Assembling bundle"
cp "$BUILD_DIR/RealAddressGenerator" "$APP_BUNDLE/Contents/MacOS/RealAddressGenerator"
cp "$ROOT/resources/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
cp "$ROOT/assets/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"

CONFIG="$ROOT/config.json"
if [ ! -f "$CONFIG" ]; then
  CONFIG="$ROOT/config.example.json"
fi
cp "$CONFIG" "$APP_BUNDLE/Contents/Resources/config.json"

chmod +x "$APP_BUNDLE/Contents/MacOS/RealAddressGenerator"

echo "==> Ad-hoc code signing"
codesign --force --deep --sign - "$APP_BUNDLE" >/dev/null 2>&1 || {
  echo "warning: ad-hoc signing failed; the app can still run locally" >&2
}

VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP_BUNDLE/Contents/Info.plist")
echo "==> Done: $APP_BUNDLE (v$VERSION)"
