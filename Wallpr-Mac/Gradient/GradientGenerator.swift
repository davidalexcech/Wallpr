import Foundation

enum GradientGenerator {
    static let id = "gradient"

    static func generate(seed: UInt64, selection: GradientShapeSelection = .random,
                         excluding colors: [GradientColor] = []) -> GradientWallpaper {
        var random = SeededRandom(state: seed)
        let shape = resolveShape(selection, using: &random)
        let palette = randomPalette(using: &random, excluding: colors)
        let stops = spacedStops(palette, in: 0...1, using: &random)
        return GradientWallpaper(seed: seed, stops: stops, geometry: makeGeometry(shape: shape, using: &random))
    }

    static func recolor(_ wallpaper: GradientWallpaper, seed: UInt64) -> GradientWallpaper {
        var random = SeededRandom(state: seed)
        let palette = randomPalette(using: &random, excluding: wallpaper.stops.map(\.color),
                                    sampling: wallpaper.stops.count)
        var result = wallpaper
        for index in result.stops.indices {
            result.stops[index].color = palette[index].color
        }
        return result
    }

    static func vary(stops: [GradientStop], seed: UInt64, selection: GradientShapeSelection = .random) -> GradientWallpaper {
        var random = SeededRandom(state: seed)
        let shape = resolveShape(selection, using: &random)
        let first = random.value(in: 0...0.10)
        let last = random.value(in: 0.90...1)
        let stops = spacedStops(stops, in: first...last, using: &random)
        return GradientWallpaper(seed: seed, stops: stops, geometry: makeGeometry(shape: shape, using: &random))
    }

    private static func resolveShape(_ selection: GradientShapeSelection, using random: inout SeededRandom) -> GradientShape {
        let rolled = GradientShape.allCases[random.index(count: GradientShape.allCases.count)]
        return selection.shape ?? rolled
    }

    private static func spacedStops(_ stops: [GradientStop], in range: ClosedRange<Double>,
                                    using random: inout SeededRandom) -> [GradientStop] {
        let spacing = (range.upperBound - range.lowerBound) / Double(stops.count - 1)
        return stops.enumerated().map { index, stop in
            let position: Double
            switch index {
            case 0: position = range.lowerBound
            case stops.count - 1: position = range.upperBound
            default: position = range.lowerBound + spacing * (Double(index) + random.value(in: -0.12...0.12))
            }
            return GradientStop(id: stop.id, color: stop.color, position: position)
        }
    }

    private static func randomPalette(using random: inout SeededRandom, excluding colors: [GradientColor],
                                      sampling count: Int? = nil) -> [GradientStop] {
        let index = random.index(count: palettes.count)
        let reversed = random.index(count: 2) == 1
        let selected = palette(at: index, reversed: reversed, sampling: count)
        if selected.map(\.color) == colors {
            return palette(at: (index + 1) % palettes.count, reversed: reversed, sampling: count)
        }
        return selected
    }

    private static func palette(at index: Int, reversed: Bool, sampling count: Int?) -> [GradientStop] {
        var colors = palettes[index].map(GradientColor.init(hex:))
        if reversed { colors.reverse() }
        let stops = colors.enumerated().map { index, color in
            GradientStop(id: index, color: color, position: Double(index) / Double(colors.count - 1))
        }
        guard let count, count != stops.count else { return stops }
        let ramp = GradientRamp(stops: stops)
        return (0..<count).map { index in
            let position = Double(index) / Double(count - 1)
            return GradientStop(id: index, color: ramp.color(at: position), position: position)
        }
    }

    private static func makeGeometry(shape: GradientShape, using random: inout SeededRandom) -> GradientGeometry {
        switch shape {
        case .linear:
            let center = random.center(in: 0.46...0.54)
            let angle = random.value(in: 0...2 * .pi)
            let x = cos(angle) / WallpaperCanvas.aspect
            let y = sin(angle)
            let length = random.value(in: 0.37...0.43) / max(abs(x), abs(y))
            let dx = x * length
            let dy = y * length
            return .linear(start: GradientPoint(x: center.x - dx, y: center.y - dy),
                           end: GradientPoint(x: center.x + dx, y: center.y + dy))
        case .radial:
            return .radial(center: random.center(in: 0.28...0.72), radius: random.value(in: 0.46...0.67))
        case .angular:
            return .angular(center: random.center(in: 0.28...0.72), startAngle: random.value(in: 0...1),
                            sweep: random.value(in: 0.40...0.64))
        }
    }

    private static let palettes: [[UInt32]] = [
        [0x182350, 0x6B61BB, 0xB6A6F0],
        [0x142143, 0x346CB1, 0x85D5EE],
        [0x103044, 0x256B78, 0x5CB9A7],
        [0x3E204B, 0xA4547D, 0xF1ACB0],
        [0x572C45, 0xCD6B74, 0xF6AF89],
        [0x382735, 0xA66F61, 0xF3CCAA],
        [0x203833, 0x557A62, 0xB4CFA4],
        [0x263646, 0x98B0C7],
        [0x27365A, 0x5A5FA4, 0x879AD4, 0xACDCE2],
        [0x482C55, 0x894E83, 0xCA7EA6, 0xF9D0BD],
        [0x253663, 0x7354A0, 0xAF649B, 0xDF8A9B, 0xF1B482],
        [0x19385C, 0x3F668E, 0x6E98A4, 0xA6BEB2, 0xD6DAC4],
        [0x162E51, 0x5274BD],
        [0x7B5142, 0xF0BE75],
        [0x605380, 0x9F81A7, 0xD3A6B8, 0xF3CBC1],
        [0x182222, 0x37534B, 0x608070, 0x89A989],
    ]

}

struct SeededRandom {
    var state: UInt64

    // SplitMix64 keeps the seed-to-settings mapping independent of Swift's random distributions.
    private mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58476D1CE4E5B9
        value = (value ^ (value >> 27)) &* 0x94D049BB133111EB
        return value ^ (value >> 31)
    }

    mutating func index(count: Int) -> Int {
        Int(next() % UInt64(count))
    }

    mutating func value(in range: ClosedRange<Double>) -> Double {
        let fraction = Double(next() >> 11) / 9_007_199_254_740_992
        return range.lowerBound + fraction * (range.upperBound - range.lowerBound)
    }

    fileprivate mutating func center(in range: ClosedRange<Double>) -> GradientPoint {
        GradientPoint(x: value(in: range), y: value(in: range))
    }
}
