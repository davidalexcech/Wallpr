import Foundation

/// Three overlapping, palette-colored glass discs fitted to the target screen.
enum GlassDiscsPattern {
    @inline(__always) private static func smooth(_ a: Double, _ b: Double, _ value: Double) -> Double {
        let t = (0...1).clamping((value - a) / (b - a))
        return t * t * (3 - 2 * t)
    }

    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        let crop = context.shapeCrop
        let aspect = crop.z / crop.w
        let portrait = 1 - smooth(0.72, 0.95, aspect)
        let x = (input.point.x - 0.5) / crop.z * aspect
        let y = (input.point.y - 0.5) / crop.w
        let radius = min(0.285, aspect * 0.39)
        let pixelX = context.stepX / context.canvasWidth / crop.z * aspect
        let pixelY = context.stepY / context.canvasHeight / crop.w
        let antialias = max(0.0007, max(pixelX, pixelY) * 0.8)
        let rimWidth = max(0.0012, radius * 0.013)
        var value = 0.08, light = 0.0, shadow = 0.10

        for index in 0..<3 {
            let i = Double(index)
            let offset = (i - 1) * radius * 0.44
            let dx = x - offset * (1 - portrait)
            let dy = y + offset * portrait
            let distance = sqrt(dx * dx + dy * dy + 0.00000001)
            let coverage = smooth(-antialias, antialias, radius - distance)
            let rimDistance = (distance - radius) / rimWidth
            let rim = exp(-rimDistance * rimDistance)
            let top = (0...1).clamping(0.5 - 0.5 * dy / radius - 0.20 * dx / radius)
            let surface = 0.29 + i * 0.12 + 0.12 * top + 0.045 * (1 - min(1, distance / radius))
            let opacity = coverage * (0.68 + i * 0.16)
            let glintX = dx / radius + 0.38, glintY = dy / radius + 0.72
            let glint = exp(-glintX * glintX / 0.16 - glintY * glintY / 0.06)
            value += (surface - value) * opacity
            light = light * (1 - coverage * 0.96) + coverage * (top * 0.025 + glint * 0.12) + rim * (0.05 + 0.22 * top)
            shadow *= 1 - coverage * 0.80
        }
        return PatternSample(value: (0...1).clamping(value), highlight: min(0.3, light), shadow: shadow)
    }
}
