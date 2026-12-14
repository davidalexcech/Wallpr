import Foundation

enum GradientGenerator {
    static let id = "gradient"

    static func generate(seed: UInt64, selection: GradientShapeSelection = .random,
                         excluding colors: [GradientColor] = [], tone: WallpaperTone = .default) -> GradientWallpaper {
        var random = SeededRandom(state: seed)
        let shape = resolveShape(selection, using: &random)
        let palette = randomPalette(using: &random, excluding: colors, tone: tone)
        let stops = spacedStops(palette, in: 0...1, using: &random)
        return GradientWallpaper(seed: seed, stops: stops, geometry: makeGeometry(shape: shape, using: &random))
    }

    static func recolor(_ wallpaper: GradientWallpaper, seed: UInt64, tone: WallpaperTone = .default) -> GradientWallpaper {
        var random = SeededRandom(state: seed)
        let palette = randomPalette(using: &random, excluding: wallpaper.stops.map(\.color),
                                    tone: tone, sampling: wallpaper.stops.count)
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
                                      tone: WallpaperTone, sampling count: Int? = nil) -> [GradientStop] {
        let palettes = palettes(for: tone)
        let index = random.index(count: palettes.count)
        let reversed = random.index(count: 2) == 1
        let selected = palette(palettes[index], reversed: reversed, sampling: count)
        if selected.map(\.color) == colors {
            return palette(palettes[(index + 1) % palettes.count], reversed: reversed, sampling: count)
        }
        return selected
    }

    private static func palette(_ swatches: [UInt32], reversed: Bool, sampling count: Int?) -> [GradientStop] {
        var colors = swatches.map(GradientColor.init(hex:))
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

    private static let paletteGroups: [WallpaperTone: [[UInt32]]] = {
        Dictionary(grouping: GradientPalette.catalog, by: \.tone).mapValues { $0.map(\.swatches) }
    }()

    static func palettes(for tone: WallpaperTone) -> [[UInt32]] {
        paletteGroups[tone] ?? []
    }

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
