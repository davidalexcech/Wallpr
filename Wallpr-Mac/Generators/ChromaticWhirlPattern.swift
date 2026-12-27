import Foundation

/// Broad, reflective liquid surfaces carried through a seeded flow field.
enum ChromaticWhirlPattern {
    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        var u = (input.point.x - 0.5) * WallpaperCanvas.aspect
        var v = input.point.y - 0.5
        let phase = context.phase, detail = context.complexity
        for vortex in context.marbleVortices.prefix(14) {
            let dx = u - vortex.x, dy = v - vortex.y
            let distance = (dx * dx + dy * dy) * vortex.z * 0.58
            if distance >= 12 { continue }
            let angle = vortex.w * (0.48 + detail * 0.32) * exp(-distance)
            let c = cos(angle), s = sin(angle)
            u = vortex.x + dx * c - dy * s
            v = vortex.y + dx * s + dy * c
        }
        let warp = u * 4.8 + 1.35 * sin(v * 4.7 + phase * 0.8) +
            0.50 * sin(v * 8.5 - u * 2.3 + phase)
        let cross = v * 5.3 - u * 2.4 + 0.7 * sin(u * 5.5 - phase)
        let flowing = sin(warp + 0.75 * sin(cross))
        let balanced = cos(u * (5.0 + 1.1 * sin(v * 4.2 + phase))) * 0.76 + 0.24 * sin(cross)
        let field = flowing + (balanced - flowing) * context.symmetry * 0.65
        let pigment = (0...1).clamping(0.50 + 0.32 * field + 0.18 * cos(cross + 0.3 * warp + phase))
        let fold = warp * (1.65 + detail * 0.80) + 0.9 * sin(cross)
        let reflection = 0.5 + 0.5 * sin(fold)
        let darkCrease = pow(1 - reflection, 4)
        let specular = pow(reflection, 12)
        let sheen = 0.60 + 0.40 * (0.5 + 0.5 * cos(cross + phase))
        let glint = pow(reflection, 48)
        return PatternSample(value: pigment, highlight: sheen * (specular * 0.30 + glint * 0.14),
                             shadow: 0.06 + 0.78 * darkCrease)
    }
}
