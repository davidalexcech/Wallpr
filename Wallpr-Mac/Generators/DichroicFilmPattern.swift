import Foundation

enum DichroicFilmPattern {
    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        let point = input.point
        let phase = context.phase
        let complexity = context.complexity
        let symmetry = context.symmetry
        var value = input.value
        var highlight = 0.0
        let shadow = 0.0
        let spaceLight = 0.0
        let x = (point.x - 0.5) * WallpaperCanvas.aspect
        let y = point.y - 0.5
        let curve = y + 0.3 * sin(x * 3 + phase) * (1 - 0.7 * symmetry)
        let bands = sin(curve * (8 + 12 * complexity) + 2 * value + phase)
        let sheen = max(0, 1 - abs(curve) * 2)
        value = 0.5 + 0.32 * bands + 0.16 * (value - 0.5)
        highlight = sheen * (0.08 + 0.1 * complexity * max(0, bands))
        return PatternSample(value: value, highlight: highlight, shadow: shadow, spaceLight: spaceLight)
    }
}
