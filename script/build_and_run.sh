#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="NekoBar"
BUNDLE_ID="com.nekobar.app"
CONFIGURATION="debug"
SANDBOX_HOME="$ROOT_DIR/.home"
MODULE_CACHE="$ROOT_DIR/.build/clang-module-cache"
APP_BUNDLE="$ROOT_DIR/dist/$APP_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
EXECUTABLE_PATH="$ROOT_DIR/.build/$CONFIGURATION/$APP_NAME"
INFO_PLIST="$ROOT_DIR/Sources/NekoBar/Resources/Info.plist"
ICON_FILE="$ROOT_DIR/Sources/NekoBar/Resources/AppIcon.icns"
MODE="${1:-run}"

usage() {
    echo "Usage: $0 [run|--build-only|--debug|--logs|--telemetry|--verify]"
}

if [[ "$MODE" == "--help" || "$MODE" == "help" ]]; then
    usage
    exit 0
fi

cd "$ROOT_DIR"

mkdir -p "$SANDBOX_HOME" "$MODULE_CACHE"
export HOME="$SANDBOX_HOME"
export CLANG_MODULE_CACHE_PATH="$MODULE_CACHE"
export SWIFTPM_MODULECACHE_OVERRIDE="$MODULE_CACHE"

if pgrep -x "$APP_NAME" >/dev/null 2>&1; then
    pkill -x "$APP_NAME" || true
fi

swift build -c "$CONFIGURATION"

mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp -f "$EXECUTABLE_PATH" "$MACOS_DIR/$APP_NAME"
cp -f "$INFO_PLIST" "$CONTENTS_DIR/Info.plist"
if [[ -f "$ICON_FILE" ]]; then
    cp -f "$ICON_FILE" "$RESOURCES_DIR/AppIcon.icns"
fi
chmod +x "$MACOS_DIR/$APP_NAME"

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
