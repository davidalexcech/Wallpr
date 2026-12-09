<p align="center"><img src="docs/assets/wallpr-icon.png" width="180" alt="Wallpr app icon showing a MacBook and paintbrush"></p>

<h1 align="center">Wallpr</h1>
<p align="center"><strong>A wallpaper studio for Mac.</strong></p>
<p align="center">
  <a href="https://github.com/davidalexcech/Wallpr/releases">Releases</a>
  · <a href="CHANGELOG.md">Changelog</a>
  · <a href="https://github.com/davidalexcech/Wallpr/actions">Builds</a>
</p>

Wallpr makes editable Gradient, Waves, Contours, Aurora, Orbits, Prisms, Liquid Ink, Light Caustics, Liquid Metal, Dichroic Film, Layered Paper, Magnetic Fields, Glass Arcs, Planets & Stars, Starfield, and Earth from Orbit wallpapers. Generate a design, adjust it on the canvas, and export it at the right size for your display. Generators beyond Gradient, Waves, and Contours are marked Beta while they await review.

## Wallpaper studio preview

The latest published release is [Wallpr 1.1.0](docs/releases/v1.1.0.md). The current source is prepared for the [1.2.0 draft](docs/releases/v1.2.0.md).

1. Choose a generator in the sidebar, then **New Wallpaper** (⌘R). Use the inspector to edit colors and look. Gradient offers shape controls; Waves offers Flowing, Soft, and Layered styles, and Contours offers Flowing, Layered, and Layered (Legacy) terrain. Layered Waves and Contours use editable colors for successive bands.
2. Open **Preview** to check the crop on a MacBook Pro, iPhone, or iPad. Choose **Use This Size** to carry the device size into export.
3. Choose **Export…** (⌘S) for PNG, JPEG, or HEIF, or **Library → Save to Library…** for an editable copy. JPEG and HEIF use lossy compression.

The editor canvas represents a 6144 × 6144 square; device previews and exports use centered crops. Wallpr runs locally and restores the active wallpaper when it reopens. **Library → Legacy History…** opens the [sample history](Tests/Fixtures/history.json) or a compatible prototype history for browsing.
Use **Open Library…** to search, filter, sort, duplicate, rename, or delete saved copies. In **Look**, choose a light or dark palette and adjust Color, Grain, Complexity, Blur, and Symmetry. Symmetry changes the underlying pattern differently for each generator; grain is applied after blur. New wallpapers randomize unlocked Grain, Complexity, Blur, and Symmetry while retaining Color and tone. The export panel can swap width and height.
In **Colors**, adjust the selected stop’s position, distribute stops evenly, and search the palette presets. These changes can be undone.

Use **Bend** in the inspector to place influence points and pull nearby artwork. Add up to eight bends, select their centers on the canvas, and remove or reset them. These experimental deformations are editable, undoable, and saved with the design. Patterns continue beyond the original framing. The square canvas and revised rendering can change the framing and appearance of older wallpapers. Opening an older wallpaper also maps its former brightness to Light or Dark. Libraries and drafts using newer features use an archive version that older Wallpr builds cannot open.

## Download and compatibility

The preview targets Apple silicon Macs running macOS 14 or later. Each release describes its verification and signing status. The macOS app comes in a ZIP with a matching SHA-256 checksum. [GitHub Releases](https://github.com/davidalexcech/Wallpr/releases)

## Project documentation

- Navigate the source and understand state, rendering, storage, and export. [Code guide](docs/ARCHITECTURE.md)
- See outstanding verification, refinements, and future work. [Implementation plan](docs/IMPLEMENTATION-PLAN.md)
- Build, test, or prepare a release. [Build recipe](.agents/skills/macos-build-test/SKILL.md) · [Release checklist](checklists/RELEASE.md)
