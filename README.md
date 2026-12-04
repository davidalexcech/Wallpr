# Wallpr

Wallpr is a native macOS port of **Gradient Studio 1.6**, a desktop app for creating abstract and space wallpapers. The first milestone, **v0.1.0**, opens Gradient Studio history in a SwiftUI app.

## Open your Gradient Studio history

1. Build and run the **Wallpr** scheme in Xcode.
2. Select **Open History…** or press **⌘O**.
3. Choose `history.json` in `~/Library/Application Support/Gradient Studio/`. In the file picker, press **⇧⌘G** to enter the folder.
4. Select a variant to inspect its style, palette, settings, composition edits, and export settings.

To try the app without an existing library, open [the sample history](Tests/Fixtures/history.json). Wallpr reads the chosen file in place. Keep Gradient Studio for rendering, editing and exporting wallpapers during the migration.

## Build and verify

The Xcode project uses Xcode 27.2. The preview targets Apple silicon with a macOS 14 deployment target. Local checks currently run on macOS 27.2.1.

```sh
bash scripts/test-history.sh
xcodebuild -project Wallpr-Mac.xcodeproj -scheme Wallpr \
  -configuration Release -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath build CODE_SIGN_IDENTITY=- build
```

The test compares Swift imports with fixtures captured from the original Python code. Wallpr itself uses Apple frameworks and builds without Python packages.

## Project and releases

- [Migration checklist and workflow priorities](checklists/PYTHON-MIGRATION.md)
- [Changelog](CHANGELOG.md)
- [v0.1.0 release notes](docs/releases/v0.1.0.md)
- [GitHub setup](checklists/GITHUB-SETUP.md) and [release checklist](checklists/RELEASE.md)

GitHub Actions runs the importer tests and builds the app on pull requests and pushes to `main`. Version tags also produce a ZIP and SHA-256 checksum for release review.
