import CoreGraphics
import Foundation

@main
enum GradientGeneration {
    static func main() async throws {
        try check(GradientColor(hex: 0x00A3FF).hexString == "#00A3FF", "HEX preserves leading zeroes")
        try check(GradientColor(red: 0.5, green: 0, blue: 1).hexString == "#8000FF", "HEX rounds to nearest byte")
        try checkColorConversionAndBounds()
        let canvas = WallpaperCanvas.size
        try check(canvas.previewSize(displayPixels: 1200) == WallpaperSize(width: 1280, height: 1280),
                  "Retina preview rounds up to the next resolution step")
        try check(canvas.previewSize(displayPixels: 7000) == canvas, "Zoom never exceeds native resolution")
        let portrait = WallpaperDevice.iPhone.size.previewSize(displayPixels: 1500)
        try check(portrait.height == 1536 && abs(portrait.aspect - WallpaperDevice.iPhone.size.aspect) < 0.001,
                  "Portrait preview preserves the device aspect")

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

        try checkGrain()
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
        try checkLuminousForms()
        try checkMarbleFlow()
        try checkSilkenCurrent()
        try checkChromaticWhirl()
        try checkAdaptiveGlow()
        try checkVaporDrift()
        try checkSpectralFlow()
        try checkSoftHorizon()
        try checkDarkMaterialPalettes()
        try checkOverlays()
        try checkMagneticFieldSeam()
        try checkStarCatalogue()
        for seed in UInt64(0)..<100 {
            let bodies = WallpaperObject.generated(for: WallpaperGeneration.planetsID, seed: seed, symmetry: 20, creationComplexity: 100) ?? []
            for a in bodies {
                for b in bodies where a.planetModel.relativeDiameter < b.planetModel.relativeDiameter {
                    try check(a.radius <= b.radius, "Generated bodies preserve diameter ordering")
                }
            }
        }
        for seed in UInt64(0)..<20 {
            for cell in -20...20 {
                for i in 0...20 {
                    let y = Double(i) / 20 / 110
                    let x = Double(cell) / 110
                    let left = SpacePattern.starLight(x: x - 0.00000001, y: y, seed: seed, complexity: 1)
                    let right = SpacePattern.starLight(x: x + 0.00000001, y: y, seed: seed, complexity: 1)
                    try check(abs(left - right) < 0.001, "Stars remain continuous at cell boundaries")
                }
            }
        }
        try checkGrainAfterBlur()
        try checkExtendedArtwork()
        try checkGlassAndPatternVariation()
        print("Passed fixed seeds, angular center and both sides of the sweep, device preview crops, and dithering")
        try await GradientGPUChecks.run()
        try await WallpaperEditing.run()
        try await WallpaperExportChecks.run()
    }

    private static func checkColorConversionAndBounds() throws {
        guard let p3 = CGColorSpace(name: CGColorSpace.displayP3),
              let color = CGColor(colorSpace: p3, components: [0.8, 0.4, 0.2, 1]),
              let converted = GradientColor(converting: color) else {
            throw Failure(description: "Display P3 conversion failed")
        }
        try check(converted.isValid && converted.red > 0.84 && converted.green < 0.39 && converted.blue < 0.16,
                  "P3 components are color matched before storing sRGB")
        let sRGB = CGColor(srgbRed: 0.5, green: 0.25, blue: 1, alpha: 1)
        try check(GradientColor(converting: sRGB)?.hexString == "#8040FF", "sRGB input retains its values")

        var wallpaper = GradientGenerator.generate(seed: 55)
        for width in [0, -1, 8193, Int.max] {
            do {
                _ = try GradientRenderer.image(for: wallpaper, width: width, height: 16)
                throw Failure(description: "Accepted invalid bitmap width \(width)")
            } catch GradientRenderer.RenderError.invalidSize {}
        }
        wallpaper.stops.removeAll()
        do {
            _ = try GradientRenderer.image(for: wallpaper, width: 16, height: 16)
            throw Failure(description: "Accepted a missing ramp")
        } catch GradientRenderer.RenderError.invalidArtwork {}
    }

