import Foundation

enum CausticsPattern {
    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        let point = input.point
        let phase = context.phase
        let complexity = context.complexity
        let causticsFrequency = context.causticsFrequency
        let causticsDistortion = context.causticsDistortion
        let x = (point.x - 0.5) * WallpaperCanvas.aspect
        let y = point.y - 0.5
        let a = sin(x * causticsFrequency + causticsDistortion * sin(y * (3 + context.variation.x * 3) + phase) + phase)
        let b = sin(y * causticsFrequency * (0.65 + context.variation.y * 0.7) - causticsDistortion * sin(x * 4 - phase) - phase)
        let c = sin((x * 0.68 + y * 0.73) * causticsFrequency * 0.83 +
                    1.4 * sin(x * 3 - y * 2 + phase) - phase * 0.5)
        let natural = (a + b * 0.6 + c * 1.1) / 2.7
        let symmetric = cos(hypot(x, y) * causticsFrequency + 0.8 * cos(x * 4) * cos(y * 3) + phase)
        let interference = natural * (1 - context.symmetry) + symmetric * context.symmetry
        let glint = pow(max(0, 1 - abs(interference) * (3 + 5 * complexity)), 2)
        var value = 0.5 + (input.value * (1 - context.symmetry) + 0.5 * context.symmetry) * 0.25 + interference * 0.25
        var highlight = 0.0
        switch context.waveStyle {
        case .flowing:
            highlight = glint * (0.12 + 0.14 * complexity)
        case .soft:
            break
        case .layered:
            let count = context.wallpaper.stops.count
            let band = Int(floor((interference + 1) * Double(count) * 2))
            value = context.wallpaper.stops[((band % count) + count) % count].position
        }
        return PatternSample(value: value, highlight: highlight)
    }
}
