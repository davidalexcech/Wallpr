import CoreGraphics
import Foundation

@main
enum GradientGeneration {
    static func main() async throws {
        let fixtures: [(UInt64, GradientShape)] = [(0, .radial), (1, .angular), (3, .linear)]
        for (seed, shape) in fixtures {
            let wallpaper = GradientGenerator.generate(seed: seed)
            try check(wallpaper.seed == seed && wallpaper.geometry.shape == shape, "Seed \(seed) shape")
            try check(wallpaper == GradientGenerator.generate(seed: seed), "Seed \(seed) reproducibility")

            for selection in GradientShapeSelection.allCases where selection != .random {
                let selected = GradientGenerator.generate(seed: seed, selection: selection)
                try check(selected.geometry.shape == selection.shape, "Explicit \(selection) selection")
                try check(selected.stops == wallpaper.stops, "Shape changes preserve resolved stops")
            }

            for (width, height) in [(504, 327), (201, 437), (410, 590)] {
                let image = try GradientRenderer.image(for: wallpaper, width: width, height: height)
                try check(image.width == width && image.height == height, "Rendering at \(width) × \(height)")
                try check(image.colorSpace?.name == CGColorSpace.sRGB, "sRGB output")
            }
        }

        var counts: Set<Int> = []
        var shapes: Set<GradientShape> = []
        for seed in UInt64(0)..<256 {
            let wallpaper = GradientGenerator.generate(seed: seed)
            let stops = wallpaper.stops
            counts.insert(stops.count)
            shapes.insert(wallpaper.geometry.shape)
            try check(stops.first?.position == 0 && stops.last?.position == 1, "Ramp endpoints")
            for (start, end) in zip(stops, stops.dropFirst()) {
                try check(end.position - start.position >= 0.12, "Stops must stay separated at seed \(seed)")
                try check(start.color != end.color, "Adjacent stops must show different colors")
            }
        }
        try check(counts == [2, 3, 4, 5, 6, 7], "Random stop counts")
        try check(shapes == Set(GradientShape.allCases), "Random shape coverage")

        try checkOrbAndGrain()
        try checkPaletteFilters()
        try checkSquareCanvasAndGradients()
        try checkWaveStyles()
        try checkInkAndCaustics()
        try checkContourTerrain()
        try checkContourSymmetryAndBands()
        try checkNonGradientGeometryIndependence()
        try checkRampContinuity()
        try checkAngularSeam(sweep: 0.72)
        try checkAngularSeam(sweep: 1)
        try checkAngularReturn()
        try checkDevicePreviews()
        try checkDither()
        try checkLookAdjustments()
        try checkSymmetry()
        try checkMagneticFieldSeam()
        try checkStarCatalogue()
        try checkGrainAfterBlur()
        try checkExtendedArtwork()
        try checkGlassAndPatternVariation()
        print("Passed fixed seeds, angular center and both sides of the sweep, device preview crops, and dithering")
        try await GradientGPUChecks.run()
        try await WallpaperEditing.run()
        try await WallpaperExportChecks.run()
    }

    private static func checkOrbAndGrain() throws {
        let wallpaper = GradientGenerator.generate(seed: 71, selection: .linear)
        let look = WallpaperAdjustments(complexity: 30, tone: .default)
        func orb(_ wallpaper: GradientWallpaper, _ look: WallpaperAdjustments) throws -> Data {
            try pixels(in: GradientRenderer.image(for: wallpaper, width: 200, height: 200,
                adjustments: look, generatorID: WallpaperGeneration.orbID, backend: .cpu))
        }
        let first = try orb(wallpaper, look)
        try check(first == orb(wallpaper, look), "Orb is deterministic for the same design")
        let middle = (100 * 200 + 100) * 4
        let corner = (10 * 200 + 10) * 4
        try check(Int(first[middle + 1]) > Int(first[corner + 1]) + 60 &&
                  Int(first[middle + 2]) > Int(first[corner + 2]) + 60,
                  "Orb has a luminous colored center against a dark background")
        var detailed = look
        detailed.complexity = 95
        try check(first != orb(wallpaper, detailed), "Orb detail changes the glass layers")
        let other = GradientGenerator.generate(seed: 1701, selection: .linear)
        try check(first != orb(other, look), "Orb varies with the seed")

        let gray = GradientColor(hex: 0x808080)
        let flat = GradientWallpaper(seed: 23, stops: [
            GradientStop(id: 0, color: gray, position: 0), GradientStop(id: 1, color: gray, position: 1),
        ], geometry: .linear(start: GradientPoint(x: 0, y: 0), end: GradientPoint(x: 1, y: 1)))
        var legacy = WallpaperAdjustments(grain: 100, tone: .default)
        var expanded = legacy
        expanded.grainUsesExpandedRange = true
        func grainPixels(_ look: WallpaperAdjustments) throws -> Data {
            try pixels(in: GradientRenderer.image(for: flat, width: 100, height: 100, adjustments: look, backend: .cpu))
        }
        let oldPixels = try grainPixels(legacy), newPixels = try grainPixels(expanded)
        func spread(_ data: Data) -> Int {
            let values = stride(from: 0, to: data.count, by: 4).map { Int(data[$0]) }
            return values.max()! - values.min()!
        }
        try check(spread(newPixels) > spread(oldPixels) * 4, "Expanded grain is substantially stronger at 100")
        legacy.grain = 0
        expanded.grain = 0
        try check(try grainPixels(legacy) == grainPixels(expanded), "Grain at zero remains unchanged")
    }

