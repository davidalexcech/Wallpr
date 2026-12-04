![An illuminated ribbon shifting from apricot and pink to violet and electric blue](docs/assets/wallpr-banner.jpg)

<h1 align="center">Wallpr</h1>
<p align="center"><strong>A wallpaper studio for Mac.</strong></p>
<p align="center">
  <a href="https://github.com/davidalexcech/Wallpr/releases">Releases</a>
  · <a href="CHANGELOG.md">Changelog</a>
  · <a href="https://github.com/davidalexcech/Wallpr/actions">Builds</a>
</p>

Wallpr is a standalone macOS app for making abstract wallpapers. The goal is to create a composition, make it your own with color and texture, and export it at the right size for your display.

## The first preview

**Wallpr 0.1.0** lets you browse saved compositions and inspect their palettes, seeds, adjustments, and export settings. Open the [included sample](Tests/Fixtures/history.json) from **Open History…** to try it. Wallpaper generation and image export are planned for a later preview.

Wallpr is built in SwiftUI. The app runs locally and reads the file you choose without modifying it.

## Releases

Each release page lists what’s new and which Macs the build targets. Under **Assets**, the macOS ZIP contains `Wallpr.app`. The matching `.sha256` file is for verifying the ZIP. GitHub Actions builds and checks the package for each version tag.

[Visit GitHub Releases](https://github.com/davidalexcech/Wallpr/releases)

## Build from source

Open `Wallpr-Mac.xcodeproj` in Xcode 27.2 and run the **Wallpr** scheme. Run `bash scripts/test-history.sh` to check the history importer.
