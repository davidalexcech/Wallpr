import Foundation

enum MagneticFieldsPattern {
    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        let point = input.point, phase = context.phase
        let detail = context.complexity
        let x = (point.x - 0.5) * WallpaperCanvas.aspect, y = point.y - 0.5
        let skew = (1 - context.symmetry) * 0.18 * sin(phase)
        var angle = 0.0
        if let objects = context.objects {
            for layer in objects where layer.object.kind == .magneticPole {
                let (dx, dy) = layer.local(point)
                let sign = layer.object.variant % 2 == 0 ? 1.0 : -1.0
                // Integer pole strengths make the periodic field continuous across angle seams.
                let shaping = (layer.object.radius / 0.1 - 1) * 0.35
                let direction = atan2(dy, dx)
                angle += sign * (direction + shaping * sin(2 * direction))
            }
        } else {
            angle = atan2(y - skew, x + 0.3) - atan2(y + skew, x - 0.3)
        }
        let frequency = 4 + (12 * detail).rounded()
        let lines = cos(angle * frequency)
        let filament = pow(max(0, lines), 12)
        switch context.magneticStyle {
        case .filaments:
            return PatternSample(value: 0.22 + 0.42 * input.value + 0.18 * lines, highlight: filament * 0.24)
        case .ribbons:
            return PatternSample(value: 0.5 + 0.48 * lines, highlight: pow(max(0, lines), 8) * 0.10)
        case .contours:
            let count = context.wallpaper.stops.count
            let index = min(count - 1, Int(floor((lines + 1) * 0.5 * Double(count))))
            return PatternSample(value: context.wallpaper.stops[index].position, highlight: filament * 0.12)
        case .glow:
            return PatternSample(value: 0.22 + 0.35 * input.value + 0.22 * lines,
                                 highlight: pow(max(0, lines), 3) * 0.38)
        }
    }
}
