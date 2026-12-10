import Foundation

enum GlassArcsPattern {
    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        var glass = 0.0, rim = 0.0
        func arc(dx: Double, dy: Double, radius: Double, index: Int) {
            let i = Double(index)
            let edge = abs(hypot(dx * (1 + i * 0.12), dy * 1.5) - radius)
            // Additional arcs fade in continuously as complexity rises.
            let strength = index < 2 ? 1.0 : (0...1).clamping(context.complexity * 9 - Double(index - 2))
            glass += strength * max(0, 1 - edge * 6) * 0.18
            rim += strength * exp(-edge * 65) * 0.20
        }
        if let objects = context.objects {
            for layer in objects where layer.object.kind == .glassArc {
                let (dx, dy) = layer.local(input.point)
                arc(dx: dx, dy: dy, radius: layer.object.radius, index: layer.object.variant)
            }
        } else {
            for index in 0..<10 {
                let center = WallpaperComposition.glassCenter(index: index, seed: context.wallpaper.seed, symmetry: context.symmetry * 100)
                arc(dx: (input.point.x - center.x) * WallpaperCanvas.aspect, dy: input.point.y - center.y,
                    radius: 0.22 + Double(index) * 0.035, index: index)
            }
        }
        return PatternSample(value: 0.2 + 0.55 * input.value + glass, highlight: min(0.85, rim))
    }
}