    private static func checkPaletteFilters() throws {
        let tones = WallpaperTone.allCases
        let catalog = tones.flatMap { GradientGenerator.palettes(for: $0) }
        try check(catalog.count >= 150 && Set(catalog).count == catalog.count, "The palette catalog contains distinct ramps")
        for tone in tones {
            let palettes = GradientGenerator.palettes(for: tone)
            try check(palettes.count >= 25, "Every tone has a substantial collection")
            for seed in UInt64(0)..<300 {
                let generated = GradientGenerator.generate(seed: seed, tone: tone)
                let colors = generated.stops.map(\.color)
                try check(palettes.contains { swatches in
                    let candidate = swatches.map(GradientColor.init(hex:))
                    return colors == candidate || colors == Array(candidate.reversed())
                }, "Generation draws only from the selected tone")
                var composition = WallpaperComposition(gradient: generated)
                composition.adjustments.tone = tone
                composition.adjustments.toneIsPaletteFilter = true
                let next = WallpaperGeneration.result(of: .newWallpaper, from: composition, seed: seed + 1000)!
                let expected = GradientGenerator.generate(seed: seed + 1000, excluding: colors, tone: tone)
                try check(next.gradient == expected, "New Wallpaper uses the selected collection")
                let recolored = WallpaperGeneration.result(of: .newColors, from: composition, seed: seed + 2000)!
                let expectedColors = GradientGenerator.recolor(generated, seed: seed + 2000, tone: tone)
                try check(recolored.gradient == expectedColors, "New Colors uses the selected collection")
            }
        }
        // Dark collections should contain color journeys, not just variations of one hue.
        func chromaticHues(_ palette: [UInt32]) -> [Double] {
            palette.compactMap { hex in
                let color = GradientColor(hex: hex)
                let hi = max(color.red, color.green, color.blue)
                let lo = min(color.red, color.green, color.blue)
                let delta = hi - lo
                guard hi > 0.16, delta / hi > 0.22 else { return nil }
                var hue: Double
                if hi == color.red { hue = (color.green - color.blue) / delta }
                else if hi == color.green { hue = (color.blue - color.red) / delta + 2 }
                else { hue = (color.red - color.green) / delta + 4 }
                if hue < 0 { hue += 6 }
                return hue / 6
            }
        }
        for tone in [WallpaperTone.dark, .oled] {
            let ramps = GradientGenerator.palettes(for: tone)
            let varied = ramps.filter { palette in
                let hues = chromaticHues(palette)
                return hues.contains { first in hues.contains { second in
                    let distance = abs(first - second)
                    return min(distance, 1 - distance) > 0.11
                } }
            }
            try check(varied.count * 4 >= ramps.count * 3, "\(tone.title) palettes span more than one hue family")
        }
        let browser = GradientPalette.catalog
        try check(Set(browser.map(\.id)).count == browser.count, "Browser palette identities are unique")
        for tone in tones {
            let browsable = GradientPalette.filtered(tone: tone)
            for swatches in GradientGenerator.palettes(for: tone) {
                let colors = swatches.map(GradientColor.init(hex:))
                try check(browsable.contains { $0.colors == colors }, "Every generated palette can be selected in its tone collection")
            }
            try check(browsable.allSatisfy { $0.tone == tone }, "The browser tone filter excludes other collections")
        }
        let named = GradientPalette.filtered(search: "lAnTeRn")
        try check(!named.isEmpty && named.allSatisfy { $0.name.localizedCaseInsensitiveContains("lantern") },
                  "Palette search finds poetic names regardless of case")
        let blue = GradientPalette.filtered(search: "blue", tone: .oled)
        try check(!blue.isEmpty && blue.allSatisfy { $0.tone == .oled }, "Color search works with poetic names and tone filters")
        try check(!GradientPalette.filtered(search: "dark blue", tone: .dark).isEmpty,
                  "Multiple search terms can combine tone and color")
        try check(Set(browser.map(\.name)).count == browser.count, "Every palette has a distinct name")
        try check(GradientPalette.filtered(tone: .oled, colorCount: 5).allSatisfy { $0.tone == .oled && $0.colors.count >= 5 } &&
                  !GradientPalette.filtered(tone: .oled, colorCount: 5).isEmpty,
                  "Tone and color-count filters work together")
        var manuallySelected = WallpaperComposition(gradient: GradientGenerator.generate(seed: 77))
        manuallySelected.adjustments = WallpaperAdjustments(tone: .light)
        let originalGeometry = manuallySelected.gradient.geometry
        let chosen = GradientPalette.filtered(tone: .oled).first!
        GradientPalette.apply(chosen.stops(), to: &manuallySelected)
        try check(manuallySelected.gradient.stops == chosen.stops() && manuallySelected.gradient.geometry == originalGeometry &&
                  manuallySelected.adjustments.toneIsPaletteFilter && manuallySelected.adjustments.tone == .light,
                  "Manual selection applies exact editable colors without changing geometry or the generation filter")
        let black = GradientColor(hex: 0)
        try check(GradientGenerator.palettes(for: .oled).allSatisfy { $0.prefix(2) == [0, 0] },
                  "OLED ramps have a true-black region")
        let sample = GradientGenerator.generate(seed: 123, tone: .oled)
        try check(sample.stops.filter { $0.color == black }.count >= 2, "OLED generation preserves black stops")
        var filterLook = WallpaperAdjustments(tone: .light)
        filterLook.toneIsPaletteFilter = true
        var otherFilter = filterLook
        otherFilter.tone = .dark
        let first = try GradientRenderer.image(for: sample, width: 64, height: 64, adjustments: filterLook, backend: .cpu)
        let second = try GradientRenderer.image(for: sample, width: 64, height: 64, adjustments: otherFilter, backend: .cpu)
        try check(first.dataProvider?.data == second.dataProvider?.data, "The selected filter does not modify existing artwork")
    }

