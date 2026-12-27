import Foundation

enum LayeredPaperPattern {
    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        guard var value = context.wallpaper.stops.last?.position else { return PatternSample(value: 0) }
        var shadow = 0.0, highlight = 0.0
        let phase = context.phase, detail = context.complexity
        let symmetry = context.symmetry

        func sheet(dx: Double, dy: Double, radius: Double, variant: Int) {
            let i = Double(variant)
            let asymmetric = 0.075 * sin(dx * 3.2 + phase + i * 0.42) +
                detail * 0.065 * sin(dx * (7 + detail * 7) - phase + i * 0.8)
            let symmetric = 0.055 * cos(dx * 3.2) + detail * 0.055 * cos(dx * (7 + detail * 7))
            let curve = (asymmetric * (1 - symmetry) + symmetric * symmetry) * radius / 0.32
            let distance: Double
            switch context.waveStyle {
            case .flowing: distance = dy - curve
            case .soft: distance = dy - dx * (1 - symmetry) * (0.04 + 0.22 * detail) * sin(phase + i * 0.63)
            case .layered:
                let offset = (1 - symmetry) * 0.25 * sin(phase + i * 0.7)
                distance = dy - abs(dx - offset) * (0.12 + detail * 0.42)
            }
            if distance >= 0 {
                let stops = context.wallpaper.stops
                value = stops[variant % stops.count].position
                shadow = (0.10 + detail * 0.12) * exp(-distance * (45 + detail * 40))
                highlight = (0.03 + detail * 0.03) * exp(-distance * 100)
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
