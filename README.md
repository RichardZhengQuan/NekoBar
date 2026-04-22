# NekoBar

NekoBar is a tiny macOS menu bar pet stage. It creates one compact horizontal `NSStatusItem` strip with crisp monochrome digital pets that adapt to the menu bar appearance.

## Install

Download the latest release DMG from GitHub, open it, then drag `NekoBar.app`
to `/Applications`.

## Build and Run

Open `NekoBar.xcodeproj` in Xcode and run the `NekoBar` scheme for the
standard macOS app workflow. For quick command-line iteration, use the
project-local script:

```sh
./script/build_and_run.sh
```

Useful modes:

```sh
./script/build_and_run.sh --build-only
./script/build_and_run.sh --verify
./script/build_and_run.sh --logs
./script/build_and_run.sh --telemetry
./script/build_and_run.sh --debug
```

The script stages the app bundle at:

```text
dist/NekoBar.app
```

## Tests

```sh
swift test
```

## Package a Release

To create a double-clickable app bundle plus zip and DMG artifacts:

```sh
./script/package_release.sh
```

Release artifacts are written under `dist/releases/`. See `DISTRIBUTION.md` for signing and notarization notes.

The distributable app identity is intentionally stable:

```text
Bundle identifier: com.nekobar.app
Installed app name: NekoBar.app
```

Future builds should keep both values unchanged so replacing `NekoBar.app` in
`/Applications` updates the existing install and preserves app defaults.

## App Icon

The app icon is generated from `script/generate_app_icon.py` into `Sources/NekoBar/Resources/AppIcon.icns`.

## MVP Behavior

- Creates a wider public-API AppKit menu bar stage with `NSStatusBar` and `NSStatusItem`.
- Draws monochrome digital pets programmatically on a small pixel grid.
- Offers Cat, Dog, Rabbit, Fox, Panda, Bird, Hamster, Bear, Otter, Red Panda, Duck, Owl, Shiba, Corgi, and Deer from the lightweight Pets submenu.
- Moves pets horizontally inside the stage so they can walk, hop, turn, stretch, and react without looking like a static app icon.
- Renders pets white on dark menu bars and black on light menu bars.
- Keeps the selected pet animated by default, while automatically reducing animation intensity when macOS Reduce Motion is enabled.
- Provides a minimal menu for quick pet switching, Launch at Login, About, and Quit.
- Runs as an agent app using `LSUIElement`, so it appears in the menu bar but not the Dock.
- Keeps optional screen-position awareness private to the pet controller so future poses can react near the notch without reserving menu bar width.

## License

NekoBar is open source under the MIT License. See `LICENSE`.
