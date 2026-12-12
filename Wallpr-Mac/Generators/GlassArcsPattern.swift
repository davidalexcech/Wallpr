import Foundation

enum GlassArcsPattern {
    // The refractive rims are composed after blur by the shared renderer.
    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        PatternSample(value: 0.18 + 0.58 * input.value)
    }

    static func distance(dx: Double, dy: Double, index: Int, phase: Double) -> Double {
        let x = abs(dx * (0.9 + Double(index % 3) * 0.17))
        let y = abs(dy * (1.0 + Double(index % 4) * 0.13))
        switch index % 4 {
        case 1: return pow(pow(x, 3.2) + pow(y, 3.2), 1 / 3.2)
        case 2: return pow(pow(x, 1.45) + pow(y, 1.45), 1 / 1.45)
        case 3: return hypot(x, y) + 0.035 * sin(atan2(dy, dx) * 3 + phase)
        default: return hypot(x, y)
        }
    }
}
