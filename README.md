<p align="center">
  <img src="docs/assets/wallpr-icon.png" width="120" alt="Wallpr app icon">
</p>

<h1 align="center">Wallpr</h1>
<p align="center"><strong>Your wallpaper. Your canvas.</strong></p>
<p align="center">A native wallpaper studio for Mac.</p>
<p align="center">
  <a href="https://github.com/davidalexcech/Wallpr/releases/latest"><strong>Download Wallpr</strong></a>
  · <a href="https://github.com/davidalexcech/Wallpr/releases">All releases</a>
  · <a href="docs/ARCHITECTURE.md">Code guide</a>
</p>

![Colorful flowing waves](docs/assets/wallpr-banner.jpg)

Explore gradients, luminous shapes and space, then make the result your own.

- Browse and search a gallery of generated wallpapers, including Orb, Waves, Glass Arcs and space scenes.
- Edit palettes, effects, brushes and supported objects on the canvas, with undo and automatic draft saving.
- Preview and frame your design for Mac, iPad and iPhone; export individually or together as PNG, JPEG or HEIF.
- Reopen generated designs from History or keep editable favorites in a local Library.

Wallpr requires an Apple silicon Mac running macOS 14 or later. See each [release](https://github.com/davidalexcech/Wallpr/releases) for its signing and installation details. Wallpapers and history stay on your Mac.

## Development

Open `Wallpr-Mac.xcodeproj` and use the **Wallpr** scheme. CI uses Xcode 27.2.

```sh
bash scripts/build-dev.sh       # ad hoc signed Debug app at build/Wallpr.app
bash scripts/test-gradient.sh   # rendering, editing, library and export
bash scripts/test-history.sh    # legacy history compatibility
bash scripts/benchmark-rendering.sh 256  # warm CPU and Metal comparison
```

The build script stores intermediates in temporary storage. Rendering checks require Metal and the system HEIF encoder; restricted environments may block them. The [code guide](docs/ARCHITECTURE.md) covers architecture and saved data, and the [release checklist](checklists/RELEASE.md) covers distribution. Texture credits are included for [planets](Wallpr-Mac/Resources/PLANET-ATTRIBUTION.txt) and [Earth](Wallpr-Mac/Resources/EARTH-ATTRIBUTION.txt).