    private static func checkGrain() throws {
        let gray = GradientColor(hex: 0x808080)
        let flat = GradientWallpaper(seed: 23, stops: [
            GradientStop(id: 0, color: gray, position: 0), GradientStop(id: 1, color: gray, position: 1),
        ], geometry: .linear(start: GradientPoint(x: 0, y: 0), end: GradientPoint(x: 1, y: 1)))
        let quiet = try pixels(in: GradientRenderer.image(for: flat, width: 100, height: 100, adjustments: WallpaperAdjustments(grain: 0), backend: .cpu))
        let noisy = try pixels(in: GradientRenderer.image(for: flat, width: 100, height: 100, adjustments: WallpaperAdjustments(grain: 100), backend: .cpu))
        func spread(_ data: Data) throws -> Int {
            let values = stride(from: 0, to: data.count, by: 4).map { Int(data[$0]) }
            guard let hi = values.max(), let lo = values.min() else { throw Failure(description: "Missing grain pixels") }
            return hi - lo
        }
        try check(spread(noisy) > spread(quiet) + 100, "Grain spans a visible range")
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
                guard let next = WallpaperGeneration.result(of: .newWallpaper, from: composition, seed: seed + 1000) else {
                    throw Failure(description: "Missing generated palette")
                }
                let expected = GradientGenerator.generate(seed: seed + 1000, excluding: colors, tone: tone)
                try check(next.gradient == expected, "New Wallpaper uses the selected collection")
                guard let recolored = WallpaperGeneration.result(of: .newColors, from: composition, seed: seed + 2000) else {
                    throw Failure(description: "Missing generated palette")
                }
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
        let colorful = GradientPalette.filtered(category: .colorful)
        try check(colorful.count >= 6 && colorful.contains { $0.name == "Neon Currents" } &&
                  colorful.allSatisfy { $0.category == .colorful && $0.colors.count >= 5 } &&
                  !GradientPalette.filtered(category: .standard).contains { $0.name == "Neon Currents" },
                  "Colorful has its own curated collection, including Neon Currents")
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
        guard let chosen = GradientPalette.filtered(tone: .oled).first else { throw Failure(description: "Missing OLED palette") }
        GradientPalette.apply(chosen.stops(), to: &manuallySelected)
        try check(manuallySelected.gradient.stops == chosen.stops() && manuallySelected.gradient.geometry == originalGeometry &&
                  manuallySelected.adjustments.tone == .light,
                  "Manual selection applies exact editable colors without changing geometry or the generation filter")
        let black = GradientColor(hex: 0)
        try check(GradientGenerator.palettes(for: .oled).allSatisfy { $0.prefix(2) == [0, 0] },
                  "OLED ramps have a true-black region")
        let sample = GradientGenerator.generate(seed: 123, tone: .oled)
        try check(sample.stops.filter { $0.color == black }.count >= 2, "OLED generation preserves black stops")
        let filterLook = WallpaperAdjustments(tone: .light)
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
        try check(samples[80] > samples[0] && samples[511] > samples[440],
                  "Linear gradient covers the full canvas even when handles are inset")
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
                    viewport: WallpaperCanvas.size, generatorID: id)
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
                    if WallpaperGeneration.isSpace(id) || id == WallpaperGeneration.cosmicVeilID || id == WallpaperGeneration.silkenCurrentID || id == WallpaperGeneration.chromaticWhirlID || id == WallpaperGeneration.luminousMistID || id == "radiant-core" || id == WallpaperGeneration.prismsID || id == WallpaperGeneration.natureID {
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
        for id in WallpaperGeneration.definitions.map(\.id).filter({ $0 != GradientGenerator.id && !WallpaperGeneration.usesColorOnlyControls($0) }) {
            let asymmetric = try GradientRenderer.image(for: wallpaper, width: 120, height: 80, generatorID: id)
            let symmetric = try GradientRenderer.image(for: wallpaper, width: 120, height: 80,
                                                       adjustments: WallpaperAdjustments(symmetry: 100), generatorID: id)
            try check(pixels(in: asymmetric) != pixels(in: symmetric), "\(id) responds to symmetry")
        }
    }