    private static func checkGlassAndPatternVariation() throws {
        let stops = [GradientStop(id: 0, color: GradientColor(hex: 0x182853), position: 0),
                     GradientStop(id: 1, color: GradientColor(hex: 0xF5A048), position: 1)]
        let wallpaper = GradientWallpaper(seed: 17, stops: stops,
            geometry: .linear(start: GradientPoint(x: 0.5, y: 0), end: GradientPoint(x: 0.5, y: 1)))
        var look = WallpaperAdjustments(blur: 80, tone: .default)
        let plainImage = try GradientRenderer.image(for: wallpaper, width: 100, height: 100, adjustments: look)
        let plain = try pixels(in: plainImage)
        look.glassPanes = 4
        let glassImage = try GradientRenderer.image(for: wallpaper, width: 100, height: 100, adjustments: look)
        let glass = try pixels(in: glassImage)
        for y in [15, 80] {
            let plainIndex = y * plainImage.bytesPerRow + 10 * 4
            let glassIndex = y * glassImage.bytesPerRow + 10 * 4
            try check((0..<3).allSatisfy { abs(Int(plain[plainIndex + $0]) - Int(glass[glassIndex + $0])) <= 1 },
                      "The clear pane interior preserves the underlying image and orientation: y \(y), plain \(Array(plain[plainIndex..<(plainIndex + 3)])), glass \(Array(glass[glassIndex..<(glassIndex + 3)]))")
        }
        let plainEdge = 50 * plainImage.bytesPerRow + 25 * 4
        let glassEdge = 50 * glassImage.bytesPerRow + 25 * 4
        try check(Int(glass[glassEdge]) - Int(glass[glassEdge - 4]) > Int(plain[plainEdge]) - Int(plain[plainEdge - 4]) + 8,
                  "Pane edges remain sharp over a blurred image")
        var other = wallpaper
        other = GradientWallpaper(seed: 10_017, stops: other.stops, geometry: other.geometry)
        for id in [WallpaperGeneration.prismsID, WallpaperGeneration.liquidInkID, WallpaperGeneration.liquidMetalID] {
            let first = try pixels(in: GradientRenderer.image(for: wallpaper, width: 96, height: 96, generatorID: id))
            let second = try pixels(in: GradientRenderer.image(for: other, width: 96, height: 96, generatorID: id))
            try check(first != second, "\(id) uses the full seed for variation")
        }
        let layers = WallpaperObject.generated(for: WallpaperGeneration.layeredPaperID, seed: 17, symmetry: 0)
        for style in [WaveStyle.soft, .layered] {
            func paper(_ complexity: Double, _ symmetry: Double) throws -> Data {
                try pixels(in: GradientRenderer.image(for: wallpaper, width: 100, height: 100,
                    adjustments: WallpaperAdjustments(complexity: complexity, symmetry: symmetry),
                    generatorID: WallpaperGeneration.layeredPaperID, waveStyle: style, objects: layers))
            }
            let baseline = try paper(80, 0)
            try check(baseline != paper(20, 0) && baseline != paper(80, 100),
                      "\(style) paper responds to complexity and symmetry")
        }
    }

    private static func checkSquareCanvasAndGradients() throws {
        try check(WallpaperCanvas.size == WallpaperSize(width: 6144, height: 6144), "Canvas is 6K square")
        let wallpaper = GradientWallpaper(seed: 6, stops: [
            GradientStop(id: 0, color: GradientColor(hex: 0x101010), position: 0),
            GradientStop(id: 1, color: GradientColor(hex: 0xE0E0E0), position: 1),
        ], geometry: .linear(start: GradientPoint(x: 0.2, y: 0.5), end: GradientPoint(x: 0.8, y: 0.5)))
        let image = try GradientRenderer.image(for: wallpaper, width: 512, height: 128,
                                               adjustments: WallpaperAdjustments(complexity: 100))
        let data = try pixels(in: image)
        let row = 64 * image.bytesPerRow
        let samples = (0..<512).map { Int(data[row + $0 * 4]) }
        try check(zip(samples, samples.dropFirst()).allSatisfy { $1 >= $0 - 1 },
                  "Gradient detail remains monotonic without bands or reflected ends")
        try check(Set(samples).count > 150, "Gradient has a continuous range of tones")
        try check(abs(samples[0] - samples[80]) <= 1 && abs(samples[440] - samples[511]) <= 1,
                  "Linear gradient extends its endpoint colors")
    }

