import Foundation

enum LiquidInkPattern {
    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        // The high end has roughly three times Hypernova's maximum ribbon frequency.
        let detail = -0.5 + context.complexity * 5.4
        return PrismsPattern.hypernova(x: input.point.x - 0.5, y: input.point.y - 0.5,
                                       phase: context.phase, detail: detail,
                                       symmetry: context.symmetry, variation: context.variation, ink: true)
    }
}