    private static func checkLuminousForms() throws {
        let ids = ["cosmic-veil", "silken-current", "chromatic-whirl", "molten-reflections",
                   "crystal-planes", "luminous-mist", "pigment-burst", "radiant-core", "optical-orbits", WallpaperGeneration.vaporDriftID, WallpaperGeneration.spectralFlowID, WallpaperGeneration.fluidChromeID, WallpaperGeneration.softHorizonID]
        let wallpaper = GradientGenerator.generate(seed: 91, selection: .linear)
        var reversed = wallpaper
        reversed.flipColors()
        for id in ids {
            func render(_ wallpaper: GradientWallpaper, _ complexity: Double) throws -> Data {
                try pixels(in: GradientRenderer.image(for: wallpaper, width: 96, height: 96,
                    adjustments: WallpaperAdjustments(complexity: complexity), generatorID: id))
            }
            let base = try render(wallpaper, 0)
            try check(base == render(wallpaper, 0), "\(id) renders deterministically")
            if !WallpaperGeneration.usesColorOnlyControls(id) {
                try check(base != render(wallpaper, 100), "\(id) responds to complexity")
            }
            try check(base != render(reversed, 0), "\(id) uses the editable palette")
            for seed in UInt64(0)..<12 {
                let candidate = GradientGenerator.generate(seed: seed, selection: .linear)
                for symmetry in [0.0, 100.0] {
                    _ = try GradientRenderer.image(for: candidate, width: 48, height: 48,
                        adjustments: WallpaperAdjustments(complexity: Double(seed % 2) * 100, symmetry: symmetry),
                        generatorID: id, backend: .cpu)
                }
            }
        }
        func flare(_ detail: Double) throws -> Data {
            try pixels(in: GradientRenderer.image(for: wallpaper, width: 160, height: 160,
                adjustments: WallpaperAdjustments(complexity: detail),
                generatorID: "radiant-core", backend: .cpu))
        }
        let soft = try flare(0), detailed = try flare(100)
        var visiblyChanged = 0
        for offset in stride(from: 0, to: soft.count, by: 4) {
            if (0..<3).contains(where: { abs(Int(soft[offset + $0]) - Int(detailed[offset + $0])) >= 5 }) {
                visiblyChanged += 1
            }
        }
        try check(visiblyChanged > 160 * 160 / 20,
                  "Radiant Core complexity visibly changes the square gradient and diagonals")
        let first = WallpaperGeneration.patternVariation(seed: 91).z
        let second = WallpaperGeneration.patternVariation(seed: 92).z
        let angle = PrismaticFlarePattern.orientation(variation: first, symmetry: 0)
        try check(angle != PrismaticFlarePattern.orientation(variation: second, symmetry: 0) &&
                  abs(PrismaticFlarePattern.orientation(variation: first, symmetry: 0.5) - angle * 0.5) < 0.000001 &&
                  PrismaticFlarePattern.orientation(variation: first, symmetry: 1) == 0,
                  "Radiant Core seed rotates the structure and symmetry smoothly aligns it")
        let diagonalPoint = PrismaticFlarePattern.starGlow(u: 0.06, v: 0.06)
        let axialPoint = PrismaticFlarePattern.starGlow(u: 0.06 * sqrt(2), v: 0)
        try check(diagonalPoint > axialPoint * 1.5,
                  "Radiant Core star points toward the square gradient diagonals")
        func positioned(_ center: GradientPoint, backend: GradientRenderer.Backend) throws -> CGImage {
            try GradientRenderer.image(for: wallpaper, width: 120, height: 120,
                adjustments: WallpaperAdjustments(complexity: 65, symmetry: 100), generatorID: "radiant-core",
                radiantCenter: center, backend: backend)
        }
        let centeredImage = try positioned(GradientPoint(x: 0.5, y: 0.5), backend: .cpu)
        let shiftedImage = try positioned(GradientPoint(x: 0.7, y: 0.6), backend: .cpu)
        let centeredData = try pixels(in: centeredImage), shiftedData = try pixels(in: shiftedImage)
        for y in stride(from: 10, to: 95, by: 13) {
            for x in stride(from: 10, to: 90, by: 11) {
                for channel in 0..<3 {
                    let a = y * centeredImage.bytesPerRow + x * 4 + channel
                    let mirror = (119 - y) * centeredImage.bytesPerRow + (119 - x) * 4 + channel
                    let moved = (y + 12) * shiftedImage.bytesPerRow + (x + 24) * 4 + channel
                    try check(abs(Int(centeredData[a]) - Int(centeredData[mirror])) <= 1,
                              "Radiant Core gradient is symmetric around the star")
                    try check(abs(Int(centeredData[a]) - Int(shiftedData[moved])) <= 1,
                              "Moving the star translates the entire gradient without changing its shape")
                }
            }
        }
        if GradientGPU.supports("radiant-core") {
            let metal = try pixels(in: positioned(GradientPoint(x: 0.7, y: 0.6), backend: .gpu))
            let totalError = zip(shiftedData, metal).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }
            try check(Double(totalError) / Double(metal.count) < 0.5, "Moved star has matching CPU and Metal output")
        }
    }

    private static func checkMarbleFlow() throws {
        let stops = [GradientStop(id: 0, color: GradientColor(hex: 0x240a37), position: 0),
                     GradientStop(id: 1, color: GradientColor(hex: 0xf0b0ff), position: 1)]
        let wallpaper = GradientWallpaper(seed: 91, stops: stops,
            geometry: .linear(start: GradientPoint(x: 0, y: 0), end: GradientPoint(x: 1, y: 1)))
        let image = try GradientRenderer.image(for: wallpaper, width: 256, height: 256,
            adjustments: WallpaperAdjustments(complexity: 55), viewport: WallpaperCanvas.size,
            generatorID: WallpaperGeneration.cosmicVeilID, backend: .cpu)
        let data = try pixels(in: image)
        var dark = 0, colored = 0
        for offset in stride(from: 0, to: data.count, by: 4) {
            if data[offset] < 12 && data[offset + 1] < 12 && data[offset + 2] < 12 { dark += 1 }
            if data[offset] > 45 && Int(data[offset + 2]) > Int(data[offset + 1]) + 8 { colored += 1 }
        }
        try check(dark > 256 * 256 / 8, "Marbled field preserves dark negative space")
        try check(colored > 256 * 256 / 20, "Marbled field retains visible palette-colored pigment")
        let variation = WallpaperGeneration.patternVariation(seed: wallpaper.seed)
        let free = MarbleFlowPattern.vortices(variation: variation, symmetry: 0)
        let balanced = MarbleFlowPattern.vortices(variation: variation, symmetry: 1)
        try check(free != balanced && balanced[0].x < 0 && balanced[1].x > 0,
                  "Symmetry changes the underlying flow rather than folding coordinates")
        let symmetrical = try GradientRenderer.image(for: wallpaper, width: 256, height: 256,
            adjustments: WallpaperAdjustments(complexity: 55, symmetry: 100), viewport: WallpaperCanvas.size,
            generatorID: WallpaperGeneration.cosmicVeilID, backend: .cpu)
        let balancedPixels = try pixels(in: symmetrical)
        var different = 0
        for y in 0..<256 {
            for x in 0..<128 {
                let a = y * symmetrical.bytesPerRow + x * 4
                let b = y * symmetrical.bytesPerRow + (255 - x) * 4
                if abs(Int(balancedPixels[a]) - Int(balancedPixels[b])) > 8 { different += 1 }
            }
        }
        try check(different > 256 * 128 / 12, "Full symmetry preserves independently evolving halves")
    }

    private static func checkSilkenCurrent() throws {
        let wallpaper = GradientWallpaper(seed: 91, stops: [
            GradientStop(id: 0, color: GradientColor(hex: 0x020914), position: 0),
            GradientStop(id: 1, color: GradientColor(hex: 0x1265b8), position: 0.55),
            GradientStop(id: 2, color: GradientColor(hex: 0xc7e9ff), position: 1),
        ], geometry: .linear(start: GradientPoint(x: 0, y: 0), end: GradientPoint(x: 1, y: 1)))
        func image(_ look: WallpaperAdjustments, framing: ArtworkTransform = ArtworkTransform()) throws -> CGImage {
            try GradientRenderer.image(for: wallpaper, width: 144, height: 144, framing: framing,
                adjustments: look, viewport: WallpaperCanvas.size,
                generatorID: WallpaperGeneration.silkenCurrentID, backend: .cpu)
        }
        let base = try pixels(in: image(WallpaperAdjustments(complexity: 45)))
        let detail = try pixels(in: image(WallpaperAdjustments(complexity: 100)))
        let symmetry = try image(WallpaperAdjustments(complexity: 45, symmetry: 100))
        let symmetryPixels = try pixels(in: symmetry)
        try check(base != detail && base != symmetryPixels, "Folds respond to complexity and symmetry")
        try check(base != pixels(in: image(WallpaperAdjustments(grain: 65, complexity: 45))), "Folds respond to grain")
        try check(base != pixels(in: image(WallpaperAdjustments(complexity: 45, blur: 60))), "Folds respond to blur")
        try check(base != pixels(in: image(WallpaperAdjustments(complexity: 45), framing: ArtworkTransform(rotation: 35))), "Folds respond to rotation")
        let grey = try pixels(in: image(WallpaperAdjustments(saturation: -100, complexity: 45)))
        for offset in stride(from: 0, to: grey.count, by: 4) {
            try check(abs(Int(grey[offset]) - Int(grey[offset + 1])) <= 1 &&
                      abs(Int(grey[offset]) - Int(grey[offset + 2])) <= 1,
                      "Minimum saturation produces neutral folds")
        }
        var differences = 0
        for y in 0..<144 {
            for x in 0..<72 {
                let a = y * symmetry.bytesPerRow + x * 4
                let b = y * symmetry.bytesPerRow + (143 - x) * 4
                if abs(Int(symmetryPixels[a + 2]) - Int(symmetryPixels[b + 2])) > 5 { differences += 1 }
            }
        }
        try check(differences > 144 * 72 / 20, "Symmetry balances fold geometry without mirroring pixels")
    }

    private static func checkChromaticWhirl() throws {
        let colors: [UInt32] = [0x100025, 0x1829b7, 0x02cafa, 0xe810c9, 0xff2444, 0xffc45b]
        let wallpaper = GradientWallpaper(seed: 91, stops: colors.enumerated().map {
            GradientStop(id: $0.offset, color: GradientColor(hex: $0.element),
                         position: Double($0.offset) / Double(colors.count - 1))
        }, geometry: .linear(start: GradientPoint(x: 0, y: 0), end: GradientPoint(x: 1, y: 1)))
        func image(_ look: WallpaperAdjustments, framing: ArtworkTransform = ArtworkTransform()) throws -> CGImage {
            try GradientRenderer.image(for: wallpaper, width: 192, height: 192, framing: framing,
                adjustments: look, viewport: WallpaperCanvas.size,
                generatorID: WallpaperGeneration.chromaticWhirlID, backend: .cpu)
        }
        let base = try pixels(in: image(WallpaperAdjustments(complexity: 45)))
        let detail = try pixels(in: image(WallpaperAdjustments(complexity: 100)))
        let symmetrical = try image(WallpaperAdjustments(complexity: 45, symmetry: 100))
        let symmetryPixels = try pixels(in: symmetrical)
        try check(base != detail && base != symmetryPixels, "Liquid forms respond to complexity and symmetry")
        try check(base != pixels(in: image(WallpaperAdjustments(grain: 65, complexity: 45))), "Liquid forms respond to grain")
        try check(base != pixels(in: image(WallpaperAdjustments(complexity: 45, blur: 60))), "Liquid forms respond to blur")
        try check(base != pixels(in: image(WallpaperAdjustments(complexity: 45), framing: ArtworkTransform(rotation: 35))), "Liquid forms respond to rotation")
        let grey = try pixels(in: image(WallpaperAdjustments(saturation: -100, complexity: 45)))
        for offset in stride(from: 0, to: grey.count, by: 4) {
            try check(abs(Int(grey[offset]) - Int(grey[offset + 1])) <= 1 &&
                      abs(Int(grey[offset]) - Int(grey[offset + 2])) <= 1,
                      "Minimum saturation produces neutral liquid")
        }
        var blue = 0, red = 0, different = 0
        for y in 0..<192 {
            for x in 0..<192 {
                let a = y * symmetrical.bytesPerRow + x * 4
                let r = Int(base[a]), g = Int(base[a + 1]), b = Int(base[a + 2])
                if b > r + 30 && b > g + 10 { blue += 1 }
                if r > b + 30 && r > g + 10 { red += 1 }
                if x < 96 {
                    let opposite = y * symmetrical.bytesPerRow + (191 - x) * 4
                    if abs(Int(symmetryPixels[a]) - Int(symmetryPixels[opposite])) > 8 { different += 1 }
                }
            }
        }
        try check(blue > 100 && red > 100, "Editable palette produces multiple distinct colors")
        try check(different > 192 * 96 / 12, "Symmetric liquid evolves independently on both sides")
    }

    private static func checkAdaptiveGlow() throws {
        let wallpaper = GradientWallpaper(seed: 91, stops: [
            GradientStop(id: 0, color: GradientColor(hex: 0x000000), position: 0),
            GradientStop(id: 1, color: GradientColor(hex: 0x0349ff), position: 0.45),
            GradientStop(id: 2, color: GradientColor(hex: 0xf3f6ff), position: 1),
        ], geometry: .linear(start: GradientPoint(x: 0, y: 0), end: GradientPoint(x: 1, y: 1)))
        let landscape = WallpaperSize(width: 3, height: 2)
        let portrait = WallpaperSize(width: 2, height: 3)
        func image(_ look: WallpaperAdjustments, shape: WallpaperSize) throws -> CGImage {
            try GradientRenderer.image(for: wallpaper, width: 150, height: 150,
                adjustments: look, viewport: WallpaperSize(width: 150, height: 150),
                shapeViewport: shape, generatorID: WallpaperGeneration.luminousMistID, backend: .cpu)
        }
        let baseline = try pixels(in: image(WallpaperAdjustments(), shape: landscape))
        let ignored = WallpaperAdjustments(saturation: -100, grain: 90, complexity: 100, blur: 80, symmetry: 100)
        try check(baseline == pixels(in: image(ignored, shape: landscape)),
                  "Hidden look settings do not alter the color-only design")
        try check(baseline != pixels(in: image(WallpaperAdjustments(), shape: portrait)),
                  "Glow shape adapts to target aspect")
        func glass(_ look: WallpaperAdjustments, shape: WallpaperSize) throws -> Data {
            try pixels(in: GradientRenderer.image(for: wallpaper, width: 150, height: 150,
                adjustments: look, viewport: WallpaperSize(width: 150, height: 150),
                shapeViewport: shape, generatorID: WallpaperGeneration.opticalOrbitsID, backend: .cpu))
        }
        let glassLandscape = try glass(WallpaperAdjustments(), shape: landscape)
        try check(glassLandscape == glass(ignored, shape: landscape),
                  "Hidden look settings do not alter the glass discs")
        try check(glassLandscape != glass(WallpaperAdjustments(), shape: portrait),
                  "Glass discs adapt their arrangement to screen orientation")
        for device in [WallpaperDevice.mac, .iPhone, .iPadPortrait, .iPadLandscape] {
            let size = device.size
            let render = try GradientRenderer.image(for: wallpaper, width: 120, height: 120,
                viewport: size, generatorID: WallpaperGeneration.luminousMistID, backend: .cpu)
            let data = try pixels(in: render)
            for (x, y) in [(0, 60), (119, 60), (60, 0), (60, 119)] {
                let edge = y * render.bytesPerRow + x * 4
                try check(data[edge] <= 5 && data[edge + 1] <= 5 && data[edge + 2] <= 5,
                          "\(device.name) keeps the entire glow inside its viewport")
            }
            if device == .mac || device == .iPhone {
                for y in [0, 3, 7] {
                    for x in [45, 60, 75] {
                        let offset = y * render.bytesPerRow + x * 4
                        try check(data[offset] <= 3 && data[offset + 1] <= 3 && data[offset + 2] <= 3,
                                  "\(device.name) keeps its top camera area dark")
                    }
                }
            }
            let center = 75 * render.bytesPerRow + 60 * 4
            try check(data[center] > 35 || data[center + 1] > 35 || data[center + 2] > 35,
                      "\(device.name) retains its illuminated center")
            if device == .iPadPortrait || device == .iPadLandscape {
                let xEdge = 60 * render.bytesPerRow + 10 * 4
                let yEdge = 10 * render.bytesPerRow + 60 * 4
                let longSide = device == .iPadPortrait ? xEdge : yEdge
                let shortSide = device == .iPadPortrait ? yEdge : xEdge
                try check(Int(data[shortSide + 2]) > Int(data[longSide + 2]) + 5,
                          "\(device.name) fills toward the short sides and leaves wider long-side margins")
            }
            for y in stride(from: 4, to: 116, by: 13) {
                for x in stride(from: 4, to: 60, by: 11) {
                    for channel in 0..<3 {
                        let pixel = y * render.bytesPerRow + x * 4 + channel
                        let opposite = y * render.bytesPerRow + (119 - x) * 4 + channel
                        try check(abs(Int(data[pixel]) - Int(data[opposite])) <= 1,
                                  "\(device.name) keeps the glow horizontally symmetric")
                        if device == .iPadPortrait || device == .iPadLandscape {
                            let vertical = (119 - y) * render.bytesPerRow + x * 4 + channel
                            try check(abs(Int(data[pixel]) - Int(data[vertical])) <= 1,
                                      "\(device.name) keeps the glow vertically symmetric")
                        }
                    }
                }
            }
        }
        let phone = try GradientRenderer.image(for: wallpaper, width: 120, height: 120,
            viewport: WallpaperDevice.iPhone.size, generatorID: WallpaperGeneration.luminousMistID, backend: .cpu)
        let phoneData = try pixels(in: phone)
        for y in [46, 55, 64] {
            for x in [45, 59, 74] {
                for channel in 0..<3 {
                    let upper = y * phone.bytesPerRow + x * 4 + channel
                    let lower = (148 - y) * phone.bytesPerRow + x * 4 + channel
                    try check(abs(Int(phoneData[upper]) - Int(phoneData[lower])) <= 5,
                              "Phone glow retains its complete symmetric falloff around its lowered center")
                }
            }
        }
        let canvas = try GradientRenderer.image(for: wallpaper, width: 120, height: 120,
            viewport: WallpaperCanvas.size, generatorID: WallpaperGeneration.luminousMistID, backend: .cpu)
        let canvasData = try pixels(in: canvas)
        for y in stride(from: 4, to: 116, by: 13) {
            for x in stride(from: 4, to: 116, by: 11) {
                for channel in 0..<3 {
                    let pixel = y * canvas.bytesPerRow + x * 4 + channel
                    let transposed = x * canvas.bytesPerRow + y * 4 + channel
                    let opposite = (119 - y) * canvas.bytesPerRow + (119 - x) * 4 + channel
                    try check(abs(Int(canvasData[pixel]) - Int(canvasData[transposed])) <= 1 &&
                              abs(Int(canvasData[pixel]) - Int(canvasData[opposite])) <= 1,
                              "Square canvas glow is symmetric in all directions")
                }
            }
        }
        var recolored = wallpaper
        recolored.stops[1].color = GradientColor(hex: 0x08d510)
        let green = try GradientRenderer.image(for: recolored, width: 150, height: 150,
            viewport: WallpaperSize(width: 150, height: 150), shapeViewport: landscape,
            generatorID: WallpaperGeneration.luminousMistID, backend: .cpu)
        try check(baseline != pixels(in: green), "Glow uses the editable palette")
        let preview = try GradientRenderer.image(for: wallpaper, width: 150, height: 100,
            viewport: landscape, generatorID: WallpaperGeneration.luminousMistID, backend: .cpu)
        let previewData = try pixels(in: preview)
        let square = try image(WallpaperAdjustments(), shape: landscape)
        let squareData = try pixels(in: square)
        for y in stride(from: 4, to: 96, by: 13) {
            for x in stride(from: 4, to: 146, by: 17) {
                for channel in 0..<3 {
                    let a = y * preview.bytesPerRow + x * 4 + channel
                    let b = (y + 25) * square.bytesPerRow + x * 4 + channel
                    try check(abs(Int(previewData[a]) - Int(squareData[b])) <= 1,
                              "Device preview matches the center crop of its square export")
                }
            }
        }
    }

    private static func checkVaporDrift() throws {
        let wallpaper = GradientWallpaper(seed: 91, stops: [
            GradientStop(id: 0, color: GradientColor(hex: 0x080018), position: 0),
            GradientStop(id: 1, color: GradientColor(hex: 0x682693), position: 0.5),
            GradientStop(id: 2, color: GradientColor(hex: 0xffc0ed), position: 1),
        ], geometry: .linear(start: GradientPoint(x: 0, y: 0), end: GradientPoint(x: 1, y: 1)))
        func render(_ look: WallpaperAdjustments) throws -> CGImage {
            try GradientRenderer.image(for: wallpaper, width: 160, height: 160, adjustments: look,
                                       generatorID: WallpaperGeneration.vaporDriftID, backend: .cpu)
        }
        let normal = try render(WallpaperAdjustments(complexity: 0))
        let detail = try render(WallpaperAdjustments(complexity: 100))
        let balanced = try render(WallpaperAdjustments(complexity: 0, symmetry: 100))
        let base = try pixels(in: normal), detailed = try pixels(in: detail), symmetrical = try pixels(in: balanced)
        try check(base != detailed && base != symmetrical, "Cloud detail and symmetry both change the field")
        var top = 0, bottom = 0, horizontalDifferences = 0
        for x in 0..<160 {
            for channel in 0..<3 {
                top += Int(base[20 * normal.bytesPerRow + x * 4 + channel])
                bottom += Int(base[140 * normal.bytesPerRow + x * 4 + channel])
            }
        }
        for y in 20..<140 {
            for x in 2..<158 {
                let offset = y * normal.bytesPerRow + x * 4
                if abs(Int(base[offset]) - Int(base[offset + 8])) > 2 { horizontalDifferences += 1 }
            }
        }
        try check(top > bottom * 2 && horizontalDifferences > 500,
                  "Clouds retain a bright upper area, darker lower area, and visible wisps")
        try check(try pixels(in: render(WallpaperAdjustments(complexity: 0))) == base,
                  "Clouds are deterministic for the same seed")
    }

    private static func checkSpectralFlow() throws {
        let wallpaper = GradientWallpaper(seed: 91, stops: [
            GradientStop(id: 0, color: GradientColor(hex: 0x042D88), position: 0),
            GradientStop(id: 1, color: GradientColor(hex: 0x00BFE4), position: 0.5),
            GradientStop(id: 2, color: GradientColor(hex: 0xD5F9FF), position: 1),
        ], geometry: .linear(start: GradientPoint(x: 0, y: 0), end: GradientPoint(x: 1, y: 1)))
        func render(_ look: WallpaperAdjustments, framing: ArtworkTransform = ArtworkTransform()) throws -> Data {
            try pixels(in: GradientRenderer.image(for: wallpaper, width: 128, height: 128,
                framing: framing, adjustments: look, generatorID: WallpaperGeneration.spectralFlowID, backend: .cpu))
        }
        let base = try render(WallpaperAdjustments())
        for (name, look) in [("Complexity", WallpaperAdjustments(complexity: 100)),
                             ("Symmetry", WallpaperAdjustments(symmetry: 100))] {
            let modified = try render(look)
            var changed = 0
            for offset in stride(from: 0, to: base.count, by: 4) {
                if (0..<3).contains(where: { abs(Int(base[offset + $0]) - Int(modified[offset + $0])) >= 4 }) { changed += 1 }
            }
            try check(changed > 128 * 128 / 50, "\(name) visibly changes the curved flow")
        }
        try check(base != render(WallpaperAdjustments(saturation: -100)) &&
                  base != render(WallpaperAdjustments(grain: 50)) &&
                  base != render(WallpaperAdjustments(blur: 30)) &&
                  base != render(WallpaperAdjustments(), framing: ArtworkTransform(rotation: 35)),
                  "Shared color, grain, blur and rotation controls affect the curved flow")
        let repeated = try render(WallpaperAdjustments())
        try check(repeated == base, "Curved flow remains deterministic")
        let alternate = GradientWallpaper(seed: 123, stops: wallpaper.stops, geometry: wallpaper.geometry)
        let varied = try pixels(in: GradientRenderer.image(for: alternate, width: 128, height: 128,
            adjustments: WallpaperAdjustments(complexity: 55), generatorID: WallpaperGeneration.spectralFlowID, backend: .cpu))
        let original = try render(WallpaperAdjustments(complexity: 55))
        var variedPixels = 0
        for offset in stride(from: 0, to: original.count, by: 4) {
            if (0..<3).contains(where: { abs(Int(original[offset + $0]) - Int(varied[offset + $0])) >= 8 }) { variedPixels += 1 }
        }
        try check(variedPixels > 128 * 128 / 5,
                  "New variations change the glass field and its underlying colors across the canvas")
        if GradientGPU.supports(WallpaperGeneration.spectralFlowID) {
            for seed: UInt64 in [9, 91, 123] {
                let sample = GradientWallpaper(seed: seed, stops: wallpaper.stops, geometry: wallpaper.geometry)
                for look in [WallpaperAdjustments(), WallpaperAdjustments(complexity: 100, symmetry: 100)] {
                    func output(_ backend: GradientRenderer.Backend) throws -> Data {
                        try pixels(in: GradientRenderer.image(for: sample, width: 96, height: 96,
                            adjustments: look, generatorID: WallpaperGeneration.spectralFlowID, backend: backend))
                    }
                    let cpu = try output(.cpu), gpu = try output(.gpu)
                    let error = zip(cpu, gpu).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }
                    try check(Double(error) / Double(cpu.count) < 0.1,
                              "Glass ripples match between CPU and Metal at slider extremes")
                }
            }
        }
    }

    private static func checkSoftHorizon() throws {
        let wallpaper = GradientWallpaper(seed: 91, stops: [
            GradientStop(id: 0, color: GradientColor(hex: 0x080451), position: 0),
            GradientStop(id: 1, color: GradientColor(hex: 0x302bd2), position: 0.5),
            GradientStop(id: 2, color: GradientColor(hex: 0xe6bfff), position: 1),
        ], geometry: .linear(start: GradientPoint(x: 0, y: 0), end: GradientPoint(x: 1, y: 1)))
        let size = WallpaperSize(width: 200, height: 120)
        func render(_ look: WallpaperAdjustments, _ seed: UInt64) throws -> CGImage {
            let design = GradientWallpaper(seed: seed, stops: wallpaper.stops, geometry: wallpaper.geometry)
            return try GradientRenderer.image(for: design, width: size.width, height: size.height,
                adjustments: look, viewport: size, generatorID: WallpaperGeneration.softHorizonID, backend: .cpu)
        }
        let normal = try render(WallpaperAdjustments(complexity: 40), 91)
        let data = try pixels(in: normal)
        let differentSeed = try pixels(in: render(WallpaperAdjustments(complexity: 40), 92))
        try check(data != differentSeed, "Soft Horizon varies its cloud contours by seed")
        let balanced = try render(WallpaperAdjustments(complexity: 40, symmetry: 100), 91)
        let symmetric = try pixels(in: balanced)
        for y in stride(from: 5, to: size.height - 5, by: 11) {
            for x in stride(from: 4, to: size.width / 2, by: 9) {
                for channel in 0..<3 {
                    let left = y * balanced.bytesPerRow + x * 4 + channel
                    let right = y * balanced.bytesPerRow + (size.width - 1 - x) * 4 + channel
                    try check(abs(Int(symmetric[left]) - Int(symmetric[right])) <= 1,
                              "Soft Horizon balances smoothly across its center")
                }
            }
        }
        for y in 1..<size.height {
            for x in 1..<size.width {
                let offset = y * normal.bytesPerRow + x * 4
                for channel in 0..<3 {
                    let here = Int(data[offset + channel])
                    try check(abs(here - Int(data[offset + channel - 4])) <= 8 &&
                              abs(here - Int(data[offset + channel - normal.bytesPerRow])) <= 8,
                              "Soft Horizon has no sharp contours")
                }
            }
        }
    }

    private static func checkDarkMaterialPalettes() throws {
        let palettes = GradientPalette.catalog.filter { $0.tone == .dark || $0.tone == .oled }
        try check(!palettes.isEmpty, "Dark palettes are present")
        for palette in palettes {
            let wallpaper = GradientWallpaper(seed: 91, stops: palette.stops(),
                geometry: .linear(start: GradientPoint(x: 0, y: 0), end: GradientPoint(x: 1, y: 1)))
            for id in [WallpaperGeneration.silkenCurrentID, WallpaperGeneration.chromaticWhirlID, WallpaperGeneration.vaporDriftID, WallpaperGeneration.spectralFlowID, WallpaperGeneration.fluidChromeID, WallpaperGeneration.softHorizonID] {
                let image = try GradientRenderer.image(for: wallpaper, width: 72, height: 72,
                    adjustments: WallpaperAdjustments(complexity: 55), viewport: WallpaperCanvas.size,
                    generatorID: id, backend: .cpu)
                let data = try pixels(in: image)
                var dark = 0, lit = 0, minimum = 255, maximum = 0
                for offset in stride(from: 0, to: data.count, by: 4) {
                    let peak = Int(max(data[offset], data[offset + 1], data[offset + 2]))
                    minimum = min(minimum, peak); maximum = max(maximum, peak)
                    if peak < 8 { dark += 1 }
                    if peak > 40 { lit += 1 }
                }
                try check(lit > 50 && maximum - minimum > 30,
                          "\(palette.name) retains visible material detail in \(id)")
                if id == WallpaperGeneration.silkenCurrentID {
                    try check(dark > 10, "\(palette.name) retains dark space around folds")
                }
            }
        }
    }

    private static func checkOverlays() throws {
        let wallpaper = GradientGenerator.generate(seed: 812, selection: .linear)
        for definition in WallpaperGeneration.definitions {
            try check(WallpaperGeneration.supportsPixelOverlay(definition.id), "Pixel is available for \(definition.id)")
        }
        var legacy = WallpaperAdjustments()
        legacy.glassPanes = 24
        let encodedLegacy = try JSONEncoder().encode(legacy)
        let decodedLegacy = try JSONDecoder().decode(WallpaperAdjustments.self, from: encodedLegacy)
        try check(decodedLegacy.overlay == .glassPanes && decodedLegacy.glassPanes == 24,
                  "Saved glass settings without new keys keep working")
        var pixel = decodedLegacy
        pixel.selectOverlay(.pixel)
        pixel.pixelIntensity = 100
        let decoded = try JSONDecoder().decode(WallpaperAdjustments.self, from: JSONEncoder().encode(pixel))
        try check(decoded == pixel && decoded.overlay == .pixel, "Overlay choice and intensity survive a round trip")
        func image(_ look: WallpaperAdjustments) throws -> CGImage {
            try GradientRenderer.image(for: wallpaper, width: 512, height: 512,
                adjustments: look, viewport: WallpaperCanvas.size, backend: .cpu)
        }
        var off = pixel
        off.selectOverlay(.off)
        var zero = pixel
        zero.pixelIntensity = 0
        let base = try pixels(in: image(off))
        try check(base == pixels(in: image(zero)), "Zero pixel intensity leaves the artwork unchanged")
        let textured = try pixels(in: image(pixel))
        try check(base != textured, "Pixel adds visible fine texture")
        for definition in WallpaperGeneration.definitions {
            let plainImage = try GradientRenderer.image(for: wallpaper, width: 256, height: 256,
                adjustments: off, viewport: WallpaperCanvas.size, generatorID: definition.id)
            let pixelImage = try GradientRenderer.image(for: wallpaper, width: 256, height: 256,
                adjustments: pixel, viewport: WallpaperCanvas.size, generatorID: definition.id)
            try check(pixels(in: plainImage) != pixels(in: pixelImage),
                      "Pixel affects \(definition.id)")
        }
        var noGlass = pixel
        noGlass.glassPanes = 0
        try check(textured == pixels(in: image(noGlass)), "Pixel and glass are mutually exclusive")
        var blurred = pixel
        blurred.blur = 25
        var blurredOff = blurred
        blurredOff.selectOverlay(.off)
        try check(pixels(in: image(blurred)) != pixels(in: image(blurredOff)),
                  "Pixel remains visible after blur")
        func flat(_ color: UInt32, _ look: WallpaperAdjustments, size: Int = 512) throws -> Data {
            let solid = GradientWallpaper(seed: 812, stops: [
                GradientStop(id: 0, color: GradientColor(hex: color), position: 0),
                GradientStop(id: 1, color: GradientColor(hex: color), position: 1),
            ], geometry: .linear(start: GradientPoint(x: 0, y: 0), end: GradientPoint(x: 1, y: 1)))
            let rendered = try GradientRenderer.image(for: solid, width: size, height: size,
                adjustments: look, viewport: WallpaperCanvas.size, backend: .cpu)
            return try pixels(in: rendered)
        }
        func difference(_ a: Data, _ b: Data) -> Double {
            Double(zip(a, b).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }) / Double(a.count)
        }
        let blackBase = try flat(0x000000, off)
        let blackPixel = try flat(0x000000, pixel)
        let darkDifference = difference(try flat(0x050a12, off), try flat(0x050a12, pixel))
        let midDifference = difference(try flat(0x245082, off), try flat(0x245082, pixel))
        let lightDifference = difference(try flat(0xb0d7fa, off), try flat(0xb0d7fa, pixel))
        try check(blackBase == blackPixel, "Pixel preserves black OLED areas")
        try check(darkDifference < 0.1 && midDifference > darkDifference + 0.1 && lightDifference > midDifference,
                  "Pixel texture responds to the brightness of its underlying color")
        let bluePixels = try flat(0x245082, pixel)
        for offset in stride(from: 0, to: bluePixels.count, by: 4) {
            try check(bluePixels[offset + 2] > bluePixels[offset], "Pixel retains the color of blue surfaces")
        }
        try check(try flat(0xb0d7fa, off, size: 128) == flat(0xb0d7fa, pixel, size: 128),
                  "Unresolvable thumbnail texture fades without aliasing")
    }

    private static func checkLookAdjustments() throws {
        let color = GradientColor(red: 0.2, green: 0.5, blue: 0.8)
        let neutral = GradientRenderer.adjusted(color, saturation: 0)
        try check(abs(neutral.x - color.red) < 1e-12 && abs(neutral.y - color.green) < 1e-12 &&
                  abs(neutral.z - color.blue) < 1e-12, "Neutral Look preserves the original color")
        let grey = GradientRenderer.adjusted(color, saturation: -100)
        try check(abs(grey.x - grey.y) < 1e-12 && abs(grey.y - grey.z) < 1e-12, "Minimum color produces grey")
        let vivid = GradientRenderer.adjusted(color, saturation: 100)
        try check(vivid.z > color.blue && vivid.x < color.red && (0...1).contains(vivid.x) &&
                  (0...1).contains(vivid.y) && (0...1).contains(vivid.z), "Maximum color increases saturation without clipping")
        for value in [0.07, 0.23, 0.5, 0.77] {
            let neutral = GradientRenderer.adjusted(GradientColor(red: value, green: value, blue: value), saturation: 100)
            try check(abs(neutral.x - value) < 0.000001 && abs(neutral.y - value) < 0.000001 && abs(neutral.z - value) < 0.000001,
                      "Saturation does not amplify rounding noise in neutral colors")
        }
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
        let repeated = try GradientRenderer.image(for: wallpaper, width: 256, height: 64)
        try check(data == pixels(in: repeated), "Fixed-seed dither is reproducible")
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

func removeTestDirectory(_ url: URL) {
    do { try FileManager.default.removeItem(at: url) }
    catch CocoaError.fileNoSuchFile { return }
    catch { print("Test cleanup failed for \(url.lastPathComponent): \(error)") }
}
