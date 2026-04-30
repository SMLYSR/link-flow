#!/usr/bin/env bash
set -euo pipefail

APP_NAME="LinkFlow"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ARCHIVE_PATH="${1:-$ROOT_DIR/.build/archives/LinkFlow-p5-001.xcarchive}"
APP_BUNDLE="$ARCHIVE_PATH/Products/Applications/$APP_NAME.app"
STAGING_ROOT="$ROOT_DIR/.build/dmg-staging"
STAGING_DIR="$STAGING_ROOT/$APP_NAME"
DMG_ROOT="$ROOT_DIR/.build/dmg"
DMG_PATH="${2:-$DMG_ROOT/$APP_NAME.dmg}"
VOLUME_NAME="$APP_NAME"

if [ ! -d "$APP_BUNDLE" ]; then
  echo "error: archive app bundle not found at $APP_BUNDLE" >&2
  echo "hint: run script/archive_release.sh first or pass an explicit xcarchive path" >&2
  exit 1
fi

rm -rf "$STAGING_DIR"
mkdir -p "$STAGING_DIR" "$DMG_ROOT"

ditto "$APP_BUNDLE" "$STAGING_DIR/$APP_NAME.app"
ln -s /Applications "$STAGING_DIR/Applications"
rm -f "$DMG_PATH"

hdiutil create \
  -volname "$VOLUME_NAME" \
  -srcfolder "$STAGING_DIR" \
  -format UDZO \
  -fs HFS+ \
  -ov \
  "$DMG_PATH"

hdiutil verify "$DMG_PATH"

echo "DMG complete."
echo "dmg: $DMG_PATH"
echo "staging: $STAGING_DIR"
