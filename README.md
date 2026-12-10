<p align="center"><img src="docs/assets/wallpr-icon.png" width="180" alt="Wallpr app icon showing a MacBook and paintbrush"></p>

<h1 align="center">Wallpr</h1>
<p align="center"><strong>A wallpaper studio for Mac.</strong></p>
<p align="center">
  <a href="https://github.com/davidalexcech/Wallpr/releases">Releases</a>
  · <a href="CHANGELOG.md">Changelog</a>
  · <a href="https://github.com/davidalexcech/Wallpr/actions">Builds</a>
</p>

Wallpr is a native wallpaper studio for Apple silicon Macs. Choose a generator, adjust the artwork on the canvas, and export an image for your display. The generator sidebar marks experimental styles with a Beta label. Dichroic Film and the space generators use their own colors rather than the editable palette. The Earth and planet textures include attribution and license information: [Earth](Wallpr-Mac/Resources/EARTH-ATTRIBUTION.txt) · [Planets](Wallpr-Mac/Resources/PLANET-ATTRIBUTION.txt).

## Wallpaper studio

The latest published release is [Wallpr 1.4](docs/releases/v1.4.md). The current source is prepared for the [1.5 draft](docs/releases/v1.5.md).

1. Choose a generator in the sidebar and use **New Wallpaper** (⌘R). The Appearance inspector contains generator styles, colors where applicable, and Look adjustments. Prisms has Waves and Hypernova styles and uses its own spectrum.
2. Use **Shape & Edit** to adjust gradient geometry, paint editable Bend strokes, or select object layers. Aurora curtains, Glass Arcs, Magnetic Fields poles, planets, and Earth support individual object editing; other effects use whole-artwork transforms.
3. Preview a device crop or select its export size. Choose **Export…** (⌘S) for PNG, JPEG, or HEIF, or **Library → Save to Library…** for an editable copy.

History records generated snapshots automatically. The History and Library sidebar tabs let you search, filter, sort, and reopen wallpapers without leaving the canvas. The Library window also supports renaming, duplication, deletion, showing the library file in Finder, and exporting a backup.

The 6144 × 6144 canvas is cropped centrally for non-square exports and device previews. The active wallpaper, generation history, named library entries, and editable Bend strokes are stored locally. In Look, Default retains the palette, while Dark and Light gently shift its luminance. Complexity, Blur, Grain, and Symmetry can be locked during generation.

## Download and compatibility

The preview targets Apple silicon Macs running macOS 14 or later. Each release describes its verification and signing status. The macOS app comes in a ZIP with a matching SHA-256 checksum. [GitHub Releases](https://github.com/davidalexcech/Wallpr/releases)

## Project documentation

- Navigate the source and understand state, rendering, storage, and export. [Code guide](docs/ARCHITECTURE.md)
- See outstanding verification, refinements, and future work. [Implementation plan](docs/IMPLEMENTATION-PLAN.md)
- Build, test, or prepare a release. [Build recipe](.agents/skills/macos-build-test/SKILL.md) · [Release checklist](checklists/RELEASE.md)
