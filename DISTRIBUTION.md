# Distribution

NekoBar is distributed as a normal macOS `.app` bundle named `NekoBar.app`.
Keep the app name and bundle identifier stable:

```text
App bundle: NekoBar.app
Bundle identifier: com.nekobar.app
```

That stable identity is what lets macOS treat future builds as updates to the
same installed app instead of unrelated apps. It also keeps `UserDefaults`
settings, such as the selected pet, in the same preferences domain across
updates.

## Xcode Archive

Open `NekoBar.xcodeproj`, select the `NekoBar` scheme, then use Product >
Archive for the standard Xcode release flow. The app target uses the same
`Sources/NekoBar/Resources/Info.plist` and the same bundle identifier as the
scripted release path.

`LSUIElement` is set to `true`, so the app runs as a menu bar agent without a
Dock icon or app switcher entry. This does not hide the app from users: the
bundle remains a normal Finder-launchable application that should be installed
in `/Applications`.

## Scripted Release

Use the release packaging script to build a double-clickable macOS app and user-facing archives:

```sh
./script/package_release.sh
```

The script creates:

- `NekoBar-<version>-universal.zip`
- `NekoBar-<version>-universal.dmg`
- `SHA256SUMS.txt`

Release outputs are written under:

```text
dist/releases/
```

The app bundle is staged in a temporary directory during packaging, then embedded into the zip and DMG. Keeping the signed `.app` payload out of the workspace avoids File Provider/Finder metadata from invalidating strict code-signing checks.

## Signing

If a Developer ID Application certificate is installed, the script auto-detects it and signs the app with hardened runtime enabled. You can also select one explicitly:

```sh
CODESIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" ./script/package_release.sh
```

If no Developer ID identity is available, the script uses ad-hoc signing. That is enough for local testing and direct copying between Macs, but it is not enough for frictionless public downloads.

## Public Release Requirement

For most users to download and open NekoBar without Gatekeeper workarounds, the final release should be:

1. Signed with a Developer ID Application certificate.
2. Built with hardened runtime.
3. Submitted to Apple notarization.
4. Stapled after notarization succeeds.

This workspace currently has no valid Developer ID signing identity, so the generated release artifacts are ad-hoc signed.

## Notarization

After installing a Developer ID Application certificate, build and notarize the public DMG with either a notarytool keychain profile:

```sh
CODESIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE="notary-profile-name" \
./script/package_release.sh --notarize
```

Or Apple ID credentials:

```sh
CODESIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
APPLE_ID="apple-id@example.com" \
APPLE_TEAM_ID="TEAMID" \
APPLE_APP_PASSWORD="app-specific-password" \
./script/package_release.sh --notarize
```
