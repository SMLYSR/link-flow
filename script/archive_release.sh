#!/usr/bin/env bash
set -euo pipefail

APP_NAME="LinkFlow"
PROJECT_NAME="LinkFlow.xcodeproj"
SCHEME_NAME="LinkFlow"
DEVELOPER_DIR_PATH="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ARCHIVE_ROOT="$ROOT_DIR/.build/archives"
ARCHIVE_PATH="${1:-$ARCHIVE_ROOT/$APP_NAME.xcarchive}"
DERIVED_DATA_PATH="$ROOT_DIR/.build/DerivedData-release-archive"
APP_BUNDLE="$ARCHIVE_PATH/Products/Applications/$APP_NAME.app"

export DEVELOPER_DIR="$DEVELOPER_DIR_PATH"

mkdir -p "$ARCHIVE_ROOT"

echo "Archiving $APP_NAME with DEVELOPER_DIR=$DEVELOPER_DIR"
echo "Archive path: $ARCHIVE_PATH"

xcodebuild archive \
  -project "$ROOT_DIR/$PROJECT_NAME" \
  -scheme "$SCHEME_NAME" \
  -configuration Release \
  -destination "generic/platform=macOS" \
  -derivedDataPath "$DERIVED_DATA_PATH" \
  -archivePath "$ARCHIVE_PATH"

if [ ! -d "$APP_BUNDLE" ]; then
  echo "error: archived app bundle not found at $APP_BUNDLE" >&2
  exit 1
fi

codesign --verify --deep --strict --verbose=2 "$APP_BUNDLE"

echo "Archive complete."
echo "xcarchive: $ARCHIVE_PATH"
echo "app bundle: $APP_BUNDLE"
