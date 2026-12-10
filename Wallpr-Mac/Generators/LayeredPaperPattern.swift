import Foundation

enum LayeredPaperPattern {
    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        var value = context.wallpaper.stops.last!.position
        var shadow = 0.0, highlight = 0.0
        let phase = context.phase, detail = context.complexity
        let symmetry = context.symmetry

        func sheet(dx: Double, dy: Double, radius: Double, variant: Int) {
            let i = Double(variant)
            let asymmetric = 0.075 * sin(dx * 3.2 + phase + i * 0.42) +
                detail * 0.065 * sin(dx * (7 + detail * 7) - phase + i * 0.8)
            let symmetric = 0.055 * cos(dx * 3.2) + detail * 0.055 * cos(dx * (7 + detail * 7))
            let curve = (asymmetric * (1 - symmetry) + symmetric * symmetry) * radius / 0.32
            let distance = dy - curve
            if distance >= 0 {
                let stops = context.wallpaper.stops
                value = stops[variant % stops.count].position
                shadow = 0.16 * exp(-distance * 65)
                highlight = 0.045 * exp(-distance * 100)
            }
        }
        if let objects = context.objects {
            for layer in objects where layer.object.kind == .paperLayer {
                let (dx, dy) = layer.local(input.point)
                sheet(dx: dx, dy: dy, radius: layer.object.radius, variant: layer.object.variant)
            }
        } else {
            let x = (input.point.x - 0.5) * WallpaperCanvas.aspect
            for index in 0..<14 {
                sheet(dx: x, dy: input.point.y - (0.035 + Double(index) * 0.0715), radius: 0.32, variant: index)
            }
        }
        return PatternSample(value: value, highlight: highlight, shadow: shadow)
    }
}
