import Foundation

enum GlassArcsPattern {
    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        var glass = 0.0, rim = 0.0
        func arc(dx: Double, dy: Double, radius: Double, index: Int) {
            let shape = index % 4
            let x = abs(dx * (0.9 + Double(index % 3) * 0.17))
            let y = abs(dy * (1.0 + Double(index % 4) * 0.13))
            // Superellipses create rounded rectangles and diamonds as well as ellipses.
            let distance: Double
            switch shape {
            case 1: distance = pow(pow(x, 3.2) + pow(y, 3.2), 1 / 3.2)
            case 2: distance = pow(pow(x, 1.45) + pow(y, 1.45), 1 / 1.45)
            case 3: distance = hypot(x, y) + 0.035 * sin(atan2(dy, dx) * 3 + context.phase)
            default: distance = hypot(x, y)
            }
            let edge = abs(distance - radius)
            let strength = index < 4 ? 1.0 : (0...1).clamping(context.complexity * 14 - Double(index - 4))
            // The strongest pane wins, avoiding additive color jumps where edges cross.
            glass = max(glass, strength * max(0, 1 - edge * 5) * 0.14)
            rim = max(rim, strength * exp(-edge * 65) * 0.28)
        }
        if let objects = context.objects {
            for layer in objects where layer.object.kind == .glassArc {
                let (dx, dy) = layer.local(input.point)
                arc(dx: dx, dy: dy, radius: layer.object.radius, index: layer.object.variant)
            }
        }
        return PatternSample(value: 0.18 + 0.58 * input.value + glass, highlight: rim)
    }
}
