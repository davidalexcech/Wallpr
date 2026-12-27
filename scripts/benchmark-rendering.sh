#!/bin/bash
set -euo pipefail

cd -- "$(dirname -- "$0")/.."
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
xcrun swiftc -swift-version 6 -O -D WALLPR_TESTING -module-cache-path "$work/module-cache" \
    Wallpr-Mac/Composition/WallpaperComposition.swift Wallpr-Mac/Composition/WallpaperGeneration.swift \
    Wallpr-Mac/Composition/WallpaperSize.swift Wallpr-Mac/Gradient/GradientWallpaper.swift \
    Wallpr-Mac/Gradient/GradientGenerator.swift Wallpr-Mac/Gradient/GradientPalette.swift \
    Wallpr-Mac/Gradient/GradientRamp.swift Wallpr-Mac/Gradient/GradientRenderer.swift \
    Wallpr-Mac/Gradient/GradientGPU.swift Wallpr-Mac/Generators/*.swift \
    Wallpr-Mac/Export/WallpaperExporter.swift scripts/RenderingBenchmark.swift \
    -o "$work/rendering-benchmark"
"$work/rendering-benchmark" "$@"
