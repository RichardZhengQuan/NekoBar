#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="NekoBar"
BUNDLE_ID="com.nekobar.app"
MIN_SYSTEM_VERSION="13.0"
INFO_PLIST="$ROOT_DIR/Sources/NekoBar/Resources/Info.plist"
ICON_FILE="$ROOT_DIR/Sources/NekoBar/Resources/AppIcon.icns"
VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$INFO_PLIST")"
STAMP="$(date +%Y%m%d-%H%M%S)"

ARTIFACT_DIR="$ROOT_DIR/dist/releases/$APP_NAME-$VERSION-$STAMP"
WORK_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/nekobar-release.XXXXXX")"
APP_BUNDLE="$WORK_ROOT/$APP_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
APP_BINARY="$MACOS_DIR/$APP_NAME"
ZIP_STAGING_DIR="$WORK_ROOT/zip-staging"
DMG_STAGING_DIR="$WORK_ROOT/dmg-staging"
ZIP_PATH="$ARTIFACT_DIR/$APP_NAME-$VERSION-universal.zip"
DMG_PATH="$ARTIFACT_DIR/$APP_NAME-$VERSION-universal.dmg"
NOTARIZE=0

ARM_TRIPLE="arm64-apple-macosx$MIN_SYSTEM_VERSION"
INTEL_TRIPLE="x86_64-apple-macosx$MIN_SYSTEM_VERSION"
ARM_BINARY="$ROOT_DIR/.build/arm64-apple-macosx/release/$APP_NAME"
INTEL_BINARY="$ROOT_DIR/.build/x86_64-apple-macosx/release/$APP_NAME"

CACHE_DIR="$ROOT_DIR/.build/swiftpm-cache"
CONFIG_DIR="$ROOT_DIR/.build/swiftpm-config"
SECURITY_DIR="$ROOT_DIR/.build/swiftpm-security"
MODULE_CACHE="$ROOT_DIR/.build/clang-module-cache"

usage() {
    echo "Usage: $0 [--notarize]"
    echo
    echo "Optional environment:"
    echo "  CODESIGN_IDENTITY=\"Developer ID Application: ...\""
    echo "  NOTARY_PROFILE=\"notarytool-keychain-profile\""
    echo "  APPLE_ID=\"apple-id@example.com\""
    echo "  APPLE_TEAM_ID=\"TEAMID\""
    echo "  APPLE_APP_PASSWORD=\"app-specific-password\""
    echo
    echo "If CODESIGN_IDENTITY is omitted, the script auto-detects a Developer ID"
    echo "Application identity. If none exists, it ad-hoc signs the app."
    echo "Use --notarize with either NOTARY_PROFILE or the APPLE_* variables."
}

case "${1:-}" in
    "")
        ;;
    --notarize|notarize)
        NOTARIZE=1
        ;;
    --help|help)
        usage
        exit 0
        ;;
    *)
        usage >&2
        exit 2
        ;;
esac

cd "$ROOT_DIR"

PLIST_BUNDLE_ID="$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$INFO_PLIST")"
PLIST_EXECUTABLE="$(/usr/libexec/PlistBuddy -c "Print :CFBundleExecutable" "$INFO_PLIST")"
PLIST_PACKAGE_TYPE="$(/usr/libexec/PlistBuddy -c "Print :CFBundlePackageType" "$INFO_PLIST")"
PLIST_UI_ELEMENT="$(/usr/libexec/PlistBuddy -c "Print :LSUIElement" "$INFO_PLIST")"

if [[ "$PLIST_BUNDLE_ID" != "$BUNDLE_ID" ]]; then
    echo "Info.plist bundle identifier must stay $BUNDLE_ID, found $PLIST_BUNDLE_ID." >&2
    exit 2
fi

if [[ "$PLIST_EXECUTABLE" != "$APP_NAME" || "$PLIST_PACKAGE_TYPE" != "APPL" ]]; then
    echo "Info.plist must describe a normal $APP_NAME.app application bundle." >&2
    exit 2
fi

if [[ "$PLIST_UI_ELEMENT" != "true" ]]; then
    echo "Info.plist must keep LSUIElement true so NekoBar runs as a menu bar app." >&2
    exit 2
fi

mkdir -p "$CACHE_DIR" "$CONFIG_DIR" "$SECURITY_DIR" "$MODULE_CACHE" "$ARTIFACT_DIR"
export CLANG_MODULE_CACHE_PATH="$MODULE_CACHE"
export SWIFTPM_MODULECACHE_OVERRIDE="$MODULE_CACHE"

swift_build() {
    swift build \
        -c release \
        --product "$APP_NAME" \
        --triple "$1" \
        --disable-sandbox \
        --cache-path "$CACHE_DIR" \
        --config-path "$CONFIG_DIR" \
        --security-path "$SECURITY_DIR"
}