    private static func checkWaveStyles() throws {
        let stops = [0xE02020, 0x30D040, 0x2040E0, 0xE0D020].enumerated().map {
            GradientStop(id: $0.offset, color: GradientColor(hex: UInt32($0.element)), position: Double($0.offset) / 3)
        }
        let wallpaper = GradientWallpaper(seed: 719, stops: stops,
            geometry: .linear(start: GradientPoint(x: 0, y: 0.5), end: GradientPoint(x: 1, y: 0.5)))
        let rendered = try WaveStyle.allCases.map { style in
            try GradientRenderer.image(for: wallpaper, width: 256, height: 256,
                                       viewport: WallpaperCanvas.size, generatorID: WallpaperGeneration.wavesID, waveStyle: style)
        }
        let flowing = try pixels(in: rendered[0])
        let soft = try pixels(in: rendered[1])
        let layered = try pixels(in: rendered[2])
        try check(flowing != soft && flowing != layered && soft != layered, "Wave styles render distinct artwork")
        let sourceColors = stops.map { [Int(($0.color.red * 255).rounded()), Int(($0.color.green * 255).rounded()), Int(($0.color.blue * 255).rounded())] }
        var found: Set<Int> = []
        for offset in stride(from: 0, to: layered.count, by: 4) {
            for (index, color) in sourceColors.enumerated() where (0..<3).allSatisfy({ abs(Int(layered[offset + $0]) - color[$0]) <= 1 }) {
                found.insert(index)
            }
        }
        try check(found.count == stops.count, "Layered waves use every editable color")
    }

    private static func checkInkAndCaustics() throws {
        let stops = [0xE02020, 0x30D040, 0x2040E0, 0xE0D020].enumerated().map {
            GradientStop(id: $0.offset, color: GradientColor(hex: UInt32($0.element)), position: Double($0.offset) / 3)
        }
        let wallpaper = GradientWallpaper(seed: 719, stops: stops,
            geometry: .linear(start: GradientPoint(x: 0, y: 0.5), end: GradientPoint(x: 1, y: 0.5)))
        for id in [WallpaperGeneration.liquidInkID, WallpaperGeneration.causticsID] {
            let low = try pixels(in: GradientRenderer.image(for: wallpaper, width: 256, height: 256,
                adjustments: WallpaperAdjustments(complexity: 0), generatorID: id))
            let high = try pixels(in: GradientRenderer.image(for: wallpaper, width: 256, height: 256,
                adjustments: WallpaperAdjustments(complexity: 100), generatorID: id))
            func variation(_ data: Data) -> Int {
                var total = 0
                for y in 0..<256 {
                    for x in 1..<256 {
                        let offset = (y * 256 + x) * 4
                        total += abs(Int(data[offset]) - Int(data[offset - 4]))
                    }
                }
                return total
            }
            try check(variation(high) > variation(low) * 2, "\(id) complexity spans a substantial detail range")
        }
        let styles = try WaveStyle.allCases.map { style in
            try pixels(in: GradientRenderer.image(for: wallpaper, width: 256, height: 256,
                adjustments: WallpaperAdjustments(complexity: 45), generatorID: WallpaperGeneration.causticsID, waveStyle: style))
        }
        try check(styles[0] != styles[1] && styles[1] != styles[2], "Caustics styles produce distinct artwork")
        let sourceColors = stops.map { [Int(($0.color.red * 255).rounded()), Int(($0.color.green * 255).rounded()), Int(($0.color.blue * 255).rounded())] }
        var found: Set<Int> = []
        for offset in stride(from: 0, to: styles[2].count, by: 4) {
            for (index, color) in sourceColors.enumerated() where (0..<3).allSatisfy({ abs(Int(styles[2][offset + $0]) - color[$0]) <= 1 }) {
                found.insert(index)
            }
        }
        try check(found.count == stops.count, "Layered caustics use every editable color")
        let symmetric = try pixels(in: GradientRenderer.image(for: wallpaper, width: 128, height: 128,
            adjustments: WallpaperAdjustments(complexity: 45, symmetry: 100), generatorID: WallpaperGeneration.causticsID))
        for y in 0..<128 {
            for x in 0..<128 {
                let a = (y * 128 + x) * 4, b = (y * 128 + 127 - x) * 4
                try check((0..<3).allSatisfy { abs(Int(symmetric[a + $0]) - Int(symmetric[b + $0])) <= 1 },
                          "Maximum caustics symmetry reflects the field")
            }
        }
        let spectrum = GradientRenderer.hypernovaStops(seed: 719)
        try check(spectrum == GradientRenderer.hypernovaStops(seed: 719) && spectrum != GradientRenderer.hypernovaStops(seed: 720),
                  "Hypernova spectrum is seeded and varied")
        for channel in [\GradientColor.red, \GradientColor.green, \GradientColor.blue] {
            let values = spectrum.map { $0.color[keyPath: channel] }
            try check((values.max() ?? 0) - (values.min() ?? 1) > 0.5, "Hypernova covers a broad color spectrum")
        }
    }

    private static func checkContourTerrain() throws {
        let wallpaper = GradientGenerator.generate(seed: 719, selection: .linear)
        let first = try GradientRenderer.image(for: wallpaper, width: 160, height: 160,
            viewport: WallpaperCanvas.size, generatorID: WallpaperGeneration.contoursID)
        let again = try GradientRenderer.image(for: wallpaper, width: 160, height: 160,
            viewport: WallpaperCanvas.size, generatorID: WallpaperGeneration.contoursID)
        let detailed = try GradientRenderer.image(for: wallpaper, width: 160, height: 160,
            adjustments: WallpaperAdjustments(complexity: 100), viewport: WallpaperCanvas.size,
            generatorID: WallpaperGeneration.contoursID)
        let layered = try GradientRenderer.image(for: wallpaper, width: 160, height: 160,
            viewport: WallpaperCanvas.size, generatorID: WallpaperGeneration.contoursID, contourStyle: .layered)
        let base = try pixels(in: first)
        try check(base != pixels(in: layered), "Flowing and layered contours are distinct")
        try check(base == pixels(in: again) && base != pixels(in: detailed),
                  "Contour terrain is seeded and complexity changes its lines")
    }

