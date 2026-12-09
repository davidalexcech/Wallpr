import Foundation

enum LayeredPaperPattern {
    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        let point = input.point
        let phase = context.phase
        let complexity = context.complexity
        let symmetry = context.symmetry
        var value = input.value
        var highlight = 0.0
        var shadow = 0.0
        let spaceLight = 0.0
        let x = (point.x - 0.5) * WallpaperCanvas.aspect
        let y = point.y - 0.5
        // Each quantized band is a sheet, with a narrow shadow below its cut edge.
        let curve = y + (1 - 0.75 * symmetry) * (0.12 * sin(x * 3 + phase) +
            0.04 * complexity * sin(x * 7 - phase))
        let layers = curve * (4 + 5 * complexity) + phase / (2 * .pi)
        let edge = layers - floor(layers)
        value = 0.18 + 0.14 * floor(layers) + 0.18 * value
        shadow = 0.20 * exp(-edge * 16)
        highlight = 0.045 * exp(-edge * 35)
        return PatternSample(value: value, highlight: highlight, shadow: shadow, spaceLight: spaceLight)
    }
}