echo "Building $APP_NAME $VERSION for Apple Silicon..."
swift_build "$ARM_TRIPLE"

echo "Building $APP_NAME $VERSION for Intel..."
swift_build "$INTEL_TRIPLE"

if [[ ! -f "$ICON_FILE" ]]; then
    "$ROOT_DIR/script/generate_app_icon.py"
fi

mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp -f "$INFO_PLIST" "$CONTENTS_DIR/Info.plist"
cp -f "$ICON_FILE" "$RESOURCES_DIR/AppIcon.icns"
printf "APPL????" > "$CONTENTS_DIR/PkgInfo"

echo "Creating universal binary..."
lipo -create "$ARM_BINARY" "$INTEL_BINARY" -output "$APP_BINARY"
chmod +x "$APP_BINARY"
lipo -info "$APP_BINARY"

identity="${CODESIGN_IDENTITY:-}"
if [[ -z "$identity" ]]; then
    identity="$(security find-identity -p codesigning -v 2>/dev/null | awk -F '"' '/Developer ID Application/ { print $2; exit }')"
fi

sign_app() {
    local app_path="$1"

    xattr -cr "$app_path"

    if [[ -n "$identity" ]]; then
        codesign --force --sign "$identity" --options runtime --timestamp "$app_path"
    else
        codesign --force --sign - "$app_path"
    fi

    codesign --verify --deep --strict --verbose=2 "$app_path"
}

if [[ -n "$identity" ]]; then
    signing_label="$identity"
    echo "Signing with Developer ID identity: $identity"
else
    signing_label="ad-hoc"
    echo "No Developer ID identity found. Ad-hoc signing for local distribution."
fi

sign_app "$APP_BUNDLE"

echo "Creating zip..."
mkdir -p "$ZIP_STAGING_DIR"
ditto --norsrc --noextattr --noqtn --noacl --noclone "$APP_BUNDLE" "$ZIP_STAGING_DIR/$APP_NAME.app"
sign_app "$ZIP_STAGING_DIR/$APP_NAME.app"
(
    cd "$ZIP_STAGING_DIR"
    ditto -c -k --norsrc --noextattr --noqtn --noacl --keepParent "$APP_NAME.app" "$ZIP_PATH"
)

echo "Creating DMG..."
mkdir -p "$DMG_STAGING_DIR"
ditto --norsrc --noextattr --noqtn --noacl --noclone "$APP_BUNDLE" "$DMG_STAGING_DIR/$APP_NAME.app"
sign_app "$DMG_STAGING_DIR/$APP_NAME.app"
ln -s /Applications "$DMG_STAGING_DIR/Applications"
hdiutil create \
    -volname "$APP_NAME" \
    -srcfolder "$DMG_STAGING_DIR" \
    -format UDZO \
    -ov \
    "$DMG_PATH"

if [[ "$signing_label" != "ad-hoc" ]]; then
    codesign --force --sign "$identity" --timestamp "$DMG_PATH"
fi

if [[ "$NOTARIZE" == "1" ]]; then
    if [[ "$signing_label" == "ad-hoc" ]]; then
        echo "Notarization requires a Developer ID Application signing identity." >&2
        exit 2
    fi

    echo "Submitting DMG for notarization..."
    if [[ -n "${NOTARY_PROFILE:-}" ]]; then
        xcrun notarytool submit "$DMG_PATH" --keychain-profile "$NOTARY_PROFILE" --wait
    elif [[ -n "${APPLE_ID:-}" && -n "${APPLE_TEAM_ID:-}" && -n "${APPLE_APP_PASSWORD:-}" ]]; then
        xcrun notarytool submit "$DMG_PATH" \
            --apple-id "$APPLE_ID" \
            --team-id "$APPLE_TEAM_ID" \
            --password "$APPLE_APP_PASSWORD" \
            --wait
    else
        echo "Set NOTARY_PROFILE or APPLE_ID, APPLE_TEAM_ID, and APPLE_APP_PASSWORD." >&2
        exit 2
    fi

    echo "Stapling notarization ticket..."
    xcrun stapler staple "$DMG_PATH"
    xcrun stapler validate "$DMG_PATH"
fi

shasum -a 256 "$ZIP_PATH" "$DMG_PATH" > "$ARTIFACT_DIR/SHA256SUMS.txt"

cat <<SUMMARY

Release built.
Signing: $signing_label
Notarized: $([[ "$NOTARIZE" == "1" ]] && echo "yes" || echo "no")
Staged app: $APP_BUNDLE
Zip: $ZIP_PATH
DMG: $DMG_PATH
Checksums: $ARTIFACT_DIR/SHA256SUMS.txt

Note: ad-hoc signed builds are double-clickable after local copy, but downloaded
artifacts may still trigger Gatekeeper warnings. For public distribution, sign
with a Developer ID Application certificate and notarize the final artifact.
SUMMARY
