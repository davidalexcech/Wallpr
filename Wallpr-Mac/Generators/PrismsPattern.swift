import Foundation

enum PrismsPattern {
    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        let x = input.point.x - 0.5, y = input.point.y - 0.5
        let phase = context.phase, detail = context.complexity
        switch context.prismStyle {
        case .waves:
            let field = y * 1.8 + 0.28 * sin(x * (5 + detail * 4) + phase) * (1 - 0.5 * context.symmetry) + 0.12 * sin(y * 10 - phase)
            let band = abs(sin(field * (5 + detail * 3) + phase))
            return PatternSample(value: 0.5 + field * 0.55 + 0.15 * sin(x * 4 - y * 3),
                                 highlight: pow(max(0, 1 - band), 18) * 0.55,
                                 shadow: 0.88 - pow(max(0, 1 - band), 1.4) * 0.78)
        case .hypernova:
            return hypernova(x: x, y: y, phase: phase, detail: detail, symmetry: context.symmetry)
        }
    }

    static func hypernova(x: Double, y: Double, phase: Double, detail: Double, symmetry: Double, ink: Bool = false) -> PatternSample {
        let warp = 1 - 0.65 * symmetry
        var u = x * 2.8, v = y * 2.8
        for i in 0..<4 {
            let f = Double(i)
            let strength = ink ? 0.38 + 0.14 * min(detail, 1) : 0.45 + detail * 0.18
            let nextU = u + warp * strength * sin(v * (1.8 + f * 0.25) + phase + f)
            let nextV = v + warp * strength * sin(u * (2.1 + f * 0.20) - phase * 0.7 - f)
            u = nextU
            v = nextV
        }
        let flow = u * 0.70 + v * 0.52 + 0.32 * sin(u * 2.4 - v * 1.3 + phase)
        let ribbons = sin(flow * (3.3 + detail * 3.5) + phase)
        if ink {
            // Sharper pigment boundaries retain the same warped ribbon structure.
            return PatternSample(value: 0.5 + 0.5 * tanh(ribbons * 1.8) / tanh(1.8))
        }
        let contour = abs(sin(flow * (8 + 6 * detail) - phase))
        return PatternSample(value: 0.50 + 0.46 * ribbons + 0.09 * sin(v * 2.5 + phase),
                             highlight: pow(max(0, 1 - contour), 14) * 0.16, shadow: 0.10 + 0.18 * pow(contour, 4))
    }
}
