import Foundation

/// A field of local, area-preserving rotations pulls pigment into nested curls.
enum MarbleFlowPattern {
    static func vortices(variation: SIMD4<Double>, symmetry: Double) -> [SIMD4<Double>] {
        func fract(_ x: Double) -> Double { x - floor(x) }
        func mix(_ a: Double, _ b: Double) -> Double { a + (b - a) * symmetry }
        return (0..<64).map { index in
            let i = Double(index), pair = Double(index / 2)
            let side = index.isMultiple(of: 2) ? -1.0 : 1.0
            let x = fract(variation.x + i * 0.61803398875) * 1.16 - 0.58
            let y = fract(variation.y + i * 0.41421356237) * 1.16 - 0.58
            let size = fract(variation.z + i * 0.754877666)
            let pairSize = fract(variation.z + pair * 0.754877666)
            func radius(_ size: Double) -> Double {
                if index < 6 { return 0.12 + size * 0.12 }
                if index < 24 { return 0.045 + size * 0.065 }
                if index < 48 { return 0.025 + size * 0.035 }
                return 0.016 + size * 0.026
            }
            // Paired centers and opposing circulation establish balance while
            // small offsets and sequential advection keep both halves distinct.
            let pairedX = side * (0.055 + 0.47 * fract(variation.x + pair * 0.61803398875)) * (side > 0 ? 1.04 : 1)
            let pairedY = fract(variation.y + pair * 0.41421356237) * 1.08 - 0.54 + side * 0.012
            let pairedRadius = radius(pairSize) * (side > 0 ? 0.96 : 1)
            let r = mix(radius(size), pairedRadius)
            let direction = index.isMultiple(of: 2) ? 1.0 : -1.0
            let strength = direction * (2.8 + 2.3 * fract(variation.w + i * 0.569840291))
            let pairedStrength = direction * (2.8 + 2.3 * fract(variation.w + pair * 0.569840291)) * (side > 0 ? 0.96 : 1)
            return SIMD4(mix(x, pairedX), mix(y, pairedY), 1 / (r * r), mix(strength, pairedStrength))
        }
    }

    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        let x = (input.point.x - 0.5) * WallpaperCanvas.aspect
        let y = input.point.y - 0.5
        var u = x, v = y
        let detail = context.complexity
        for vortex in context.marbleVortices {
            let dx = u - vortex.x, dy = v - vortex.y
            let distance = (dx * dx + dy * dy) * vortex.z
            if distance >= 12 { continue }
            let angle = vortex.w * (0.65 + 0.55 * detail) * exp(-distance)
            let c = cos(angle), s = sin(angle)
            u = vortex.x + dx * c - dy * s
            v = vortex.y + dx * s + dy * c
        }
        let phase = context.phase
        let broad = sin(u * 22 + 1.7 * sin(v * 14 + phase)) + 0.72 * sin(v * 23 - u * 8 + phase * 0.7)
        let fine = sin(u * 46 + 2.4 * sin(v * 27 - phase) + v * 12)
        let pigment = 0.5 + 0.5 * sin(broad * 2.15 + fine * (0.25 + 0.32 * detail))
        let filaments = pow(max(0, 1 - abs(broad + 0.18 * fine) * 0.9), 3)
        let naturalIslands = 0.5 + 0.5 * sin(u * 5.2 + 0.8 * sin(v * 5.8 + phase) + phase)
        let balancedIslands = 0.5 + 0.5 * cos(u * (5.2 + 0.8 * sin(v * 5.8 + phase)))
        let islands = naturalIslands + (balancedIslands - naturalIslands) * context.symmetry
        let coverage = (0...1).clamping((islands - 0.20) * 1.45)
        let softCoverage = coverage * coverage * (3 - 2 * coverage)
        let intensity = softCoverage * (0.28 + 0.75 * pigment + 0.18 * filaments)
        let centerX = (context.variation.z - 0.5) * 0.30 * (1 - 0.7 * context.symmetry)
        let centerY = (context.variation.w - 0.5) * 0.30
        let negative = exp(-((x - centerX) * (x - centerX) * 4 + (y - centerY) * (y - centerY) * 3))
        let visibility = (0...1).clamping(intensity * (1 - 0.55 * negative))
        return PatternSample(value: (0...1).clamping(0.30 + 0.55 * pigment + 0.09 * fine),
                             highlight: 0.025 * filaments * visibility,
                             shadow: 1 - visibility)
    }
}
