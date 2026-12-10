import Foundation

enum LiquidMetalPattern {
    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        let ink = PrismsPattern.hypernova(x: input.point.x - 0.5, y: input.point.y - 0.5,
            phase: context.phase, detail: -0.15 + context.complexity * 3.8, symmetry: context.symmetry, ink: true)
        // Quantize the flowing field into many hard reflective steps spanning the selected palette.
        let steps = 12.0 + (context.complexity * 32).rounded()
        let level = floor((0...1).clamping(ink.value) * steps) / steps
        let ridge = 1 - abs(2 * (ink.value * steps - floor(ink.value * steps)) - 1)
        return PatternSample(value: level, highlight: pow(max(0, ridge), 12) * 0.08)
    }
}