    private static func checkContourSymmetryAndBands() throws {
        let count = 4
        var used: Set<Int> = []
        for level in 0..<12 {
            let before = ContoursPattern.contourBandIndex(level: Double(level) + 0.49, count: count)
            let after = ContoursPattern.contourBandIndex(level: Double(level) + 0.51, count: count)
            try check(after == (before + 1) % count, "Each contour line changes to the next palette color")
            used.insert(before)
        }
        try check(used.count == count, "Contour bands use every palette color")
        let stops = [0xE02020, 0x30D040, 0x2040E0, 0xE0D020].enumerated().map {
            GradientStop(id: $0.offset, color: GradientColor(hex: UInt32($0.element)), position: Double($0.offset) / 3)
        }
        let colorful = GradientWallpaper(seed: 719, stops: stops,
            geometry: .linear(start: GradientPoint(x: 0, y: 0.5), end: GradientPoint(x: 1, y: 0.5)))
        let bandsImage = try GradientRenderer.image(for: colorful, width: 201, height: 201,
            adjustments: WallpaperAdjustments(complexity: 40, symmetry: 100),
            viewport: WallpaperCanvas.size, generatorID: WallpaperGeneration.contoursID, contourStyle: .layered)
        let bandPixels = try pixels(in: bandsImage)
        let colors = stops.map { [Int(($0.color.red * 255).rounded()), Int(($0.color.green * 255).rounded()), Int(($0.color.blue * 255).rounded())] }
        var found: Set<Int> = []
        for offset in stride(from: 0, to: bandPixels.count, by: 4) {
            for (index, color) in colors.enumerated() where (0..<3).allSatisfy({ abs(Int(bandPixels[offset + $0]) - color[$0]) <= 1 }) {
                found.insert(index)
            }
        }
        try check(found.count == stops.count, "Rendered contour bands use every palette color")
        let wallpaper = GradientGenerator.generate(seed: 719, selection: .linear)
        let symmetric = try GradientRenderer.image(for: wallpaper, width: 201, height: 201,
            adjustments: WallpaperAdjustments(complexity: 40, symmetry: 100),
            viewport: WallpaperCanvas.size, generatorID: WallpaperGeneration.contoursID)
        let symmetricPixels = try pixels(in: symmetric)
        var rotationalDifferences = 0
        for y in stride(from: 10, to: 191, by: 6) {
            for x in stride(from: 10, to: 191, by: 6) {
                let a = y * symmetric.bytesPerRow + x * 4
                let b = x * symmetric.bytesPerRow + (200 - y) * 4
                if (0..<3).contains(where: { abs(Int(symmetricPixels[a + $0]) - Int(symmetricPixels[b + $0])) > 2 }) {
                    rotationalDifferences += 1
                }
            }
        }
        try check(rotationalDifferences <= 2, "Full symmetry creates a centered radial field")
        let partial = try GradientRenderer.image(for: wallpaper, width: 201, height: 201,
            adjustments: WallpaperAdjustments(complexity: 40, symmetry: 50),
            viewport: WallpaperCanvas.size, generatorID: WallpaperGeneration.contoursID)
        let partialPixels = try pixels(in: partial)
        var differentHalves = 0
        for y in stride(from: 15, to: 186, by: 10) {
            for x in stride(from: 15, to: 96, by: 5) {
                let a = y * partial.bytesPerRow + x * 4
                let b = y * partial.bytesPerRow + (200 - x) * 4
                if abs(Int(partialPixels[a]) - Int(partialPixels[b])) > 4 { differentHalves += 1 }
            }
        }
        try check(differentHalves > 20, "Partial symmetry blends terrain rather than reflecting one half")
    }

    private static func checkNonGradientGeometryIndependence() throws {
        let stops = [
            GradientStop(id: 0, color: GradientColor(hex: 0x234385), position: 0),
            GradientStop(id: 1, color: GradientColor(hex: 0xE2B775), position: 1),
        ]
        let geometries: [GradientGeometry] = [
            .linear(start: GradientPoint(x: 0, y: 0.5), end: GradientPoint(x: 1, y: 0.5)),
            .radial(center: GradientPoint(x: 0.3, y: 0.7), radius: 0.5),
            .angular(center: GradientPoint(x: 0.6, y: 0.4), startAngle: 0.3, sweep: 0.6),
        ]
        for id in WallpaperGeneration.generators.map(\.id) where id != GradientGenerator.id {
            var results: [Data] = []
            for geometry in geometries {
                let wallpaper = GradientWallpaper(seed: 719, stops: stops, geometry: geometry)
                let image = try GradientRenderer.image(for: wallpaper, width: 96, height: 96,
                    framing: ArtworkTransform(x: 0.1, y: -0.1, scale: 1.2, rotation: 17),
                    adjustments: WallpaperAdjustments(complexity: 40, symmetry: 20),
                    viewport: WallpaperCanvas.size, generatorID: id,
                    warp: ArtworkWarp(center: GradientPoint(x: 0.3, y: 0.6), dx: 0.1, dy: -0.1))
                results.append(try pixels(in: image))
            }
            try check(results[0] == results[1] && results[1] == results[2],
                      "\(id) ignores saved linear, radial, and angular geometry")
        }
    }

