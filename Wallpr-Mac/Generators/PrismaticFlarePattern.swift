import Foundation

/// A broad colored halo with a softly pointed, four-sided light source.
enum PrismaticFlarePattern {
    static func defaultCenter(seed: UInt64) -> GradientPoint {
        let variation = WallpaperGeneration.patternVariation(seed: seed)
        return GradientPoint(x: 0.23 + (variation.x - 0.5) * 0.18,
                             y: 0.77 + (variation.y - 0.5) * 0.12)
    }
    static func orientation(variation: Double, symmetry: Double) -> Double {
        (variation - 0.5) * 1.4 * (1 - symmetry)
    }

    static func starGlow(u: Double, v: Double) -> Double {
        let starX = (u + v) * 0.7071067811865476
        let starY = (v - u) * 0.7071067811865476
        let pointed = pow(pow(abs(starX) / 0.115, 0.67) + pow(abs(starY) / 0.115, 0.67), 1 / 0.67)
        return exp(-pointed * pointed * 1.3)
    }

    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        let crop = context.shapeCrop
        let aspect = crop.z / crop.w
        let scale = sqrt(aspect)
        let dx = (input.point.x - context.radiantCenter.x) / crop.z * scale
        let dy = (input.point.y - context.radiantCenter.y) / crop.w / scale
        let u = context.flareRotation.x * dx + context.flareRotation.y * dy
        let v = -context.flareRotation.y * dx + context.flareRotation.x * dy
        // A superellipse creates square light bands and their diagonal transitions.
        let power = 3.5 + context.complexity * 10
        let radius = pow(pow(abs(u), power) + pow(abs(v), power), 1 / power)
        let halo = exp(-radius * radius * 2.8)
        let star = starGlow(u: u, v: v)
        let beamWidth = 0.14 + context.complexity * 0.10
        let rayU = exp(-pow(abs(u) / (beamWidth + abs(v) * 0.7), 2)) * exp(-abs(v) * 2.6)
        let rayV = exp(-pow(abs(v) / (beamWidth + abs(u) * 0.7), 2)) * exp(-abs(u) * 2.6)
        let ray = (rayU + rayV) * 0.5
        let diagonal = exp(-abs(abs(u) - abs(v)) * (12 + context.complexity * 48)) *
            exp(-radius * 2) * context.complexity
        return PatternSample(value: (0...1).clamping(0.10 + halo * 0.70 + ray * 0.08 + diagonal * 0.14),
                             highlight: min(0.75, star * 0.58 + halo * 0.025 + ray * 0.035 + diagonal * 0.08),
                             shadow: (1 - pow(halo, 1.25)) * 0.98)
    }
}
