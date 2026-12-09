import Foundation

enum ContoursPattern {
    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        let point = input.point
        let wallpaper = context.wallpaper
        let phase = context.phase
        let complexity = context.complexity
        let symmetry = context.symmetry
        let stepX = context.stepX
        let stepY = context.stepY
        let canvasWidth = context.canvasWidth
        let canvasHeight = context.canvasHeight
        let contourStyle = context.contourStyle
        var value = input.value
        let highlight = 0.0
        var shadow = 0.0
        let spaceLight = 0.0
        // Broad, irregular peaks and basins form a continuous elevation field.
        let x = point.x - 0.5
        let y = point.y - 0.5
        let warpedX = x + 0.06 * sin(y * 6 + phase)
        let warpedY = y + 0.05 * sin(x * 7 - phase * 0.7)
        let hillX = warpedX + 0.20 + 0.08 * sin(phase)
        let hillY = warpedY + 0.10 + 0.06 * cos(phase)
        let valleyX = warpedX - 0.23 + 0.06 * cos(phase)
        let valleyY = warpedY - 0.18 + 0.07 * sin(phase)
        let peak = exp(-(hillX * hillX * 9 + hillY * hillY * 13))
        let basin = exp(-(valleyX * valleyX * 12 + valleyY * valleyY * 8))
        let foldX = warpedX * 8 + phase
        let foldY = warpedY * 7 - phase * 0.4
        let folds = sin(foldX) * cos(foldY)
        let detailX = warpedX * 17 + warpedY * 5 + phase
        let detailY = warpedY * 13 - warpedX * 4
        let detail = sin(detailX) * cos(detailY) * complexity
        let naturalElevation = 0.48 + 0.34 * peak - 0.28 * basin + 0.09 * folds + 0.035 * detail
        // Blend the whole terrain into a centered radial field; do not reflect a half-map.
        let radius = hypot(x, y)
        let radialPhase = radius * 6 + phase * 0.3
        let radialDetail = radius * 13 + phase
        let radialElevation = 0.50 + 0.30 * cos(radialPhase) + 0.05 * complexity * cos(radialDetail)
        let elevation = (0...1).clamping(naturalElevation * (1 - symmetry) + radialElevation * symmetry)
        let frequency = 10 + 14 * complexity
        let levels = elevation * frequency
        let distance = abs((levels - floor(levels)) - 0.5)
        // Estimate the local slope so contours stay thin on flat terrain too.
        let naturalDX = -6.12 * hillX * peak + 6.72 * valleyX * basin + 0.72 * cos(foldX) * cos(foldY) +
            0.035 * complexity * (17 * cos(detailX) * cos(detailY) + 4 * sin(detailX) * sin(detailY))
        let naturalDY = -8.84 * hillY * peak + 4.48 * valleyY * basin - 0.63 * sin(foldX) * sin(foldY) +
            0.035 * complexity * (5 * cos(detailX) * cos(detailY) - 13 * sin(detailX) * sin(detailY))
        let radialSlope = -1.8 * sin(radialPhase) - 0.65 * complexity * sin(radialDetail)
        let dx = naturalDX * (1 - symmetry) + radialSlope * x / max(radius, 0.000001) * symmetry
        let dy = naturalDY * (1 - symmetry) + radialSlope * y / max(radius, 0.000001) * symmetry
        let footprint = max(0.00001, hypot(dx * stepX / canvasWidth, dy * stepY / canvasHeight) * frequency)
        let lineWidth = hypot(dx, dy) * frequency * 0.0013
        let line = (0...1).clamping((lineWidth + 0.5 * footprint - distance) / footprint)
        let indexLine = Int(floor(levels)) % 5 == 0
        switch contourStyle {
        case .flowing:
            value = elevation
        case .layered:
            let count = wallpaper.stops.count
            let band = contourBandIndex(level: levels, count: count)
            value = wallpaper.stops[band].position
        case .legacyLayered:
            let count = wallpaper.stops.count
            let band = min(count - 1, Int(elevation * Double(count)))
            value = wallpaper.stops[band].position
        }
        shadow = line * (indexLine ? 0.48 : 0.28)
        return PatternSample(value: value, highlight: highlight, shadow: shadow, spaceLight: spaceLight)
    }

    // Contour lines lie at half-integer levels; change colors at those same lines.
    static func contourBandIndex(level: Double, count: Int) -> Int {
        let band = Int(floor(level + 0.5))
        return ((band % count) + count) % count
    }

}
