<p align="center">
  <img src="Wallpr-Mac/Assets.xcassets/AppIcon.appiconset/icon-1024.png" width="144" alt="Wallpr app icon">
</p>

<h1 align="center">Wallpr</h1>
<p align="center"><strong>Your wallpaper. Your canvas.</strong></p>
<p align="center">A native wallpaper studio for Mac.</p>
<p align="center">
  <a href="https://github.com/davidalexcech/Wallpr/releases/latest"><strong>Download Wallpr</strong></a>
  · <a href="https://github.com/davidalexcech/Wallpr/releases">All releases</a>
</p>

Create gradients, flowing shapes, light effects and space scenes on a square 6K canvas.

- **Discover** new designs and variations with a click.
- **Create** with colors, effects, brushes and editable objects.
- **Preview** your wallpaper on Mac, iPad and iPhone, with framing for each device.
- **Keep and share** favorites in your local library, or export them as PNG, JPEG or HEIF.

Wallpr runs on **Apple silicon Macs with macOS 14 or later**. Your library, history and draft stay on your Mac.

## Make your first wallpaper

Choose a thumbnail in **Generators**. Use **New Variation** to keep the colors and try a different layout. Use **New Colors** to keep the layout and explore another palette.

Press **⇧⌘S** to save an editable copy or **⌘S** to open export options. Wallpr converts Display P3 input to sRGB and exports tagged sRGB images. Custom dimensions can reach 8192 pixels per side.

[Compare all generators](docs/GENERATORS.md) · [Explore the editor and keyboard shortcuts](docs/USER-GUIDE.md) · [Compare export sizes](docs/USER-GUIDE.md#export-sizes)

[![Wallpr editor with a warm gradient, generator previews and color controls](docs/assets/wallpr-editor.png)](docs/USER-GUIDE.md)

## Get Wallpr

Download the latest app from [GitHub Releases](https://github.com/davidalexcech/Wallpr/releases/latest), open the disk image, and drag Wallpr into Applications. You can also install it with Homebrew:

```sh
brew tap davidalexcech/wallpr https://github.com/davidalexcech/Wallpr
brew install --cask davidalexcech/wallpr/wallpr
```

Check the release notes for signing details. macOS may block builds that aren’t notarized. Back up your library before switching to an older version, as older versions may not open newer wallpaper formats.

To update a Homebrew installation:

```sh
brew update
brew upgrade --cask davidalexcech/wallpr/wallpr
```

Planet textures and Earth imagery are credited in the [planet](Wallpr-Mac/Resources/PLANET-ATTRIBUTION.txt) and [Earth](Wallpr-Mac/Resources/EARTH-ATTRIBUTION.txt) notices.
