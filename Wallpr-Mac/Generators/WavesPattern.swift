import Foundation

enum WavesPattern {
    // Axis offsets are separable, allowing the renderer to calculate them per row and column.
    static func verticalOffset(x: Double, canvasWidth: Double, canvasHeight: Double,
                               phase: Double, complexity: Double) -> Double {
        let angle = x / canvasWidth * 2 * .pi + phase * 0.7
        return canvasHeight * ((0.06 + complexity * 0.06) * sin(angle) +
                               complexity * 0.022 * sin(angle * 2 - phase))
    }

    static func horizontalOffset(y: Double, canvasWidth: Double, canvasHeight: Double,
                                 phase: Double, complexity: Double) -> Double {
        let angle = y / canvasHeight * 2 * .pi + phase
        return canvasWidth * ((0.12 + complexity * 0.12) * sin(angle) +
                              complexity * 0.035 * sin(angle * 2 + phase))
    }

    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        let point = input.point
        let wallpaper = context.wallpaper
        let phase = context.phase
        let complexity = context.complexity
        let waveStyle = context.waveStyle
        var value = input.value
        var highlight = 0.0
        let shadow = 0.0
        let spaceLight = 0.0
        // Broad, overlapping ribbons extend beyond the canvas instead of ending at its edges.
        let angle = point.x * 2 * .pi + phase * 0.7
        let curve = (0.06 + complexity * 0.06) * sin(angle) +
            complexity * 0.022 * sin(angle * 2 - phase)
        let flow = point.y + curve * 2.8 + 0.12 * value +
            0.055 * sin(point.y * 2 * .pi + phase)
        let turn = flow * (1.3 + complexity * 0.8) + phase / (2 * .pi)
        let ridge = sin(turn * 2 * .pi)
        value = 0.5 + 0.5 * ridge
        switch waveStyle {
        case .flowing:
            let edge = max(0, 1 - abs(ridge) * 7)
            highlight = edge * edge * 0.13
        case .soft:
            break
        case .layered:
            // Each band uses a complete editable color stop, including additional stops.
            let band = Int(floor(turn * Double(wallpaper.stops.count)))
            let count = wallpaper.stops.count
            let index = ((band % count) + count) % count
            value = wallpaper.stops[index].position
        }
        return PatternSample(value: value, highlight: highlight, shadow: shadow, spaceLight: spaceLight)
    }
}
