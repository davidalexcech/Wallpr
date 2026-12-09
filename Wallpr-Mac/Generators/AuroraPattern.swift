import Foundation

enum AuroraPattern {
    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        let phase = context.phase
        let detail = context.complexity
        func curtain(_ x: Double, _ y: Double) -> (primary: Double, secondary: Double, color: Double) {
            let sweep = y + 0.22 * sin(x * 3.5 + phase) * (1 - 0.75 * context.symmetry)
            let folds = sin(x * (10 + 22 * detail) + phase + sweep * 5)
            let ripples = sin(x * (23 + 35 * detail) - phase * 0.6)
            let center = sweep + 0.035 * detail * folds
            let envelope = exp(-center * center * (35 + 20 * detail))
            let filamentPhase = x * (35 + 65 * detail) + phase + 1.4 * sin(x * 13 + phase)
            let filaments = pow(0.5 + 0.5 * sin(filamentPhase), 5)
            let rays = 0.45 + 0.23 * (0.5 + 0.5 * folds) + detail * 0.44 * filaments
            let secondary = exp(-pow(sweep - 0.13 - 0.035 * ripples, 2) * 65) * detail * 0.38
            let color = 0.5 + 0.38 * sin(x * 2.8 + phase * 0.35 + folds * 0.18)
            return (envelope * rays, secondary, color)
        }
        let glow: Double
        let color: Double
        if let objects = context.objects, context.pairedAurora, let layer = objects.first {
            let (localX, localY) = layer.local(input.point)
            let sample = curtain(localX / (layer.object.radius * 2), localY / (layer.object.radius * 2))
            glow = min(1, sample.primary + sample.secondary)
            color = sample.color
        } else if let objects = context.objects {
            var strength = 0.0
            var weightedColor = 0.0
            for layer in objects where layer.object.kind == .aurora {
                let (localX, localY) = layer.local(input.point)
                let scale = layer.object.radius * 2
                let sample = curtain(localX / scale, localY / scale)
                let amount = layer.object.variant == 1 ? sample.secondary : sample.primary
                strength += amount
                weightedColor += amount * sample.color
            }
            glow = min(1, strength)
            color = strength > 0.000001 ? weightedColor / strength : 0.5
        } else {
            let sample = curtain(input.point.x - 0.5, input.point.y - 0.5)
            glow = min(1, sample.primary + sample.secondary)
            color = sample.color
        }
        return PatternSample(value: color, shadow: 0.55 * (1 - glow), auroraGlow: glow)
    }
}
