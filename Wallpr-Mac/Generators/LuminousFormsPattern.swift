import Foundation

/// Material fields evaluated in artwork space, with the palette supplied by the renderer.
enum LuminousFormsPattern {
    enum Form { case molten, facets, pigment }

    private static func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double {
        let t = (0...1).clamping((x - a) / (b - a))
        return t * t * (3 - 2 * t)
    }

    private static func gaussian(_ x: Double, _ width: Double) -> Double {
        let t = x / width
        return exp(-t * t)
    }

    private static func noise(_ x: Double, _ y: Double, _ seed: Double) -> Double {
        let ix = floor(x), iy = floor(y)
        let fx = x - ix, fy = y - iy
        let sx = fx * fx * (3 - 2 * fx), sy = fy * fy * (3 - 2 * fy)
        func hash(_ x: Double, _ y: Double) -> Double {
            let n = sin(x * 127.1 + y * 311.7 + seed * 53.1) * 43758.5453
            return n - floor(n)
        }
        let a = hash(ix, iy), b = hash(ix + 1, iy)
        let c = hash(ix, iy + 1), d = hash(ix + 1, iy + 1)
        return (a + (b - a) * sx) * (1 - sy) + (c + (d - c) * sx) * sy
    }

    static func sample(_ input: PatternInput, _ context: PatternContext, form: Form) -> PatternSample {
        let rawX = (input.point.x - 0.5) * WallpaperCanvas.aspect
        let x = rawX * (1 - context.symmetry) + abs(rawX) * context.symmetry
        let y = input.point.y - 0.5
        let p = context.phase, d = context.complexity, v = context.variation
        let u = x - (v.x - 0.5) * 0.18 * (1 - context.symmetry)
        let w = y - (v.y - 0.5) * 0.12
        switch form {
        case .molten:
            let warp = w + 0.20 * sin(u * 2.9 + p) + 0.09 * sin(u * 5 - w * 2)
            let fold = gaussian(warp + 0.10, 0.14)
            let fold2 = gaussian(warp - 0.19 - 0.04 * sin(u * 4), 0.12)
            let line = gaussian(warp - 0.045 + 0.02 * sin(u * 6 + p), 0.014 + 0.01 * (1 - d))
            let glint = gaussian(u - 0.15, 0.38) * line
            return PatternSample(value: 0.15 + fold * 0.42 + fold2 * 0.32 + 0.15 * sin(u * 3 + p),
                                 highlight: glint * 0.45 + line * 0.13, shadow: 0.16 + 0.26 * gaussian(warp - 0.08, 0.055))
        case .facets:
            let a = w + 0.55 * u + 0.10 * sin(u * 2 + p)
            let b = w - 0.72 * u - 0.05 * cos(w * 4 + p)
            let c = w + 0.18 * u - 0.25
            let aMask = smooth(-0.02, 0.02, a + 0.05)
            let bMask = smooth(-0.02, 0.02, b - 0.12)
            let cMask = smooth(-0.02, 0.02, c)
            let edge = gaussian(a + 0.05, 0.008 + 0.004 * (1 - d)) + gaussian(b - 0.12, 0.01)
            return PatternSample(value: 0.18 + 0.26 * aMask + 0.21 * bMask - 0.14 * cMask + 0.18 * (u + w),
                                 highlight: min(0.35, edge * 0.18), shadow: 0.12 + 0.15 * bMask)
        case .pigment:
            let n = noise(u * 7 + p, w * 7, p)
            let n2 = noise(u * 16, w * 16 + p, p + 3)
            let sweep = w + 0.4 * u + 0.12 * sin(u * 4 + p) + (n - 0.5) * (0.10 + d * 0.08)
            let stroke = gaussian(sweep, 0.16)
            let streak = gaussian(sweep - 0.16 - 0.04 * n2, 0.07)
            return PatternSample(value: 0.15 + 0.5 * stroke + 0.25 * streak + (n2 - 0.5) * stroke * (0.08 + d * 0.15),
                                 highlight: stroke * max(0, n - 0.5) * 0.28, shadow: 0.22 + 0.20 * (1 - stroke))
        }
    }
}
