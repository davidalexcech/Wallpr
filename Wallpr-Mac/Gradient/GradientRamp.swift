import Foundation

struct GradientRamp {
    private let stops: [GradientStop]
    private let colors: [SIMD3<Double>]
    private let slopes: [SIMD3<Double>]

    /// Takes stops sorted by position. The last stop at a shared position sets the boundary color.
    init(stops: [GradientStop], smoothEnds: Bool = false) {
        self.stops = stops
        let colors = stops.map { stop in
            SIMD3(Self.linearize(stop.color.red), Self.linearize(stop.color.green), Self.linearize(stop.color.blue))
        }
        self.colors = colors
        slopes = stops.indices.map { index in
            if smoothEnds && (index == 0 || index == stops.count - 1) { return .zero }
            if index == 0 {
                let width = stops[1].position - stops[0].position
                return width > 1e-8 ? (colors[1] - colors[0]) / width : .zero
            }
            if index == stops.count - 1 {
                let width = stops[index].position - stops[index - 1].position
                return width > 1e-8 ? (colors[index] - colors[index - 1]) / width : .zero
            }
            let leftWidth = stops[index].position - stops[index - 1].position
            let rightWidth = stops[index + 1].position - stops[index].position
            guard min(leftWidth, rightWidth) > 1e-8 else { return .zero }

            let left = (colors[index] - colors[index - 1]) / leftWidth
            let right = (colors[index + 1] - colors[index]) / rightWidth
            let leftWeight = 2 * rightWidth + leftWidth
            let rightWeight = rightWidth + 2 * leftWidth
            var slope = SIMD3<Double>.zero
            for channel in 0..<3 where left[channel] * right[channel] > 0 {
                // A weighted harmonic mean joins segments without overshooting either color.
                slope[channel] = (leftWeight + rightWeight) /
                    (leftWeight / left[channel] + rightWeight / right[channel])
            }
            return slope
        }
    }

    func color(at position: Double) -> GradientColor {
        guard let upper = stops.firstIndex(where: { $0.position > position }) else {
            return stops[stops.count - 1].color
        }
        guard upper > 0 else { return stops[0].color }
        let lower = upper - 1
        if position == stops[lower].position { return stops[lower].color }

        let width = stops[upper].position - stops[lower].position
        let t = (position - stops[lower].position) / width
        let t2 = t * t
        let blend = t2 * (3 - 2 * t)
        let start = colors[lower] * (1 - blend) + slopes[lower] * (width * t * (1 - t) * (1 - t))
        let end = colors[upper] * blend - slopes[upper] * (width * t2 * (1 - t))
        let result = start + end
        return GradientColor(red: Self.encode(result.x), green: Self.encode(result.y), blue: Self.encode(result.z))
    }

    private static func linearize(_ value: Double) -> Double {
        value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }

    private static func encode(_ light: Double) -> Double {
        let light = (0...1).clamping(light)
        return light <= 0.0031308 ? light * 12.92 : 1.055 * pow(light, 1 / 2.4) - 0.055
    }
}
