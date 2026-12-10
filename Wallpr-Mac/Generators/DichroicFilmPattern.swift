import Foundation

enum DichroicFilmPattern {
    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        let x = (input.point.x - 0.5) * WallpaperCanvas.aspect
        let y = input.point.y - 0.5
        let phase = context.phase
        let asymmetry = 1 - context.symmetry
        // A folded translucent sheet changes apparent thickness across the surface.
        let fold = y + 0.22 * sin(x * 3.1 + phase) * asymmetry + 0.11 * sin(x * 6 - y * 4 + phase * 0.7)
        let ripple = sin(x * 5 + y * 7 + phase) * sin(y * 4 - x * 2)
        let thickness = fold * (5.0 + 5.0 * context.complexity) + ripple * (0.45 + context.complexity * 0.8)
        let sheen = exp(-abs(fold) * 3.0)
        func interference(_ shift: Double) -> Double {
            pow(0.5 + 0.5 * cos(thickness * 2.4 + shift), 1.65)
        }
        let red = interference(0), green = interference(2.15), blue = interference(4.3)
        let glint = exp(-abs(fold + 0.05 * sin(x * 8 + phase)) * 28) * 0.24
        let shadow = 1 - 0.25 * exp(-abs(fold - 0.08) * 14)
        let color = SIMD3(0.09 + 0.42 * red + 0.16 * blue,
                          0.08 + 0.30 * green + 0.14 * blue,
                          0.12 + 0.42 * blue + 0.12 * red) * shadow + SIMD3(repeating: sheen * 0.06 + glint)
        return PatternSample(value: 0, color: color)
    }
}
