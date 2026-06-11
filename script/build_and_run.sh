#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="NekoBar"
BUNDLE_ID="com.nekobar.app"
CONFIGURATION="debug"
XCODE_CONFIGURATION="Debug"
DERIVED_DATA="$ROOT_DIR/.build/XcodeDerivedData"
APP_BUNDLE="$DERIVED_DATA/Build/Products/$XCODE_CONFIGURATION/$APP_NAME.app"
EXECUTABLE_PATH="$APP_BUNDLE/Contents/MacOS/$APP_NAME"
MODE="${1:-run}"

usage() {
    echo "Usage: $0 [run|--build-only|--debug|--logs|--telemetry|--verify]"
}

if [[ "$MODE" == "--help" || "$MODE" == "help" ]]; then
    usage
    exit 0
fi

cd "$ROOT_DIR"

if pgrep -x "$APP_NAME" >/dev/null 2>&1; then
    pkill -x "$APP_NAME" || true
fi

xcodebuild \
    -project "$ROOT_DIR/NekoBar.xcodeproj" \
    -scheme "$APP_NAME" \
    -configuration "$XCODE_CONFIGURATION" \
    -derivedDataPath "$DERIVED_DATA" \
    CODE_SIGNING_ALLOWED=NO \
    build

open_app() {
    /usr/bin/open -n "$APP_BUNDLE"
}

case "$MODE" in
    run)
        open_app
        ;;
    --build-only|build-only)
        echo "Built $APP_BUNDLE"
        ;;
    --debug|debug)
        lldb -- "$MACOS_DIR/$APP_NAME"
        ;;
    --logs|logs)
        open_app
        /usr/bin/log stream --info --style compact --predicate "process == \"$APP_NAME\""
        ;;
    --telemetry|telemetry)
        open_app
        /usr/bin/log stream --info --style compact --predicate "subsystem == \"$BUNDLE_ID\""
        ;;
    --verify|verify)
        open_app
        sleep 1
        pgrep -x "$APP_NAME" >/dev/null
        echo "$APP_NAME is running."
        ;;
    *)
        usage >&2
        exit 2
        ;;
esac
