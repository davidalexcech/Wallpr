![An illuminated ribbon shifting from apricot and pink to violet and electric blue](docs/assets/wallpr-banner.jpg)

<h1 align="center">Wallpr</h1>
<p align="center"><strong>A wallpaper studio for Mac.</strong></p>
<p align="center">
  <a href="https://github.com/davidalexcech/Wallpr/releases">Releases</a>
  · <a href="CHANGELOG.md">Changelog</a>
  · <a href="https://github.com/davidalexcech/Wallpr/actions">Builds</a>
</p>

Wallpr is a standalone macOS app for making abstract wallpapers. Generate a gradient, shape it on the canvas, and export it at the right size for your display.

## Gradient Studio preview

**Wallpr 0.2.0** opens with an editable gradient. Try **New Wallpaper**, drag the shape handles, and use **Colors** to swap or flip the palette. The **Preview** menu shows how the wallpaper fits a MacBook Pro, iPhone, or iPad. Use **Export…** (⌘S) for PNG or JPEG and **Save to Library…** for an editable copy.

Wallpr runs locally. **Library → Legacy History…** opens the [included sample](Tests/Fixtures/history.json) or a history file from the earlier Gradient Studio prototype in a read-only browser.

## Releases

Each release page lists what’s new and which Macs the build targets. Under **Assets**, the macOS ZIP contains `Wallpr.app`. The matching `.sha256` file is for verifying the ZIP. GitHub Actions builds and checks the package for each version tag.

[Visit GitHub Releases](https://github.com/davidalexcech/Wallpr/releases)

## Build from source

Open `Wallpr-Mac.xcodeproj` in Xcode 27.2 and run the **Wallpr** scheme. Run `bash scripts/test-gradient.sh` for generation, editing, export, and library checks and `bash scripts/test-history.sh` for the legacy importer.
