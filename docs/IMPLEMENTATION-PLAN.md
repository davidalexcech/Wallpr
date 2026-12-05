# Wallpr implementation plan

## Next up

**Finish Gradient acceptance.** Start with the first open item the current system can verify in the [acceptance checklist](#acceptance-checklist). Choose one new generator after the checklist passes. The [prototype style catalog](../checklists/PYTHON-MIGRATION.md#style-research-for-future-generators) is a reference for that choice.

## Implemented

- [x] Generate reproducible Linear, Radial, and Angular gradients with Random or fixed shape selection.
- [x] Edit shape handles and color stops on the canvas. Add, remove, reorder, recolor, and flip stops. Apply one of 13 editable palettes.
- [x] Adjust brightness, color, and grain. Lock each value for regeneration. Undo and redo edits and generation, with each drag grouped as one edit.
- [x] Generate a new wallpaper, replace colors, or vary the same colors. Route cross-generator changes through a test fixture.
- [x] Preview MacBook Pro, iPhone, and both iPad orientations. Show center crops and select export dimensions with **Use This Size**.
- [x] Export sRGB PNG and JPEG at preset or custom sizes. Render from a snapshot, support cancellation, and replace confirmed destinations atomically.
- [x] Resume the active wallpaper, save editable library copies, and browse legacy history in read-only mode.
- [x] Add keyboard nudging for color stops, finer steps with **Option**, VoiceOver actions for shape handles, and export announcements in 0.2.1.

## Acceptance checklist

- [x] Exercise fixed seeds, stop and palette editing, generation actions, locks, undo and redo, and persistence with automated tests.
- [x] Compare device crops with matching full-size renders and review seed batches at Mac, phone, and tablet proportions.
- [x] Verify PNG/JPEG profiles and dimensions, cancellation, unchanged files after a failed overwrite, and a 6K export during editing.
- [x] Build locally on Apple silicon and verify the [0.2.0 tagged CI package](https://github.com/davidalexcech/Wallpr/actions/runs/47434686018).
- [ ] In the live app, verify keyboard focus and fine stop movement, VoiceOver actions and export announcements, and the native Save panel through save, cancellation, and overwrite confirmation.
- [ ] On macOS 14, launch from a clean install. Edit all three shapes with palette presets and custom colors, save a library copy, and continue editing after relaunch.

## Feature map

| Area | Start with | More detail |
| --- | --- | --- |
| Gradient and color | [Gradient](../Wallpr-Mac/Gradient/) | [Palettes](#palettes) |
| Canvas, controls, and undo | [Editor](../Wallpr-Mac/Editor/) | [Acceptance checklist](#acceptance-checklist) |
| Generation actions | [WallpaperGeneration.swift](../Wallpr-Mac/Composition/WallpaperGeneration.swift) | [Action behavior](#action-behavior) |
| Previews and output size | [WallpaperSize.swift](../Wallpr-Mac/Composition/WallpaperSize.swift) | [Device sizes](#device-sizes) |
| Export | [Export](../Wallpr-Mac/Export/) | [Export contract](#export-contract) |
| Library and legacy import | [Library](../Wallpr-Mac/Library/) | [Legacy reference](../checklists/PYTHON-MIGRATION.md) |

## Action behavior

| Action | Result |
| --- | --- |
| **New Wallpaper** (⌘R) | Rolls a new palette, arrangement, and unlocked Look values. Keeps a fixed shape selection, locks, and export preferences. |
| **New Colors** | Samples a compatible palette to the current stop count. Keeps shape, positions, and Look values. |
| **New Variation** | Changes the seed, geometry, and spacing while keeping the exact colors and their order. Random mode can choose another shape. |
| **Flip Colors** | Reverses the color order at the existing stop positions. |
| **Same Colors, Different Generator** | Becomes available when a compatible second generator ships. Keeps the swatches and their order, supported locks, and export preferences. |

## Palettes

- **Tonal** — Silver, Blue, Amber
- **Contrasting pairs** — Blue & Orange, Violet & Yellow, Turquoise & Coral, Green & Magenta
- **Split complements** — Twilight, Green Tea
- **Four colors** — Fire & Ice, Galactic Dust
- **Added pairs** — Mulberry & Lime (`#5A2287` → `#B8E45C`), Rosewood & Mint (`#8A3A65` → `#97E8CA`)

Presets copy colors into editable stops. Keep the original palette IDs for legacy history. Review thumbnails and full-size ramps when changing the collection.

## Device sizes

| Device | Width × height |
| --- | --- |
| 14-inch MacBook Pro (M4) | 3024 × 1964 [Apple specifications](https://support.apple.com/en-asia/121552) |
| iPhone 16 Pro | 1206 × 2622 [Apple specifications](https://support.apple.com/en-us/121031) |
| 11-inch iPad Air (M4) | 1640 × 2360 or 2360 × 1640 [Apple specifications](https://support.apple.com/en-us/126471) |

Previews and exports share the same center crop and rendering path. Device frames and guides belong to the editor view.

## Export contract

Keep the native Save panel, sRGB PNG/JPEG, device and square presets, and custom dimensions up to 8192 pixels per side. Export reads an immutable composition snapshot. Lossless WebP is optional once an encoder passes verification.
