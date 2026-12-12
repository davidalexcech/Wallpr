import Foundation

enum LiquidMetalPattern {
    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        let ink = PrismsPattern.hypernova(x: input.point.x - 0.5, y: input.point.y - 0.5,
            phase: context.phase, detail: -0.15 + context.complexity * 3.8, symmetry: context.symmetry, variation: context.variation, ink: true)
        // Discrete palette sheets follow the same warped pigment field as Liquid Ink.
        let bands = Double(context.wallpaper.stops.count) * (2 + (context.complexity * 5).rounded())
        let position = (0...1).clamping(ink.value) * bands
        let index = Int(floor(position)) % context.wallpaper.stops.count
        let edge = min(position - floor(position), 1 - (position - floor(position)))
        return PatternSample(value: context.wallpaper.stops[index].position,
                             highlight: exp(-edge * 45) * 0.12, shadow: exp(-edge * 18) * 0.10)
    }
}
