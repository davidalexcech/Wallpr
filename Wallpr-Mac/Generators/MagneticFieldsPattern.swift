import Foundation

enum MagneticFieldsPattern {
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
        // Difference of angles around two poles traces continuous dipole field lines.
        let skew = (1 - symmetry) * 0.18 * sin(phase)
        let angle: Double
        if let objects = context.objects {
            var total = 0.0
            for layer in objects where layer.object.kind == .magneticPole {
                let (dx, dy) = layer.local(point)
                let sign = layer.object.variant % 2 == 0 ? 1.0 : -1.0
                total += sign * atan2(dy, dx) * layer.object.radius / 0.1
            }
            angle = total
        } else {
            angle = atan2(y - skew, x + 0.3) - atan2(y + skew, x - 0.3)
        }
        let lines = cos(angle * (4 + (8 * complexity).rounded()))
        let filament = pow(max(0, lines), 12)
        value = 0.22 + 0.42 * value + 0.18 * lines
        highlight = filament * 0.24
        return PatternSample(value: value, highlight: highlight, shadow: shadow, spaceLight: spaceLight)
    }
}
