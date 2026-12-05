![An illuminated ribbon shifting from apricot and pink to violet and electric blue](docs/assets/wallpr-banner.jpg)

<h1 align="center">Wallpr</h1>
<p align="center"><strong>A wallpaper studio for Mac.</strong></p>
<p align="center">
  <a href="https://github.com/davidalexcech/Wallpr/releases">Releases</a>
  · <a href="CHANGELOG.md">Changelog</a>
  · <a href="https://github.com/davidalexcech/Wallpr/actions">Builds</a>
</p>

Wallpr makes editable gradient wallpapers. Generate a design, adjust it on the canvas, and export it at the right size for your display.

## Gradient Studio preview

The current source builds [Wallpr 0.2.1](docs/releases/v0.2.1.md).

1. Choose **New Wallpaper** (⌘R). Use **Edit Shape**, **Colors**, and **Look** to make it your own.
2. Open **Preview** to check the crop on a MacBook Pro, iPhone, or iPad. Choose **Use This Size** to carry the device size into export.
3. Choose **Export…** (⌘S) for PNG or JPEG, or **Library → Save to Library…** for an editable copy.

Wallpr runs locally and restores the active wallpaper when it reopens. **Library → Legacy History…** opens the [sample history](Tests/Fixtures/history.json) or a compatible prototype history for browsing.

## Download and compatibility

The preview targets Apple silicon Macs running macOS 14 or later. Each release describes its verification and signing status. The macOS app comes in a ZIP with a matching SHA-256 checksum. [GitHub Releases](https://github.com/davidalexcech/Wallpr/releases)

## Project documentation

The [implementation plan](docs/IMPLEMENTATION-PLAN.md) tracks completed features, acceptance checks, and the next task. The [agent guide](AGENTS.md) points to the relevant source and checks. The [release checklist](checklists/RELEASE.md) covers packaging and distribution.

To build from source, open `Wallpr-Mac.xcodeproj` in Xcode 27.2 and run the **Wallpr** scheme. [Build and test commands](.agents/skills/macos-build-test/SKILL.md)
