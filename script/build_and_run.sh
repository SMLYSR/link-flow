#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-run}"
APP_NAME="LinkFlow"
BUNDLE_ID="com.linkflow.app"
PROJECT_NAME="LinkFlow"
SCHEME_NAME="LinkFlow"
DEVELOPER_DIR_PATH="/Applications/Xcode.app/Contents/Developer"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DERIVED_DATA_PATH="$ROOT_DIR/.build/RunDerivedData"
APP_BUNDLE="$DERIVED_DATA_PATH/Build/Products/Debug/$APP_NAME.app"

export DEVELOPER_DIR="$DEVELOPER_DIR_PATH"

kill_existing_app() {
  pkill -x "$APP_NAME" >/dev/null 2>&1 || true
}

build_app() {
  xcodebuild build \
    -project "$ROOT_DIR/$PROJECT_NAME.xcodeproj" \
    -scheme "$SCHEME_NAME" \
    -destination "platform=macOS" \
    -derivedDataPath "$DERIVED_DATA_PATH"
}

open_app() {
  /usr/bin/open -n "$APP_BUNDLE"
}

latest_pid() {
  pgrep -n -x "$APP_NAME"
}

verify_launch() {
  sleep 2
  local pid
  pid="$(latest_pid)"
  echo "Verified $APP_NAME is running with PID $pid"
}

stream_process_logs() {
  /usr/bin/log stream --info --style compact --predicate "process == \"$APP_NAME\""
}

stream_telemetry_logs() {
  /usr/bin/log stream --info --style compact --predicate "subsystem == \"$BUNDLE_ID\""
}

attach_debugger() {
  sleep 2
  local pid
  pid="$(latest_pid)"
  exec lldb -p "$pid"
}

kill_existing_app
build_app

case "$MODE" in
  run)
    open_app
    ;;
  --debug|debug)
    open_app
    attach_debugger
    ;;
  --logs|logs)
    open_app
    stream_process_logs
    ;;
  --telemetry|telemetry)
    open_app
    stream_telemetry_logs
    ;;
  --verify|verify)
    open_app
    verify_launch
    ;;
  *)
    echo "usage: $0 [run|--debug|--logs|--telemetry|--verify]" >&2
    exit 2
    ;;
esac
