import Foundation

/// A broad vertical color field with soft, slowly changing cloud-like contours.
enum SoftHorizonPattern {
    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        let crop = context.shapeCrop
        let x = (input.point.x - 0.5) / crop.z
        let y = (input.point.y - 0.5) / crop.w
        let v = context.variation
        let phase = v.x * 2 * Double.pi
        let secondPhase = v.y * 2 * Double.pi
        let frequency = 3.3 + context.complexity * 1.2
        func contour(_ x: Double) -> Double {
            let broad = sin(x * frequency + y * 0.7 + phase)
            let secondary = sin(x * 6.8 - y * 1.1 + secondPhase)
            let drift = sin(x * 2.2 - y * 1.6 + v.z * 2 * .pi)
            return broad * 0.22 + secondary * (0.05 + context.complexity * 0.04) + drift * 0.10
        }
        let natural = contour(x)
        let balanced = (natural + contour(-x)) * 0.5
        let wave = natural + (balanced - natural) * context.symmetry
        let centerX = (v.z - 0.5) * 0.6 * (1 - context.symmetry)
        let centerY = (v.w - 0.5) * 0.30
        func cloud(_ x: Double) -> Double {
            let dx = x - centerX, dy = y - centerY
            return exp(-(dx * dx / 0.13 + dy * dy / 0.20))
        }
        let naturalCloud = cloud(x)
        let balancedCloud = (naturalCloud + cloud(-x)) * 0.5
        let haze = naturalCloud + (balancedCloud - naturalCloud) * context.symmetry
        func secondCloud(_ x: Double) -> Double {
            let dx = x + (v.y - 0.5) * 0.75, dy = y + 0.22 + (v.x - 0.5) * 0.3
            return exp(-(dx * dx / 0.065 + dy * dy / 0.16))
        }
        let second = secondCloud(x)
        let balancedSecond = (second + secondCloud(-x)) * 0.5
        let secondHaze = second + (balancedSecond - second) * context.symmetry
        let field = 0.5 - (y + wave) * 0.95 + (haze - 0.35) * (0.34 + 0.10 * context.complexity)
                    - (secondHaze - 0.25) * (0.30 + 0.08 * context.complexity)
        let t = (0...1).clamping((field + 0.10) / 1.20)
        return PatternSample(value: t * t * (3 - 2 * t))
    }
}