    private static func checkExtendedArtwork() throws {
        let wallpaper = GradientWallpaper(seed: 719, stops: [
            GradientStop(id: 0, color: GradientColor(hex: 0x346281), position: 0),
            GradientStop(id: 1, color: GradientColor(hex: 0xB4D6EA), position: 1),
        ], geometry: .linear(start: GradientPoint(x: 0.1, y: 0.4), end: GradientPoint(x: 0.9, y: 0.6)))
        for id in WallpaperGeneration.generators.map(\.id) {
            let image = try GradientRenderer.image(for: wallpaper, width: 120, height: 80,
                                                   framing: ArtworkTransform(x: 2, y: -2, scale: 0.25), generatorID: id)
            let data = try pixels(in: image)
            for y in stride(from: 0, to: image.height, by: 9) {
                for x in stride(from: 0, to: image.width, by: 9) {
                    let offset = y * image.bytesPerRow + x * 4
                    if (WallpaperGeneration.version9IDs.contains(id) && id != WallpaperGeneration.glassArcsID) || id == WallpaperGeneration.prismsID || id == WallpaperGeneration.orbID {
                        try check(data[offset + 3] == 255, "\(id) keeps distant space opaque")
                    } else {
                        try check(data[offset] > 15 && data[offset + 1] > 15 && data[offset + 2] > 15,
                                  "\(id) fills distant views without black voids")
                    }
                }
            }
        }
    }

    private static func checkStarCatalogue() throws {
        var low = 0
        var high = 0
        for y in -80..<80 {
            for x in -80..<80 {
                // Sample several points per cell to find each fixed star's footprint.
                for offset in [0.2, 0.5, 0.8] {
                    let px = (Double(x) + offset) / 65
                    let py = (Double(y) + offset) / 65
                    let a = SpacePattern.starLight(x: px, y: py, seed: 39, complexity: 0)
                    let b = SpacePattern.starLight(x: px, y: py, seed: 39, complexity: 1)
                    try check(a == 0 || a == b, "Increasing star density retains existing stars")
                    if a > 0 { low += 1 }
                    if b > 0 { high += 1 }
                }
            }
        }
        try check(low > 0 && high > low * 3, "Complexity increases star density")
    }

    private static func checkMagneticFieldSeam() throws {
        let wallpaper = GradientWallpaper(seed: 719, stops: [
            GradientStop(id: 0, color: GradientColor(hex: 0x204080), position: 0),
            GradientStop(id: 1, color: GradientColor(hex: 0xE0C080), position: 1),
        ], geometry: .linear(start: GradientPoint(x: 0, y: 0.5), end: GradientPoint(x: 1, y: 0.5)))
        // Intermediate complexity must also join across the angle branch cut between the poles.
        for complexity in [0.0, 37.0, 100.0] {
            let image = try GradientRenderer.image(for: wallpaper, width: 400, height: 400,
                adjustments: WallpaperAdjustments(complexity: complexity, symmetry: 100),
                viewport: WallpaperCanvas.size, generatorID: WallpaperGeneration.magneticFieldsID)
            let data = try pixels(in: image)
            let above = 199 * image.bytesPerRow + 200 * 4
            let below = 200 * image.bytesPerRow + 200 * 4
            for channel in 0..<3 {
                try check(abs(Int(data[above + channel]) - Int(data[below + channel])) <= 2,
                          "Magnetic field lines join across the pole axis at complexity \(complexity)")
            }
        }
    }

    private static func checkGrainAfterBlur() throws {
        let wallpaper = GradientWallpaper(seed: 44, stops: [
            GradientStop(id: 0, color: GradientColor(hex: 0x2060A0), position: 0),
            GradientStop(id: 1, color: GradientColor(hex: 0xE0A040), position: 1),
        ], geometry: .linear(start: GradientPoint(x: 0.5, y: 0), end: GradientPoint(x: 0.5, y: 1)))
        let smooth = try GradientRenderer.image(for: wallpaper, width: 120, height: 100,
                                                adjustments: WallpaperAdjustments(blur: 80))
        let textured = try GradientRenderer.image(for: wallpaper, width: 120, height: 100,
                                                  adjustments: WallpaperAdjustments(grain: 80, blur: 80))
        let a = try pixels(in: smooth)
        let b = try pixels(in: textured)
        let row = 50 * textured.bytesPerRow
        let differences = (10..<110).map { abs(Int(a[row + $0 * 4]) - Int(b[row + $0 * 4])) }
        try check(differences.filter { $0 >= 4 }.count > 30, "Grain remains visible over strong blur")
        let top = 10 * textured.bytesPerRow + 60 * 4
        let bottom = 90 * textured.bytesPerRow + 60 * 4
        try check(b[top] < b[bottom], "Adding grain after blur keeps the image orientation")
    }

