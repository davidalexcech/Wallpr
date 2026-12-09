import Foundation

enum LiquidMetalPattern {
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
        let warp = sin(y * 5 + phase) * (0.18 + complexity * 0.12) * (1 - 0.7 * symmetry)
        let reflection = sin((x + warp) * (8 + complexity * 8) + value * 2 + phase)
        let secondary = sin(y * 9 - x * 4 + phase) * complexity * 0.12
        value = 0.5 + 0.38 * reflection + secondary
        let glare = max(0, reflection)
        highlight = glare * glare * glare * (0.18 + complexity * 0.1)
        return PatternSample(value: value, highlight: highlight, shadow: shadow, spaceLight: spaceLight)
    }
}
