import Foundation

/// A soft, palette-colored glow whose outline adapts to the intended viewport.
enum AdaptiveGlowPattern {
    struct Parameters {
        let aspect: Double
        let radiusX: Double
        let radiusY: Double
        let centerY: Double

        init(crop: SIMD4<Double>) {
            aspect = crop.z / crop.w
            let tablet = 1 - (0...1).clamping((abs(abs(log(aspect)) - 0.365) - 0.02) / 0.04)
            let phone = (0...1).clamping((0.69 - aspect) / 0.18)
            let desktop = (0...1).clamping((aspect - 1.47) / 0.08)
            centerY = 0.12 * phone + 0.055 * desktop
            let tabletX = aspect >= 1 ? 0.40 : 0.36
            let tabletY = aspect >= 1 ? 0.36 : 0.40
            radiusX = 0.40 + (tabletX - 0.40) * tablet
            let baseY = 0.40 - 0.095 * phone - 0.06 * desktop
            radiusY = baseY + (tabletY - baseY) * tablet
        }
    }

    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        let crop = context.shapeCrop
        let parameters = context.glowParameters
        let x = (input.point.x - 0.5) / crop.z
        let y = (input.point.y - 0.5) / crop.w - parameters.centerY
        let rx = abs(x) / parameters.radiusX
        let ry = abs(y) / parameters.radiusY
        let radius = sqrt(sqrt(rx * rx * rx * rx + ry * ry * ry * ry))
        let t = (0...1).clamping((radius - 0.72) / 0.52)
        let edge = t * t * (3 - 2 * t)
        let centerDistance = (x * x + (y / parameters.aspect) * (y / parameters.aspect)) / (0.36 * 0.36)
        let glow = exp(-centerDistance * 1.25)
        return PatternSample(value: (0...1).clamping(0.62 - radius * 0.36 + glow * 0.38),
                             highlight: glow * 0.86 * (1 - edge), shadow: edge * 0.995)
    }
}
