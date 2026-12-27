#!/bin/bash
set -euo pipefail

cd -- "$(dirname -- "$0")/.."
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
xcrun swiftc -swift-version 6 -O -D WALLPR_TESTING -module-cache-path "$work/module-cache" \
    Wallpr-Mac/Composition/WallpaperComposition.swift Wallpr-Mac/Composition/WallpaperGeneration.swift \
    Wallpr-Mac/Composition/WallpaperSize.swift \
    Wallpr-Mac/Gradient/GradientWallpaper.swift \
    Wallpr-Mac/Gradient/GradientGenerator.swift Wallpr-Mac/Gradient/GradientPalette.swift Wallpr-Mac/Gradient/GradientRamp.swift \
    Wallpr-Mac/Gradient/GradientRenderer.swift Wallpr-Mac/Gradient/GradientGPU.swift Wallpr-Mac/Generators/*.swift Wallpr-Mac/Editor/WallpaperEditor.swift \
    Wallpr-Mac/Export/WallpaperExporter.swift Wallpr-Mac/Library/WallpaperDrafts.swift \
    Wallpr-Mac/Library/WallpaperLibrary.swift Tests/GradientGeneration.swift Tests/WallpaperEditing.swift \
    Tests/WallpaperExportChecks.swift Tests/GradientGPUChecks.swift \
    -o "$work/gradient-generation"
"$work/gradient-generation"
