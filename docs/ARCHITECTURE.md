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
| Library, drafts and history | `WallpaperLibrary`, `WallpaperDrafts`, `LegacyHistory` | `Tests/WallpaperEditing.swift`, `Tests/HistoryParity.swift` |

## Editing and generation

Route changes through `WallpaperEditor.change` for validation, undo and autosave. Pair `beginInteraction` and `endInteraction` for continuous edits. The gallery holds deterministic candidate snapshots; selecting a card opens that exact design, and generating or completing an edit refreshes the round. The gallery searches generator names and categories. Palette browsing can filter and preview colors without committing a change.

New Colors retains geometry and stop positions; New Variation retains colors; New Wallpaper retains the selected generator, locked Look values and export settings. A composition stores resolved geometry and stop identities, so undo, reopening and relaunch do not regenerate it. Supported generators expose individually editable Aurora curtains, paper sheets, glass arcs, magnetic poles, planets and Earth; the others use whole-artwork transforms. Planet creation uses the current Complexity setting: a second body appears at 43 and a third is possible at 79 for eligible seeds. Later Complexity changes do not replace edited objects. Older compositions without stored objects retain their seed-based layout.

## Rendering and export

The shared renderer uses a 6144 × 6144 reference canvas. Device previews and exports use centered crops and independent saved fittings. Mac exports at 6144 × 6144, iPad at 2360 × 2360, and iPhone in portrait; custom exports support sides up to 8192 pixels. PNG, JPEG and HEIF are available. Individual and batch exports snapshot the composition, render away from the main actor, stage output on the destination volume and install it atomically. Completed files remain if a later batch item fails or is canceled.

`GradientPreview` cancels stale work, displays a responsive preview, and refines on Metal when available. Thumbnails use a bounded cache and at most two concurrent renders. Metal compute supports built-in patterns, transforms, bends, objects and brush strokes; unsupported requests and failures fall back to the CPU renderer. Blur uses Core Image and grain is applied afterward. CPU and GPU floating-point results can differ slightly. `bash scripts/benchmark-rendering.sh [size]` measures warm CPU and GPU renders; results depend on the machine and do not measure energy or peak memory.

## Saved data

The library actor serializes versioned JSON in the app's Application Support directory: `wallpaper-library.json`, `generation-history.json` and `active-wallpaper.json`. Draft writes are coalesced, queued history entries are written in batches, and pending writes are drained on normal quit. Library and history support search, filters and sorting; saved entries can be renamed, duplicated, deleted or backed up. The legacy prototype decoder and sanitized fixtures remain, but there is no legacy import interface.

Current builds read archive versions 1–21 and reject unsupported versions. Version 19 protects device fittings and Prism Wavy Lines, 20 protects palette-filter tone semantics, and 21 protects Orb and the expanded grain response. Older versions protect earlier generator and editing features. Preserve existing identifiers, decoding defaults and saved object layouts; add a new version when older builds cannot safely interpret a change.

## Extending generators

Register a stable, unique ID and its metadata in `WallpaperGeneration.definitions`. A patterned generator implements `PatternSampler`; the shared renderer handles crop, framing, bends, palette interpolation, blur, grain and image creation. Keep sampling deterministic and avoid per-pixel allocation. Add a Metal implementation in `GradientCompute.metal.txt` or intentionally use the CPU fallback, and check parity, cancellation, preview and export. Version any new saved payload and test older archives, undo and round trips. This is an internal extension boundary, not a third-party plugin API.

Run `bash scripts/test-gradient.sh` for rendering, editing, library and export changes and `bash scripts/test-history.sh` for legacy decoding. Use `bash scripts/build-dev.sh` for an ad hoc signed development app. See the [release checklist](../checklists/RELEASE.md) for distribution verification and the [prototype reference](../checklists/PYTHON-MIGRATION.md) for historical behavior.
