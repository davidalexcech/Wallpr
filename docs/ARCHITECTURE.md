# Wallpr code guide

[WallprApp](../Wallpr-Mac/WallprApp.swift) opens the editor and the read-only legacy history browser as separate windows.

## Find the code

| Task | Entry point | Regression checks |
| --- | --- | --- |
| Window, toolbar, and canvas | [ContentView](../Wallpr-Mac/ContentView.swift) → [EditorCanvas](../Wallpr-Mac/Editor/EditorCanvas.swift) | [WallpaperEditing](../Tests/WallpaperEditing.swift) and the [hands-on checks](IMPLEMENTATION-PLAN.md#live-acceptance-checks) |
| State, undo, and generation | [WallpaperEditor](../Wallpr-Mac/Editor/WallpaperEditor.swift) → [WallpaperGeneration](../Wallpr-Mac/Composition/WallpaperGeneration.swift) | [WallpaperEditing](../Tests/WallpaperEditing.swift) |
| Gradient pixels and device previews | [GradientRenderer](../Wallpr-Mac/Gradient/GradientRenderer.swift) and [WallpaperSize](../Wallpr-Mac/Composition/WallpaperSize.swift) | [GradientGeneration](../Tests/GradientGeneration.swift) |
| Export | [WallpaperExportSession and save panel](../Wallpr-Mac/Export/WallpaperExportPanel.swift) → [WallpaperExporter](../Wallpr-Mac/Export/WallpaperExporter.swift) | [WallpaperExportChecks](../Tests/WallpaperExportChecks.swift) |
| Saved wallpapers and legacy history | [WallpaperLibrary](../Wallpr-Mac/Library/WallpaperLibrary.swift) and [LegacyHistory](../Wallpr-Mac/LegacyHistory.swift) | [WallpaperEditing](../Tests/WallpaperEditing.swift) and [HistoryParity](../Tests/HistoryParity.swift) |

## State and edits

Each editor window owns a main-actor `WallpaperEditor`. Route edits through `change` for validation, undo, and autosave. Pair `beginInteraction` with `endInteraction` on completion, cancellation, and view removal. A drag updates the live preview and registers one undo snapshot when it ends.

[WallpaperComposition](../Wallpr-Mac/Composition/WallpaperComposition.swift) stores resolved geometry and ordered color stops alongside the seed. Undo, library opens, and relaunch restore these values directly. Preserve stop IDs when moving or recoloring a stop. A [preset](../Wallpr-Mac/Gradient/GradientPalette.swift) copies its swatches into editable stops.

**New Colors** keeps stop positions and geometry. **New Variation** keeps exact colors in order. **New Wallpaper** keeps the generator, a fixed shape selection, locked Look values, and export settings. Selecting a generator in the sidebar preserves the colors, Look values, and export settings. `checkGenerationActions` covers these boundaries.

## Rendering and export

Geometry uses coordinates measured from the top left of the 6144 × 6144 square reference canvas. Device previews and non-square exports crop it centrally. Changing from the earlier MacBook-shaped canvas can reframe saved artwork. A viewport selects a centered crop. The raster width and height control sampling resolution independently of the crop, so a low-resolution preview and its full-size export use the same framing.

[GradientPreview](../Wallpr-Mac/Gradient/GradientPreview.swift) keys its background task on the render request, cancels superseded work, and checks cancellation before applying the image. Keep device frames and shape handles in the SwiftUI view layer. Preserve the shared renderer for previews, thumbnails, and export.

Gradient uses a smooth, monotone color ramp and extends its end colors. Its shape controls are shown only for Gradient. Waves has Flowing, Soft, and Layered styles: Flowing adds fine ridges, Soft omits them, and Layered selects distinct editable color stops for hard bands. Contours draws isolines of a seeded two-dimensional height field with stronger index lines; Flowing uses smoothly blended elevations, Layered cycles palette colors at contour lines, and Layered (Legacy) preserves the earlier broad elevation bands. Symmetry blends the terrain toward a centered radial field instead of reflecting a half-map. Non-gradient generators ignore the saved gradient geometry, including for older designs, and use their own seeded patterns. Both use the shared palette and Look settings; only Waves applies axis warps. Patterned generators repeat ramp colors by reflection. Blur applies a Gaussian blur scaled to the viewport and output resolution; grain is applied afterward. Up to eight editable Bend points apply local displacements. Light and Dark remap palette luminance; opening older brightness-based designs selects a tone and can change their appearance.

Aurora uses a seeded, folded luminous curtain; Orbits uses elliptical rings and highlights. Both use the same gradient geometry, palette, Look and Bend settings. Symmetry reduces the Aurora sweep and makes the Orbits more circular. These native interpretations await visual and performance verification against the prototype.

Prisms adds angular facets and a highlighted ridge; Liquid Ink uses a seeded swirl and ribbons; Light Caustics combines two oscillating fields with bright interference lines. Complexity changes their detail, while symmetry reduces their directional distortion. They share the same editable payload and await visual and performance verification.

Liquid Metal adds warped reflections and glare, and Dichroic Film uses curved color bands and sheen. They are native interpretations sharing the same payload and controls, not pixel-equivalent transfers of the Python styles.

Export captures the composition when it opens the Save panel. PNG is lossless; JPEG and HEIF use Image I/O lossy encoding. The chosen size and format complete that request. The worker writes to a staging directory on the destination volume, checks cancellation before installation, and installs the completed image with an atomic rename. Creation at a new path uses an exclusive rename to protect a destination that appears during export. HEIF encoding requires access to the system encoder; a restricted sandbox can prevent the command-line regression test from encoding it.

Layered Paper renders stacked bands with cut-edge shadows; Magnetic Fields draws lines around a pair of poles. Both use the shared palette and shape, with complexity and symmetry affecting their patterns. They await live visual and performance review.

Glass Arcs renders translucent-looking overlapping rims. The three space styles share a deterministic artwork-space star field; Planets & Stars adds one to three seeded bodies, and Earth from Orbit uses a procedural surface rather than a geographic texture. These are initial interpretations: the prototype's editable individual objects, geographic Earth imagery, and creation-complexity rules are not implemented. They await visual and performance review.

## Saved data

The library actor serializes file work within the app. It writes versioned JSON under the sandbox’s Application Support folder. `wallpaper-library.json` holds named snapshots and `active-wallpaper.json` holds the latest draft. [WallpaperDrafts](../Wallpr-Mac/Library/WallpaperDrafts.swift) coalesces rapid saves, and the app delegate drains pending writes on normal quit.

Keep old field defaults and version checks when changing the schema. Prototype history has a separate read-only decoder and retains its original catalog indices. [Legacy data and fixtures](../checklists/PYTHON-MIGRATION.md#reproduce-the-baseline)

Version 1 remains in use for Gradient-only data without HEIF or new Look settings. A library or draft containing Waves or HEIF uses at least version 2. Contours, tone, blur, complexity, symmetry, or their locks require version 3. A custom Bend requires version 4; multiple bends require version 5. Aurora, Orbits, Prisms, Liquid Ink, and Light Caustics require version 6; Liquid Metal and Dichroic Film require version 7. Older builds reject newer archives rather than silently misinterpreting them; Layered Paper and Magnetic Fields require version 8. Glass Arcs and the space styles require version 9. Non-default Waves styles require version 10; old compositions default to Flowing. Layered (Legacy) retains the original version 11 identifier; the new Layered style requires version 12. Older compositions without a contour style default to Flowing. Current builds read versions 1–12 and refuse unknown versions.

## Adding a generator

All current generators share the gradient payload in `WallpaperComposition` and the generation catalog. Extend the payload, decoder, and renderer together when introducing a generator with different data. Exercise it through the sidebar, shared generation actions, save and reopen, preview, and export. Use fixtures to check old archives and color compatibility.
