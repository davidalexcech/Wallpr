import Foundation

enum GlassArcsPattern {
    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        let point = input.point
        let phase = context.phase
        let complexity = context.complexity
        let symmetry = context.symmetry
        var value = input.value
        var highlight = 0.0
        let shadow = 0.0
        let spaceLight = 0.0
        let x = (point.x - 0.5) * WallpaperCanvas.aspect
        let y = point.y - 0.5
        var glass = 0.0
        var rim = 0.0
        if let objects = context.objects {
            for layer in objects where layer.object.kind == .glassArc {
                let (dx, dy) = layer.local(point)
                let i = Double(layer.object.variant)
                let radius = hypot(dx * (1.0 + i * 0.12), dy * 1.5)
                let edge = abs(radius - layer.object.radius)
                let strength = layer.object.variant == 2 || layer.object.variant == 3 ? complexity : 1.0
                glass += strength * max(0, 1 - edge * 6) * 0.12
                rim += strength * exp(-edge * 65) * 0.1
            }
        } else {
            for index in 0..<4 {
                let i = Double(index)
                let cx = (i - 1.5) * 0.22 * (1 - 0.6 * symmetry) + 0.1 * sin(phase + i)
                let cy = (i - 1.5) * 0.09
                let radius = hypot((x - cx) * (1.0 + i * 0.12), (y - cy) * 1.5)
                let edge = abs(radius - (0.27 + i * 0.055))
                let strength = index < 2 ? 1.0 : complexity
                glass += strength * max(0, 1 - edge * 6) * 0.12
                rim += strength * exp(-edge * 65) * 0.1
            }
        }
        value = 0.2 + 0.55 * value + glass
        highlight = min(0.7, rim)
        return PatternSample(value: value, highlight: highlight, shadow: shadow, spaceLight: spaceLight)
    }
}
