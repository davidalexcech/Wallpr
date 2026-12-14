import Foundation

/// Luminous layers of colored glass, inspired by the Wallpr icon.
enum OrbPattern {
    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        let radius = 0.355 + 0.015 * (context.variation.x - 0.5)
        let x = (input.point.x - 0.5) * WallpaperCanvas.aspect / radius
        let y = (input.point.y - 0.5) / radius
        let distance = sqrt(x * x + y * y)
        func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double {
            let t = (0...1).clamping((x - a) / (b - a))
            return t * t * (3 - 2 * t)
        }
        func mix(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ t: Double) -> SIMD3<Double> {
            a * (1 - t) + b * t
        }
        let halo = exp(-max(0, distance - 1) * 6) * 0.20
        let background = SIMD3(0.018, 0.030, 0.064) + SIMD3(0.015, 0.34, 0.47) * halo
        let vertical = (0...1).clamping((y + 1) * 0.5)
        let mint = SIMD3(0.20, 0.91, 0.67)
        let cyan = SIMD3(0.01, 0.69, 0.87)
        let blue = SIMD3(0.035, 0.20, 0.75)
        var glass = mix(mint, cyan, smooth(0.05, 0.58, vertical + x * 0.12))
        glass = mix(glass, blue, smooth(0.42, 0.98, vertical + x * 0.10))
        let curve = y + 0.28 * x - (0.16 + context.complexity * 0.13) * sin(x * 2.8 + context.phase * 0.20)
        let first = smooth(-0.15, -0.10, curve)
        let second = smooth(0.38, 0.43, curve)
        glass = mix(glass, glass * SIMD3(0.60, 0.86, 1.03) + SIMD3(0.02, 0.035, 0.10), first * 0.48)
        glass = mix(glass, glass * SIMD3(0.56, 0.77, 1.05), second * 0.38)
        let seams = exp(-abs(curve + 0.125) * 72) * 0.22 + exp(-abs(curve - 0.405) * 72) * 0.19
        let rim = exp(-abs(distance - 0.985) * 45) * 0.34
        let softLight = exp(-((x + 0.45) * (x + 0.45) + (y + 0.63) * (y + 0.63)) * 3.2) * 0.22
        let depth = 0.75 + 0.25 * sqrt(max(0, 1 - min(1, distance * distance)))
        glass = glass * depth + SIMD3(0.56, 0.96, 1.0) * (seams + rim + softLight)
        let opacity = 1 - smooth(0.995, 1.005, distance)
        let color = mix(background, glass, opacity)
        return PatternSample(value: 0, color: SIMD3((0...1).clamping(color.x),
                                                       (0...1).clamping(color.y),
                                                       (0...1).clamping(color.z)))
    }
}
