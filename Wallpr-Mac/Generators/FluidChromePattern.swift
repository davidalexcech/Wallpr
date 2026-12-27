import Foundation

/// A continuous warped surface whose color, shadows and reflections share its folds.
enum FluidChromePattern {
    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        let p = context.spectralParameters
        let detail = context.complexity
        let x = input.point.x - 0.5, y = input.point.y - 0.5
        var u = p.rotation.x * x + p.rotation.y * y
        var v = -p.rotation.y * x + p.rotation.x * y
        for eddy in p.eddies {
            let dx = u - eddy.x, dy = v - eddy.y
            let angle = eddy.w * (1.55 + detail * 0.7) * exp(-(dx * dx + dy * dy) * eddy.z)
            let c = cos(angle), s = sin(angle)
            u = eddy.x + dx * c - dy * s
            v = eddy.y + dx * s + dy * c
        }
        let a = u + p.warpScale * (0.18 * sin(v * 5 + p.phases.x) + 0.075 * sin(u * 5 - v * 3 + p.phases.y))
        let b = v + p.warpScale * (0.19 * sin(u * 4.5 + p.phases.z) + 0.055 * sin(v * 7 + u * 2 + p.phases.x))
        let field = sin(a * 9.5 + 1.3 * sin(b * 5.2 + p.phases.y))
                  + 0.75 * cos(b * 9.0 + 1.3 * sin(a * 5.5 + p.phases.z))
                  + (0.16 + detail * 0.24) * sin(a * 17 - b * 11 + p.phases.x)
        let color = 0.50 + 0.28 * sin(field * 1.35 + p.phases.z)
                         + 0.18 * cos(a * 3.1 - b * 2.8 + p.phases.y)
        let reflectionPhase = field * (3.4 + detail * 1.2)
            + 0.85 * sin(a * 6 + b * 4 + p.phases.y) * sin(b * 5 + p.phases.z)
        let reflection = max(0, cos(reflectionPhase - 0.7))
        let r2 = reflection * reflection, r4 = r2 * r2, r8 = r4 * r4
        let fine = max(0, cos(field * (7.5 + detail * 2) + 0.45 * sin(a * 6 + b * 5)))
        let fine2 = fine * fine, fine4 = fine2 * fine2, fine8 = fine4 * fine4
        let veil = 0.3 + 0.7 * (0.5 + 0.5 * sin(a * 5 - b * 4 + p.phases.x))
        let shine = r8 * (0.48 + 0.10 * detail) + r8 * r8 * r8 * 0.40 + fine8 * fine8 * veil * 0.36
        let dark = max(0, cos(reflectionPhase + 0.75))
        let dark2 = dark * dark
        return PatternSample(value: (0...1).clamping(color), highlight: shine,
                             shadow: 0.76 * dark2 * dark2 + 0.12 * (0.5 + 0.5 * sin(field * 2.2)))
    }
}
