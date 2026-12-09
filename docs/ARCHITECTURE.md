# Wallpr code guide

[WallprApp](../Wallpr-Mac/WallprApp.swift) opens the editor, generation history, and saved library as separate windows.

## Find the code

| Task | Entry point | Regression checks |
| --- | --- | --- |
| Window, toolbar, and canvas | [ContentView](../Wallpr-Mac/ContentView.swift) → [EditorCanvas](../Wallpr-Mac/Editor/EditorCanvas.swift) | [WallpaperEditing](../Tests/WallpaperEditing.swift) and the [hands-on checks](IMPLEMENTATION-PLAN.md#live-acceptance-checks) |
| State, undo, and generation | [WallpaperEditor](../Wallpr-Mac/Editor/WallpaperEditor.swift) → [WallpaperGeneration](../Wallpr-Mac/Composition/WallpaperGeneration.swift) | [WallpaperEditing](../Tests/WallpaperEditing.swift) |
| Generator catalog and patterns | [WallpaperGeneration](../Wallpr-Mac/Composition/WallpaperGeneration.swift) and [Generators](../Wallpr-Mac/Generators) | [WallpaperEditing](../Tests/WallpaperEditing.swift) and [GradientGeneration](../Tests/GradientGeneration.swift) |
| Shared rendering and device previews | [GradientRenderer](../Wallpr-Mac/Gradient/GradientRenderer.swift) and [WallpaperSize](../Wallpr-Mac/Composition/WallpaperSize.swift) | [GradientGeneration](../Tests/GradientGeneration.swift) |
| Export | [WallpaperExportSession and save panel](../Wallpr-Mac/Export/WallpaperExportPanel.swift) → [WallpaperExporter](../Wallpr-Mac/Export/WallpaperExporter.swift) | [WallpaperExportChecks](../Tests/WallpaperExportChecks.swift) |
| Saved wallpapers and legacy history | [WallpaperLibrary](../Wallpr-Mac/Library/WallpaperLibrary.swift), [WallpaperHistoryView](../Wallpr-Mac/Library/WallpaperHistoryView.swift), and [LegacyHistory](../Wallpr-Mac/LegacyHistory.swift) | [WallpaperEditing](../Tests/WallpaperEditing.swift) and [HistoryParity](../Tests/HistoryParity.swift) |

## State and edits

Each editor window owns a main-actor `WallpaperEditor`. Route edits through `change` for validation, undo, and autosave. Pair `beginInteraction` with `endInteraction` on completion, cancellation, and view removal. A drag updates the live preview and registers one undo snapshot when it ends.

[WallpaperComposition](../Wallpr-Mac/Composition/WallpaperComposition.swift) stores resolved geometry and ordered color stops alongside the seed. Undo, library opens, and relaunch restore these values directly. Preserve stop IDs when moving or recoloring a stop. A [preset](../Wallpr-Mac/Gradient/GradientPalette.swift) copies its swatches into editable stops.

**New Colors** keeps stop positions and geometry. **New Variation** keeps exact colors in order. **New Wallpaper** keeps the generator, a fixed shape selection, locked Look values, and export settings. Selecting a generator in the sidebar preserves the colors, Look values, and export settings. `checkGenerationActions` covers these boundaries.

## Rendering and export

Geometry uses coordinates measured from the top left of the 6144 × 6144 square reference canvas. Device previews and non-square exports crop it centrally. Changing from the earlier MacBook-shaped canvas can reframe saved artwork. A viewport selects a centered crop. The raster width and height control sampling resolution independently of the crop, so a low-resolution preview and its full-size export use the same framing.

[GradientPreview](../Wallpr-Mac/Gradient/GradientPreview.swift) keys its background task on the render request, cancels superseded work, and checks cancellation before applying the image. Keep device frames and shape handles in the SwiftUI view layer. Preserve the shared renderer for previews, thumbnails, and export.

Gradient uses a smooth, monotone color ramp and extends its end colors. Its shape controls are shown only for Gradient. Waves has Flowing, Soft, and Layered styles: Flowing adds fine ridges, Soft omits them, and Layered selects distinct editable color stops for hard bands. Contours draws isolines of a seeded two-dimensional height field with stronger index lines; Flowing uses smoothly blended elevations, Layered cycles palette colors at contour lines, and Layered (Legacy) preserves the earlier broad elevation bands. Symmetry blends the terrain toward a centered radial field instead of reflecting a half-map. Non-gradient generators ignore the saved gradient geometry, including for older designs, and use their own seeded patterns. Both use the shared palette and Look settings; only Waves applies axis warps. Patterned generators repeat ramp colors by reflection. Blur applies a Gaussian blur scaled to the viewport and output resolution using a Metal-backed Core Image context when available, with a CPU fallback; grain is applied afterward. Pattern generation itself remains on the CPU. Older designs retain their Bend points. The Bend Brush records editable strokes with per-stroke size and strength, and renders the same displacement in previews and exports. The artwork transform handles move, rotate, and scale the complete composition; Aurora curtains, Glass Arcs, magnetic poles, planets and Earth have separately selectable object layers with visibility and transform controls. Other generators still use continuous effects without individual object layers. Default preserves the selected palette. Light and Dark shift the chosen palette’s luminance by a common amount while keeping values in gamut; saturated colors may lose chroma at the gamut boundary.

Aurora uses editable seeded luminous curtains with palette-colored light and complexity-controlled filaments. Its background remains fixed when curtains move, and symmetry reduces the sweep. Orbits has been removed from the generator catalog.

Prism uses a fixed diffraction spectrum with Waves and Hypernova styles, independent of the selected palette. Hypernova uses warped spectral ribbons; Liquid Ink uses a seeded swirl and ribbons; Light Caustics combines two oscillating fields with bright interference lines. Complexity changes their detail, while symmetry reduces their directional distortion. They share the same editable payload and await visual and performance verification.

Liquid Metal adds warped reflections and glare, and Dichroic Film uses curved color bands and sheen. They are native interpretations sharing the same payload and controls, not pixel-equivalent transfers of the Python styles.

Export captures the composition when it opens the Save panel. PNG is lossless; JPEG and HEIF use Image I/O lossy encoding. The chosen size and format complete that request. The worker writes to a staging directory on the destination volume, checks cancellation before installation, and installs the completed image with an atomic rename. Creation at a new path uses an exclusive rename to protect a destination that appears during export. HEIF encoding requires access to the system encoder; a restricted sandbox can prevent the command-line regression test from encoding it.

Layered Paper renders stacked bands with cut-edge shadows; Magnetic Fields draws lines around a pair of poles. Both use the shared palette and shape, with complexity and symmetry affecting their patterns. They await live visual and performance review.

Glass Arcs renders translucent-looking overlapping rims. The three space styles share a deterministic artwork-space star field; Planets & Stars adds one to three seeded bodies, and Earth from Orbit uses a procedural surface rather than a geographic texture. These are initial interpretations: the prototype's editable individual objects, geographic Earth imagery, and creation-complexity rules are not implemented. They await visual and performance review.

## Saved data

The library actor serializes file work within the app. It writes versioned JSON under the sandbox’s Application Support folder. `wallpaper-library.json` holds named snapshots, `generation-history.json` records generated compositions, and `active-wallpaper.json` holds the latest draft. The sidebar History and Library tabs reopen snapshots and support search, generator and shape filters and sorting. The library also supports saved-item management, revealing its file in Finder, and exporting a backup. [WallpaperDrafts](../Wallpr-Mac/Library/WallpaperDrafts.swift) coalesces rapid saves, and the app delegate drains pending writes on normal quit.

Keep old field defaults and version checks when changing the schema. The legacy prototype history decoder remains available and retains its original catalog indices; the old browser has been removed. [Legacy data and fixtures](../checklists/PYTHON-MIGRATION.md#reproduce-the-baseline)

Version 1 remains in use for Gradient-only data without HEIF or new Look settings. A library or draft containing Waves or HEIF uses at least version 2. Contours, tone, blur, complexity, symmetry, or their locks require version 3. A custom Bend requires version 4; multiple bends require version 5. Aurora, Orbits, Prisms, Liquid Ink, and Light Caustics require version 6; Liquid Metal and Dichroic Film require version 7. Older builds reject newer archives rather than silently misinterpreting them; Layered Paper and Magnetic Fields require version 8. Glass Arcs and the space styles require version 9. Non-default Waves styles require version 10; old compositions default to Flowing. Layered (Legacy) retains the original version 11 identifier; the new Layered style requires version 12. Older compositions without a contour style default to Flowing. Version 13 stores brush strokes and the revised Light and Dark tone modes; earlier Dark values decode as Default. Version 14 stores editable generator objects with stable identities, transforms, order and visibility; compositions without object data retain the legacy renderer until object editing is enabled. Current builds read versions 1–14 and refuse unknown versions.

## Adding a generator

Built-in generators are compiled Swift code. [WallpaperGeneration.definitions](../Wallpr-Mac/Composition/WallpaperGeneration.swift) is the ordered catalog for stable IDs, display names, sidebar symbols, Beta labels, minimum archive versions, and pattern samplers. The sidebar, library filter, generation actions, and archive version selection consume this catalog. Never reuse or rename a saved ID. An unknown ID retains the existing fallback rendering and name so older data is not rejected merely because the generator is unavailable.

Each patterned generator implements a `PatternSampler` in [Generators](../Wallpr-Mac/Generators). `PatternInput` carries an artwork-space point and the base palette position; `PatternContext` holds the wallpaper, seed-derived phase, Look values, styles, and sampling dimensions fixed for the render. Return a `PatternSample` with a palette position and optional lighting contributions. Sampling must be deterministic and independent of SwiftUI; the renderer calls it for each pixel, so avoid allocation and unnecessary per-pixel setup. The shared renderer owns crop, framing, bends, palette interpolation, tone, grain, blur, cancellation, and image creation. It resolves the sampler once per render. Gradient uses the shared projection instead of a pattern sampler. Waves also has a separable coordinate warp computed per row and column before bends; the space styles share one sampler implementation.

To add a built-in pattern with the current shared payload:

1. Add its sampler in `Generators`, and register a unique stable ID, name, symbol, Beta status, minimum archive version, and sampler in the catalog. Catalog order is sidebar order. Update the supported archive version and migration rules if older builds cannot interpret the new ID or data.
2. Add focused tests for the pattern's deterministic output and controls. Exercise switching, generation actions, save and reopen, preview, and export; use fixtures for old archives and color compatibility. Run `bash scripts/test-gradient.sh` and build the app.
3. If the generator needs its own editable data or controls, design a versioned composition payload and decoding defaults, plus editor, undo, rendering, and migration behavior. The current sampler contract and shared gradient payload do not yet provide those capabilities.

This is an internal extension boundary, not a loader or a public plugin API. Loading third-party scripts, isolation, permissions, and a stable external interface are future design work.
