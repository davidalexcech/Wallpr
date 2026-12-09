import Foundation

enum LiquidInkPattern {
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
        let radius = hypot(x, y)
        let swirl = (0.5 + complexity * 2.2) * exp(-radius * 1.8) * (1 - 0.7 * symmetry)
        let flow = x * cos(swirl) - y * sin(swirl) +
            0.12 * sin(y * (6 + complexity * 8) + phase)
        value = 0.5 + 0.45 * sin(flow * (4 + 5 * complexity) + phase + value)
        highlight = 0.05 * complexity * max(0, sin(flow * 18 + phase))
        return PatternSample(value: value, highlight: highlight, shadow: shadow, spaceLight: spaceLight)
    }
}
