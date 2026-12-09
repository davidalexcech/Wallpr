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
                try check(end.position - start.position >= 0.139, "Stops must stay separated at seed \(seed)")
                try check(start.color != end.color, "Adjacent stops must show different colors")
            }
        }
        try check(counts == [2, 3, 4, 5], "Random stop counts")
        try check(shapes == Set(GradientShape.allCases), "Random shape coverage")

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
        print("Passed fixed seeds, angular center and both sides of the sweep, device preview crops, and dithering")
        try await WallpaperEditing.run()
        try await WallpaperExportChecks.run()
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
                    if WallpaperGeneration.version9IDs.contains(id) && id != WallpaperGeneration.glassArcsID {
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
                    let a = GradientRenderer.starLight(x: px, y: py, seed: 39, complexity: 0)
                    let b = GradientRenderer.starLight(x: px, y: py, seed: 39, complexity: 1)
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
        let midpoint = GradientRamp(stops: stops).color(at: 0.5)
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
            try check(size.cropsCanvas == (device != .mac), "Show the crop only when the viewport crops the canvas")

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