    private static func checkSymmetry() throws {
        var wallpaper = GradientGenerator.generate(seed: 9, selection: .linear)
        wallpaper.geometry = .linear(start: GradientPoint(x: 0, y: 0.5), end: GradientPoint(x: 1, y: 0.5))
        let image = try GradientRenderer.image(for: wallpaper, width: 200, height: 130,
                                               adjustments: WallpaperAdjustments(symmetry: 100),
                                               viewport: WallpaperCanvas.size)
        let data = try pixels(in: image)
        for x in [5, 40, 85] {
            let left = 65 * image.bytesPerRow + x * 4
            let right = 65 * image.bytesPerRow + (199 - x) * 4
            for channel in 0..<3 {
                try check(abs(Int(data[left + channel]) - Int(data[right + channel])) <= 1,
                          "Full symmetry mirrors the artwork around the canvas center")
            }
        }
        for id in [WallpaperGeneration.wavesID, WallpaperGeneration.contoursID] + WallpaperGeneration.version6IDs + WallpaperGeneration.version7IDs + WallpaperGeneration.version8IDs + WallpaperGeneration.version9IDs {
            let asymmetric = try GradientRenderer.image(for: wallpaper, width: 120, height: 80, generatorID: id)
            let symmetric = try GradientRenderer.image(for: wallpaper, width: 120, height: 80,
                                                       adjustments: WallpaperAdjustments(symmetry: 100), generatorID: id)
            try check(pixels(in: asymmetric) != pixels(in: symmetric), "\(id) responds to symmetry")
        }
    }

    private static func checkLookAdjustments() throws {
        let color = GradientColor(red: 0.2, green: 0.5, blue: 0.8)
        let neutral = GradientRenderer.adjusted(color, brightness: 0, saturation: 0)
        try check(abs(neutral.x - color.red) < 1e-12 && abs(neutral.y - color.green) < 1e-12 &&
                  abs(neutral.z - color.blue) < 1e-12, "Neutral Look preserves the original color")
        let grey = GradientRenderer.adjusted(color, brightness: 0, saturation: -100)
        try check(abs(grey.x - grey.y) < 1e-12 && abs(grey.y - grey.z) < 1e-12, "Minimum color produces grey")
        let vivid = GradientRenderer.adjusted(color, brightness: 0, saturation: 100)
        try check(vivid.z > color.blue && vivid.x < color.red && (0...1).contains(vivid.x) &&
                  (0...1).contains(vivid.y) && (0...1).contains(vivid.z), "Maximum color increases saturation without clipping")
        try check(GradientRenderer.adjusted(color, brightness: -100, saturation: 0) == SIMD3(repeating: 0) &&
                  GradientRenderer.adjusted(color, brightness: 100, saturation: 0) == SIMD3(repeating: 1),
                  "Brightness endpoints are black and white")
        let brighter = GradientRenderer.adjusted(color, brightness: 50, saturation: 0)
        try check(brighter.x > color.red && brighter.y > color.green && brighter.z > color.blue && brighter.z < 1,
                  "Brightness lifts channels smoothly before the endpoint")
    }

    private static func checkRampContinuity() throws {
        let ramp = GradientRamp(stops: [
            GradientStop(id: 0, color: GradientColor(hex: 0x182350), position: 0),
            GradientStop(id: 1, color: GradientColor(hex: 0x6B61BB), position: 0.4),
            GradientStop(id: 2, color: GradientColor(hex: 0xB6A6F0), position: 1),
        ])
        let center = ramp.color(at: 0.4)
        let delta = 0.0001
        let leftSlope = (center.red - ramp.color(at: 0.4 - delta).red) / delta
        let rightSlope = (ramp.color(at: 0.4 + delta).red - center.red) / delta
        try check(leftSlope > 0.1 && abs(leftSlope - rightSlope) < 0.001,
                  "A middle color joins at a continuous slope without flattening")
    }

    private static func checkAngularSeam(sweep: Double) throws {
        let wallpaper = GradientWallpaper(
            seed: 0,
            stops: [
                GradientStop(id: 0, color: GradientColor(hex: 0x5A2287), position: 0),
                GradientStop(id: 1, color: GradientColor(hex: 0xB8E45C), position: 1),
            ],
            geometry: .angular(center: GradientPoint(x: 0.5, y: 0.5), startAngle: 0, sweep: sweep)
        )
        let image = try GradientRenderer.image(for: wallpaper, width: 257, height: 257)
        let data = try pixels(in: image)
        let repeated = try GradientRenderer.image(for: wallpaper, width: 257, height: 257)
        try check(data == pixels(in: repeated), "Same resolved settings render identical pixels")
        let soft = try GradientRenderer.image(for: wallpaper, width: 257, height: 257,
                                               adjustments: WallpaperAdjustments(blur: 100))
        let softPixels = try pixels(in: soft)

        let before = 127 * image.bytesPerRow + 246 * 4
        let after = 129 * image.bytesPerRow + 246 * 4
        for channel in 0..<3 {
            try check(abs(Int(data[before + channel]) - Int(data[after + channel])) <= 1,
                      "Angular seam differs by more than one 8-bit level")
            let coreLeft = 128 * image.bytesPerRow + 126 * 4
            let coreRight = 128 * image.bytesPerRow + 130 * 4
            if channel == 1 {
                try check(abs(Int(softPixels[coreLeft + channel]) - Int(softPixels[coreRight + channel])) <
                          abs(Int(data[coreLeft + channel]) - Int(data[coreRight + channel])),
                          "Blur softens the initially sharp angular center")
            }
        }
        let opposite = 128 * image.bytesPerRow + 10 * 4
        try check(abs(Int(data[opposite + 1]) - Int(data[after + 1])) > 50, "Angular ramp shows both colors")
    }

