# Wallpr architecture

Swift 6, macOS 14+, Apple silicon. Open `Wallpr-Mac.xcodeproj` and select the Wallpr scheme. The app uses Apple frameworks only.

## Find the code

| Area | Entry points | Checks |
| --- | --- | --- |
| Window and navigation | `ContentView`, `UI/StudioControls`, `UI/GeneratorGallery` | Manual UI checks below |
| Canvas and gestures | `EditorCanvas`, `CanvasHandles`, `UI/CanvasDock` | Manual UI checks, `Tests/WallpaperEditing.swift` |
| Inspector | `GeneratorControls`, `LayerPanel`, `GradientColors`, `WallpaperLook` | `Tests/WallpaperEditing.swift` |
| State, undo and generation | `WallpaperEditor`, `WallpaperGeneration` | `Tests/WallpaperEditing.swift` |
| Generators and palettes | `Generators/`, `GradientGenerator`, `GradientPalette` | `Tests/GradientGeneration.swift`, `Tests/GradientGPUChecks.swift` |
| Rendering and previews | `GradientRenderer`, `GradientGPU`, `GradientPreview` | `Tests/GradientGeneration.swift`, `Tests/GradientGPUChecks.swift` |
| Export | `WallpaperExportPanel`, `WallpaperExporter` | `Tests/WallpaperExportChecks.swift` |
| Library, drafts and history | `WallpaperLibrary`, `WallpaperDrafts` | `Tests/WallpaperEditing.swift` |

## Editing and generation

Each editor window owns a main-actor `WallpaperEditor`. Its sendable `WallpaperComposition` stores resolved colors, geometry, objects and device settings. Route edits through `change` and pair `beginInteraction` with `endInteraction` for one undo step per gesture. Selecting a gallery card commits its exact snapshot. The gallery refreshes after generation or a completed edit.

## Rendering and export

- `GradientPreview` cancels superseded work. Thumbnails share two render slots and a 64-entry cache. The canvas requests drafts up to 640 px during editing and 1024 px otherwise. After 300 ms, Metal can refine to display size in 256 px steps, capped at the viewport. Failure to refine preserves the draft.
- `GradientRenderer` samples a 6144 × 6144 reference canvas. Picker colors, including Display P3, convert to sRGB. Ramps interpolate in linear light. Seeded dithering precedes 8-bit quantization. Blur uses Core Image, followed by grain and the selected overlay. Automatic rendering falls back to CPU when Metal is unavailable.
- Metal checks cancellation between tiles. The texture cache publishes read-only inputs under a lock. Glass Panes draws into shared Metal storage. Log categories under `com.davidalexcech.wallpr` include Metal, Preview, Export and Library.
- Export snapshots are independent of zoom and preview tasks. `fitted(for:)` applies device framing and look overrides. The panel captures the approved file identity. A worker renders and encodes at the [requested size](USER-GUIDE.md#export-sizes), then checks the destination before atomic installation. Batch jobs release temporary images between files and preserve completed files on cancellation.

## Saved data

The `WallpaperLibrary` actor writes version 23 JSON atomically under Application Support/Wallpr. The three stores are `wallpaper-library.json`, `generation-history.json` and `active-wallpaper.json`. `WallpaperDrafts` coalesces edits, batches history and flushes pending writes on normal quit. Library backups contain named entries only. Recovery moves older or invalid stores to unique backups after confirmation. Newer versions are protected from reset and restore.

## Extending generators

Register a stable ID in `WallpaperGeneration.definitions` and implement a sendable `PatternSampler`. Keep CPU and Metal geometry consistent, including device crops. Test fixed seeds, slider endpoints, cancellation and exports. Keep retired IDs renderable. See [generator notes](GENERATOR-NOTES.md).

## Verification

Run the [project checks](../AGENTS.md#checks). Both local configurations stage and verify one ad hoc signed `build/Wallpr.app`. For warm rendering medians use `bash scripts/benchmark-rendering.sh 1024`. Compare identical sizes and hardware.

### Manual UI checks

Check light and dark appearances, Reduce Motion, keyboard focus and [shortcuts](USER-GUIDE.md#keyboard-shortcuts). Compare a gallery card with its canvas, then compare the portrait preview with a full-size export. Inspect near-black gradients, grain and glass edges at 100%. Cancel a batch mid-export and check the destination.
