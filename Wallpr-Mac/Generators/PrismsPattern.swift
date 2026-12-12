import Foundation

enum PrismsPattern {
    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        let x = input.point.x - 0.5, y = input.point.y - 0.5
        let phase = context.phase, detail = context.complexity
        switch context.prismStyle {
        case .waves:
            let angle = context.variation.x * 2 * .pi
            let u = x * cos(angle) - y * sin(angle), v = x * sin(angle) + y * cos(angle)
            let natural = v + (0.12 + context.variation.y * 0.20) * sin(u * (3 + context.variation.z * 3) + phase) + 0.08 * sin(u * 9 - v * 3)
            let fold = natural * (1 - context.symmetry) + hypot(x, y) * context.symmetry
            let gleam = exp(-abs(fold + 0.12 * sin(u * 3 - phase)) * 20)
            return PatternSample(value: 0.48 + 0.48 * sin(fold * (3.3 + detail * 2) + u * 1.8 + phase),
                                 highlight: gleam * 0.28, shadow: 0.12 + 0.22 * (0.5 + 0.5 * sin(u * 4 - v * 3)))
        case .wavyLines:
            let field = y * 1.8 + 0.28 * sin(x * (5 + detail * 4) + phase) * (1 - 0.5 * context.symmetry) + 0.12 * sin(y * 10 - phase)
            let band = abs(sin(field * (5 + detail * 3) + phase))
            return PatternSample(value: 0.5 + field * 0.55 + 0.15 * sin(x * 4 - y * 3),
                                 highlight: pow(max(0, 1 - band), 18) * 0.55,
                                 shadow: 0.88 - pow(max(0, 1 - band), 1.4) * 0.78)
        case .hypernova:
            return hypernova(x: x, y: y, phase: phase, detail: detail, symmetry: context.symmetry, variation: context.variation)
        }
    }

    static func hypernova(x: Double, y: Double, phase: Double, detail: Double, symmetry: Double, variation: SIMD4<Double>, ink: Bool = false) -> PatternSample {
        let warp = 1 - 0.65 * symmetry
        let angle = variation.x * 2 * .pi
        let scale = 1.8 + 1.8 * variation.y
        var u = (x * cos(angle) - y * sin(angle) + (variation.z - 0.5) * 0.45) * scale
        var v = (x * sin(angle) + y * cos(angle) + (variation.w - 0.5) * 0.45) * scale
        for i in 0..<4 {
            let f = Double(i)
            let strength = ink ? 0.38 + 0.14 * min(detail, 1) : 0.45 + detail * 0.18
            let nextU = u + warp * strength * sin(v * (1.4 + variation.z * 0.9 + f * 0.25) + phase + f)
            let nextV = v + warp * strength * sin(u * (1.6 + variation.w * 1.0 + f * 0.20) - phase * 0.7 - f)
            u = nextU
            v = nextV
        }
        let flow = u * (0.35 + variation.z * 0.8) + v * (0.22 + variation.w * 0.8) +
            (0.18 + variation.y * 0.4) * sin(u * 2.4 - v * 1.3 + phase)
        let ribbons = sin(flow * (3.3 + detail * 3.5) + phase)
        if ink {
            // Sharper pigment boundaries retain the same warped ribbon structure.
            return PatternSample(value: 0.5 + 0.5 * tanh(ribbons * 1.8) / tanh(1.8))
        }
        return PatternSample(value: 0.50 + 0.40 * ribbons + 0.06 * sin(v * 2.5 + phase))
    }
}