    private static func checkAngularReturn() throws {
        let sweep = 0.58
        let center = GradientPoint(x: 0.5, y: 0.5)
        let stops = [
            GradientStop(id: 0, color: GradientColor(hex: 0x182350), position: 0),
            GradientStop(id: 1, color: GradientColor(hex: 0xFFC948), position: 0.42),
            GradientStop(id: 2, color: GradientColor(hex: 0x482148), position: 1),
        ]
        let wallpaper = GradientWallpaper(seed: 91, stops: stops,
                                          geometry: .angular(center: center, startAngle: 0, sweep: sweep))
        let image = try GradientRenderer.image(for: wallpaper, width: 641, height: 641)
        let data = try pixels(in: image)

        func offset(at turn: Double) -> Int {
            let radians = turn * 2 * .pi
            let x = 320 + Int((250 * cos(radians)).rounded())
            let y = 320 + Int((250 * sin(radians)).rounded())
            return y * image.bytesPerRow + x * 4
        }

        let forward = offset(at: sweep * 0.42)
        let backward = offset(at: 1 - (1 - sweep) * 0.42)
        for channel in 0..<3 {
            try check(abs(Int(data[forward + channel]) - Int(data[backward + channel])) <= 3,
                      "Both sides of the sweep reach the same middle color")
        }
        try check(data[backward + 1] > 170, "The return arc passes through the bright middle color")
        let pivot = 320 * image.bytesPerRow + 320 * 4
        let midpoint = GradientRamp(stops: stops, smoothEnds: true).color(at: 0.5)
        try check(abs(Int(data[pivot + 1]) - Int((midpoint.green * 255).rounded())) <= 1,
                  "The pivot uses a color from the palette")
    }

    private static func checkDevicePreviews() throws {
        let wallpaper = GradientWallpaper(
            seed: 70,
            stops: [
                GradientStop(id: 0, color: GradientColor(hex: 0x082643), position: 0),
                GradientStop(id: 1, color: GradientColor(hex: 0xE2B98C), position: 1),
            ],
            geometry: .linear(start: GradientPoint(x: 0, y: 0.5), end: GradientPoint(x: 1, y: 0.5))
        )
        let ramp = GradientRamp(stops: wallpaper.stops)
        for device in WallpaperDevice.allCases {
            let size = device.size
            let crop = size.canvasCrop
            try check(abs(crop.midX - 0.5) <= 1e-12 && abs(crop.midY - 0.5) <= 1e-12 &&
                      abs((crop.width / crop.height) * WallpaperCanvas.aspect - size.aspect) <= 1e-12,
                      "\(device.name) uses a centered crop at the device aspect ratio")
            try check(size.cropsCanvas, "Every device crops the square canvas")

            let draft = size.downsampled(by: 4)
            let preview = try GradientRenderer.image(for: wallpaper, width: draft.width, height: draft.height, viewport: size)
            let full = try GradientRenderer.image(for: wallpaper, width: size.width, height: size.height)
            let previewPixels = try pixels(in: preview)
            let fullPixels = try pixels(in: full)
            for fraction in [0.01, 0.25, 0.5, 0.75, 0.99] {
                let previewX = Int(fraction * Double(draft.width))
                let fullX = Int(fraction * Double(size.width))
                let previewOffset = draft.height / 2 * preview.bytesPerRow + previewX * 4
                let fullOffset = size.height / 2 * full.bytesPerRow + fullX * 4
                let masterX = crop.minX + crop.width * (Double(previewX) + 0.5) / Double(draft.width)
                let expected = ramp.color(at: masterX)
                try check(abs(Int(previewPixels[previewOffset]) - Int((expected.red * 255).rounded())) <= 1,
                          "The preview samples the intended part of the original wallpaper")
                for channel in 0..<3 {
                    try check(abs(Int(previewPixels[previewOffset + channel]) - Int(fullPixels[fullOffset + channel])) <= 2,
                              "\(device.name) preview and full-size render show the same framing")
                }
            }
        }
    }

    private static func checkDither() throws {
        let wallpaper = GradientWallpaper(
            seed: 0,
            stops: [
                GradientStop(id: 0, color: GradientColor(hex: 0x181818), position: 0),
                GradientStop(id: 1, color: GradientColor(hex: 0x191919), position: 1),
            ],
            geometry: .linear(start: GradientPoint(x: 0, y: 0.5), end: GradientPoint(x: 1, y: 0.5))
        )
        let image = try GradientRenderer.image(for: wallpaper, width: 256, height: 64)
        let data = try pixels(in: image)
        let levels = (0..<64).map { Int(data[$0 * image.bytesPerRow + 128 * 4]) }
        try check(Set(levels) == [24, 25], "Dithering blends the two nearest 8-bit levels")
        let average = Double(levels.reduce(0, +)) / Double(levels.count)
        try check(abs(average - 24.5) <= 0.2, "Dithering preserves the average color")
    }

    private static func pixels(in image: CGImage) throws -> Data {
        guard let data = image.dataProvider?.data else { throw Failure(description: "Missing pixel data") }
        return data as Data
    }

    private static func check(_ condition: @autoclosure () throws -> Bool, _ message: String) throws {
        guard try condition() else { throw Failure(description: message) }
    }

    private struct Failure: Error, CustomStringConvertible {
        let description: String
    }
}
