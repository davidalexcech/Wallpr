import Foundation

/// Warped, translucent ripples and the color field seen through them.
enum SpectralFlowPattern {
    struct Parameters {
        let rotation: SIMD2<Double>
        let phases: SIMD3<Double>
        let warpScale: Double
        let eddies: [SIMD4<Double>]

        init(variation: SIMD4<Double>, phase: Double, symmetry: Double) {
            let angle = ((variation.w - 0.5) * 2.4 + (variation.z - 0.5) * 0.8) * (1 - 0.55 * symmetry)
            rotation = SIMD2(cos(angle), sin(angle))
            phases = SIMD3(phase * 0.55 + variation.x * 2 * .pi,
                           phase * 0.35 + variation.y * 2 * .pi,
                           phase * 0.70 + variation.z * 2 * .pi)
            warpScale = 1 - 0.35 * symmetry
            func fract(_ value: Double) -> Double { value - floor(value) }
            eddies = (0..<3).map { index in
                let i = Double(index)
                let cx = (fract(variation.x + i * 0.61803398875) - 0.5) * 1.05 * (1 - 0.25 * symmetry)
                let cy = (fract(variation.y + i * 0.41421356237) - 0.5) * 1.05
                let radius = 0.30 + 0.16 * fract(variation.z + i * 0.754877666)
                let strength = (index.isMultiple(of: 2) ? 1.0 : -1.0) *
                    (0.55 + 0.45 * fract(variation.w + i * 0.569840291)) * (1 - 0.25 * symmetry)
                return SIMD4(cx, cy, 1 / (radius * radius), strength)
            }
        }
    }

    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        let p = context.spectralParameters
        let detail = context.complexity
        let x = input.point.x - 0.5, y = input.point.y - 0.5
        var u = p.rotation.x * x + p.rotation.y * y
        var v = -p.rotation.y * x + p.rotation.x * y
        for eddy in p.eddies {
            let dx = u - eddy.x, dy = v - eddy.y
            let angle = eddy.w * (0.7 + 0.3 * detail) * exp(-(dx * dx + dy * dy) * eddy.z)
            let c = cos(angle), s = sin(angle)
            u = eddy.x + dx * c - dy * s
            v = eddy.y + dx * s + dy * c
        }

        // The same warped coordinates carry both the color and the glass ripples.
        let warpedU = u + p.warpScale * (0.17 * sin(v * 3.8 + p.phases.x)
                                        + 0.055 * sin(v * 7.2 - u * 1.3 + p.phases.y))
        let warpedV = v + p.warpScale * 0.11 * sin(u * 3.4 - v * 1.6 + p.phases.z)
        let bend = warpedU + 0.11 * sin(warpedV * 3.2 + p.phases.y)
        let carrier = bend * (24 + detail * 18) + 0.9 * sin(warpedV * 3.4 + p.phases.z)
        let cross = (bend * 0.55 + warpedV * 0.65) * 11 + 0.9 * sin(bend * 3 + p.phases.x)
        let veil = 0.35 + 0.65 * (0.5 + 0.5 * sin(warpedV * 4.5 + warpedU * 1.6 + p.phases.z))
        let crossVeil = 0.25 + 0.75 * (0.5 + 0.5 * sin(warpedV * 3.7 - bend * 2.5 + p.phases.y))
        let wave = sin(carrier)
        let finePhase = carrier * 2.1 + 0.6 * sin(warpedV * 4 + p.phases.x)
        let fine = sin(finePhase)
        let refracted = bend + (wave * (0.035 + 0.035 * detail) + fine * 0.015 * detail) * veil
        let base = 0.50 + 0.28 * sin(refracted * 4.1 + p.phases.x + 0.9 * sin(warpedV * 3.5 + p.phases.y))
                        + 0.20 * cos(warpedV * 4.7 - refracted * 1.3 + p.phases.z)
        let value = base + (0.07 + 0.07 * detail) * wave * veil
                         + 0.045 * detail * fine + 0.035 * sin(cross) * crossVeil
        let glintBase = max(0, cos(carrier - 0.35))
        let glintSquared = glintBase * glintBase
        let fineGlint = max(0, cos(finePhase))
        let fineGlintSquared = fineGlint * fineGlint
        let light = (glintSquared * glintSquared * glintSquared * (0.12 + 0.06 * detail)
                     + fineGlintSquared * fineGlintSquared * 0.035 * detail) * veil
        let shade = (0.5 + 0.5 * sin(carrier - 0.8)) * veil * 0.10
        return PatternSample(value: (0...1).clamping(value), highlight: light, shadow: shade)
    }
}
