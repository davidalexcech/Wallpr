# Wallpr code guide

Wallpr is a native macOS wallpaper editor. `WallprApp` opens the editor and optional History and Library windows; each editor window owns a `WallpaperEditor`. The canvas is the editing surface, and the sidebar contains the generator gallery, history and library.

## Find the code

| Area | Entry points | Checks |
| --- | --- | --- |
| Window, gallery and canvas | `ContentView`, `EditorCanvas` | `Tests/WallpaperEditing.swift` |
| State, undo and generation | `WallpaperEditor`, `WallpaperGeneration` | `Tests/WallpaperEditing.swift` |
| Generators and palettes | `Generators/`, `GradientGenerator`, `GradientPalette` | `Tests/GradientGeneration.swift`, `Tests/GradientGPUChecks.swift` |
| Rendering and previews | `GradientRenderer`, `GradientGPU`, `GradientPreview` | `Tests/GradientGeneration.swift`, `Tests/GradientGPUChecks.swift` |
| Export | `WallpaperExportPanel`, `WallpaperExporter` | `Tests/WallpaperExportChecks.swift` |
| Library, drafts and history | `WallpaperLibrary`, `WallpaperDrafts` | `Tests/WallpaperEditing.swift` |

## Editing and generation

Route changes through `WallpaperEditor.change` for validation, undo and autosave. Pair `beginInteraction` and `endInteraction` for continuous edits. The gallery holds deterministic candidate snapshots; selecting a card opens that exact design, and generating or completing an edit refreshes the round. The gallery searches generator names and categories. Palette browsing can filter and preview colors without committing a change.

The editor canvas can be zoomed with the controls or a trackpad pinch and scrolled independently of artwork framing and export. Linear gradient handles determine direction; the color ramp spans the reference canvas along that direction.

Natural Scenery is an experimental procedural illustration generator with mountain, desert, coast, waterfall, Yosemite River, Big Sur Sea Arches and Golden Foothills presets. Its scene and feature settings are saved with the composition; random mode chooses a coherent preset deterministically from the generation seed. Fixed presets and feature settings are retained on regeneration. Sunrise, day, sunset and night are saved as scene settings and control the sky, celestial light, clouds and ambient terrain color; documents without a time of day default to day. Random scene regeneration and preset changes retain time of day and style. The optional `NatureOptions.style` defaults to Oil Painting for older compositions. Oil Painting adds brush marks. Photorealistic reshapes rock silhouettes and groves, shades snow and vegetation by relief, and approximates reflections of forest, cliffs and sky with wave distortion. These are procedural approximations without ray tracing. Simple uses smoother silhouettes, fewer material layers and broader areas of color. Metal reads the style index from metadata slot 19 in `NatureStyle.allCases` order. The sun rises on the right, reaches a higher position during the day, and sets on the left; maximum symmetry mirrors the complete scene. Symmetry pairs terrain and cloud noise before computing silhouettes, blends opposite tree cell parameters and cliff profiles, and adjusts the reach of opposing headlands. Both sides evolve without folding the canvas. The light source and waterfall move toward the center independently so each remains a single feature. Mountain silhouettes use seeded multi-scale ridges with elevation-dependent snow, granite domes, forest and directional light. The coast has overlapping headlands, a marine horizon, shoals and breaking surf. Yosemite River adds steep granite walls and a winding channel, Big Sur adds wave-cut arches, and Golden Foothills uses rolling grassland and low groves. These are fictional landscapes inspired by California. Metal slot 17 follows NatureScene.allCases order. Saved compositions use scene names and retain the resolved preset, though procedural detail may change between renderer versions. The waterfall has a cliff, falling water, mist and pool; foreground trees sample neighboring cells to avoid cutting branches at cell edges. Pigment marks use artwork-space coordinates and remain stable across output sizes. CPU and Metal implementations share the same scene semantics; if the Metal implementation cannot load, rendering falls back to CPU. `NatureCompute.metal.txt` is compiled together with the shared Metal renderer, and its absence or compilation failure must not disable Metal for other generators.

New Colors retains geometry and stop positions; New Variation retains colors; New Wallpaper retains the selected generator, locked Look values and export settings. A composition stores resolved geometry and stop identities, so undo, reopening and relaunch do not regenerate it. Supported generators expose individually editable Aurora curtains, paper sheets, magnetic poles, planets and Earth; the others use whole-artwork transforms. Planet creation uses the current Complexity setting: a second body appears at 43 and a third is possible at 79 for eligible seeds. Each planet model can appear only once; later Complexity changes do not replace edited objects. Generated planet diameters preserve the ordering of real diameters with a visibility floor; subsequent manual resizing remains unrestricted. The Moon is an editable body and Earth from Orbit has a Moon toggle. The starfield style is stored with the composition and defaults to Starfield for older saved documents.

## Rendering and export

The shared renderer uses a 6144 × 6144 reference canvas. Device previews and exports use centered crops and independent saved fittings. Mac exports at 6144 × 6144, iPad at 2360 × 2360, and iPhone in portrait; custom exports support sides up to 8192 pixels. PNG, JPEG and HEIF are available. Individual and batch exports snapshot the composition, render away from the main actor, stage output on the destination volume and install it atomically. Completed files remain if a later batch item fails or is canceled.

`GradientPreview` cancels stale work, displays a responsive preview, and refines on Metal when available. Thumbnails use a bounded cache and at most two concurrent renders. Metal compute supports built-in patterns, transforms, objects and brush strokes; unsupported requests and failures fall back to the CPU renderer. Blur uses Core Image and grain is applied afterward. CPU and GPU floating-point results can differ slightly. `bash scripts/benchmark-rendering.sh [size]` measures warm CPU and GPU renders; results depend on the machine and do not measure energy or peak memory.

## Saved data

The library actor serializes versioned JSON in the app's Application Support directory: `wallpaper-library.json`, `generation-history.json` and `active-wallpaper.json`. Draft writes are coalesced, queued history entries are written in batches, and pending writes are drained on normal quit. Library and history support search, filters and sorting; saved entries can be renamed, duplicated, deleted or backed up.

Current builds write and read archive version 23 only. Older or unreadable stores prompt the user to create new data; with confirmation, each affected file is moved to a uniquely named backup before a replacement is created. Stores from newer versions are left untouched. Library backups can be restored after validation and explicit replacement confirmation; they contain the library only, not history or the active draft. Saved compositions must refer to a currently supported generator.

## Extending generators

Register a stable, unique ID and its metadata in `WallpaperGeneration.definitions`. A patterned generator implements `PatternSampler`; the shared renderer handles crop, framing, palette interpolation, blur, grain and image creation. Keep sampling deterministic and avoid per-pixel allocation. Add a Metal implementation in `GradientCompute.metal.txt` or intentionally use the CPU fallback, and check parity, cancellation, preview and export. Version incompatible saved payload changes and test rejection, undo and round trips. This is an internal extension boundary, not a third-party plugin API.

For a proposed community extension format, see [Community generators](COMMUNITY-GENERATORS.md).

Run `bash scripts/test-gradient.sh` for rendering, editing, library and export changes. Use `bash scripts/build-dev.sh` for an ad hoc signed development app. See the [release checklist](../checklists/RELEASE.md) for distribution verification.
