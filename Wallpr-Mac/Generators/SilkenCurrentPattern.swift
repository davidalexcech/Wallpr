import Foundation

/// A stack of softly lit, independently curved reflective folds.
enum SilkenCurrentPattern {
    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        let x = (input.point.x - 0.5) * WallpaperCanvas.aspect
        let y = input.point.y - 0.5
        let phase = context.phase, variation = context.variation
        let detail = context.complexity, symmetry = context.symmetry
        var illumination = 0.0, specular = 0.0
        for index in 0..<9 {
            let i = Double(index)
            let frequency = 4.2 + 0.6 * sin(i * 1.7 + variation.x * 5)
            let angle = phase * 0.65 + i * 1.83 + variation.y * 3
            let amplitude = 0.028 + 0.014 * (0.5 + 0.5 * sin(i * 2.1 + variation.z * 4))
            let asymmetric = amplitude * sin(x * frequency + angle) +
                0.018 * sin(x * 7.3 - angle * 0.7 + i)
            let balanced = amplitude * cos(x * frequency + 0.16 * sin(angle)) +
                0.008 * sin(x * 5.2 + angle * 0.4)
            let drift = x * (0.020 + 0.025 * sin(i * 2.7 + variation.w * 5)) * (1 - 0.75 * symmetry)
            let curve = asymmetric + (balanced - asymmetric) * symmetry + drift
            let center = -0.30 + i * (0.145 - 0.033 * detail) + curve + 0.026 * sin(i * 2.4 + phase)
            let distance = y - center
            let width = 0.050 + 0.023 * (0.5 + 0.5 * sin(i * 1.9 + variation.w * 5))
            let broadDistance = (distance - 0.034) / (width * 1.15)
            let broad = exp(-broadDistance * broadDistance)
            let ridgePosition = 0.020 + 0.013 * sin(x * 8.0 + angle + i * 0.3)
            let ridgeDistance = (distance - ridgePosition) / (width * 0.42)
            let ridge = exp(-ridgeDistance * ridgeDistance)
            let glint = exp(-ridgeDistance * ridgeDistance * 5)
            let sheen = 0.32 + 0.68 * (0.5 + 0.5 * cos(x * (5.4 + variation.x) + angle))
            let active = (0...1).clamping(1 + detail * 3 - max(0, i - 5))
            let transition = (0...1).clamping((distance + 0.004) / 0.008)
            let coverage = active * transition * transition * (3 - 2 * transition)
            let creasePosition = ridgePosition + 0.034 + 0.007 * sin(x * 11 + i * 0.8)
            let creaseDistance = (distance - creasePosition) / (width * 0.32)
            let crease = exp(-creaseDistance * creaseDistance)
            let surface = 0.16 + broad * (0.35 + 0.40 * sheen) + crease * 0.08 * (0.4 + 0.6 * sheen)
            illumination += (surface - illumination) * coverage
            let reflection = sheen * (ridge * (0.48 + 0.10 * detail) + glint * 0.22)
            specular += (reflection - specular) * coverage
        }
        let light = (0...1).clamping(illumination)
        let gleam = (0...1).clamping(specular)
        let brightness = (0...1).clamping(0.045 + light * 0.80 + gleam * 0.38)
        return PatternSample(value: (0...1).clamping(0.13 + light * 0.68 + gleam * 0.48),
                             highlight: gleam * 0.20, shadow: 1 - brightness)
    }
}
