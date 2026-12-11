#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
BIN_DIR=$(swift build -c release --show-bin-path)
APP_DIR="$PWD/build/Stillroom.app"
STAGING_DIR=$(mktemp -d "${TMPDIR:-/tmp}/stillroom-build.XXXXXX")
trap 'rm -rf "$STAGING_DIR"' EXIT
BUNDLE="$STAGING_DIR/Stillroom.app"
mkdir -p "$BUNDLE/Contents/MacOS" "$BUNDLE/Contents/Resources" "$PWD/build"
cp -X "$BIN_DIR/Stillroom" "$BUNDLE/Contents/MacOS/Stillroom"
cp -X scripts/Info.plist "$BUNDLE/Contents/Info.plist"
codesign --force --sign - "$BUNDLE"
codesign --verify --deep --strict "$BUNDLE"
# Replace only this script's generated bundle, never app data or selected output folders.
rm -rf "$APP_DIR"
mv "$BUNDLE" "$APP_DIR"
printf 'Built %s\n' "$APP_DIR"
