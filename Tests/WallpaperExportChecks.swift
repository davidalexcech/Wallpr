import CoreGraphics
import Foundation
import ImageIO

enum WallpaperExportChecks {
    static func run() async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { removeTestDirectory(directory) }

        let wallpaper = WallpaperComposition(gradient: GradientWallpaper(
            seed: 39,
            stops: [
                GradientStop(id: 0, color: GradientColor(hex: 0x17406C), position: 0),
                GradientStop(id: 1, color: GradientColor(hex: 0x59ADC3), position: 1),
            ],
            geometry: .linear(start: GradientPoint(x: 0, y: 0.5), end: GradientPoint(x: 1, y: 0.5))
        ), shapeSelection: .linear)
        try checkDevicePlan(wallpaper, directory: directory)
        try checkDeviceLookExport(wallpaper, directory: directory)
        try checkAdaptiveGlowExport(wallpaper, directory: directory)
        try checkAdaptiveShapeExport(wallpaper, directory: directory)
        try checkFormats(wallpaper, directory: directory)
        try checkGeneratorExports(wallpaper, directory: directory)
        try checkWaveStyleExports(wallpaper, directory: directory)
        try checkContourStyleExports(wallpaper, directory: directory)
        try checkEditableGeneratorExports(wallpaper, directory: directory)
        try await checkCancellation(wallpaper, directory: directory)
        var blurred = wallpaper
        blurred.adjustments.blur = 20
        blurred.adjustments.grain = 18
        try await checkLargeSnapshot(blurred, directory: directory)
        print("Passed sRGB PNG, JPEG and HEIF, device and custom dimensions, atomic replacement, cancellation, and a blurred 6K export during editing")
    }

    private static func checkDeviceLookExport(_ composition: WallpaperComposition, directory: URL) throws {
        var design = composition
        design.generatorID = WallpaperGeneration.fluidChromeID
        design.deviceLooks = DeviceLooks()
        design.deviceLooks?[.iPhone] = DeviceLook(complexity: 90, symmetry: 45)
        let size = WallpaperSize(width: 128, height: 128)
        let fitted = design.fitted(for: .iPhone)
        let url = directory.appending(path: "device-look.png")
        try WallpaperExporter.write(WallpaperExportRequest(composition: fitted, size: size, format: .png),
                                    to: WallpaperExportDestination(url: url))
        let exported = try load(url, size: size, format: .png)
        let expected = try GradientRenderer.image(for: design.gradient, width: size.width, height: size.height,
                                                   adjustments: fitted.adjustments, viewport: size,
                                                   generatorID: design.generatorID)
        for (x, y) in [(0.23, 0.41), (0.50, 0.50), (0.70, 0.61)] {
            try check(pixel(exported, fractionX: x, fractionY: y) == pixel(expected, fractionX: x, fractionY: y),
                      "The exported image contains the selected device look")
        }
        try check(fitted.adjustments.complexity != design.adjustments.complexity,
                  "A device look does not change the shared composition")
    }

    private static func checkAdaptiveShapeExport(_ composition: WallpaperComposition, directory: URL) throws {
        var design = composition
        for id in [WallpaperGeneration.opticalOrbitsID, WallpaperGeneration.softHorizonID] {
        design.generatorID = id
        for (index, screen) in [WallpaperSize(width: 150, height: 100), WallpaperSize(width: 100, height: 150)].enumerated() {
            let square = WallpaperSize(width: 150, height: 150)
            let url = directory.appending(path: "\(id)-\(index).png")
            try WallpaperExporter.write(WallpaperExportRequest(composition: design, size: square, format: .png, shapeViewport: screen),
                                        to: WallpaperExportDestination(url: url))
            let exported = try load(url, size: square, format: .png)
            let preview = try GradientRenderer.image(for: design.gradient, width: screen.width, height: screen.height,
                                                    viewport: screen, generatorID: design.generatorID)
            for (x, y) in [(0.23, 0.41), (0.50, 0.50), (0.70, 0.61)] {
                let px = min(screen.width - 1, Int(x * Double(screen.width)))
                let py = min(screen.height - 1, Int(y * Double(screen.height)))
                let a = try pixel(preview, fractionX: (Double(px) + 0.5) / Double(screen.width), fractionY: (Double(py) + 0.5) / Double(screen.height))
                let b = try pixel(exported, fractionX: (Double(px + (150 - screen.width) / 2) + 0.5) / 150, fractionY: (Double(py + (150 - screen.height) / 2) + 0.5) / 150)
                try check(zip(a, b).allSatisfy { abs(Int($0) - Int($1)) <= 2 },
                          "\(id) keeps the same device composition in the square PNG export")
            }
        }
        }
    }

    private static func checkAdaptiveGlowExport(_ composition: WallpaperComposition, directory: URL) throws {
        var design = composition
        design.generatorID = WallpaperGeneration.luminousMistID
        let screen = WallpaperSize(width: 150, height: 100)
        let square = WallpaperSize(width: 150, height: 150)
        let url = directory.appending(path: "adaptive-glow.png")
        let request = WallpaperExportRequest(composition: design, size: square, format: .png, shapeViewport: screen)
        try WallpaperExporter.write(request, to: WallpaperExportDestination(url: url))
        let exported = try load(url, size: square, format: .png)
        let preview = try GradientRenderer.image(for: design.gradient, width: screen.width, height: screen.height,
                                                adjustments: design.adjustments, viewport: screen, generatorID: design.generatorID)
        let previewPixel = try pixel(preview, fractionX: 60.5 / 150, fractionY: 30.5 / 100)
        let exportPixel = try pixel(exported, fractionX: 60.5 / 150, fractionY: 55.5 / 150)
        try check(zip(previewPixel, exportPixel).allSatisfy { abs(Int($0) - Int($1)) <= 2 },
                  "The centered device crop of a square glow export matches its preview")
    }

    private static func checkDevicePlan(_ composition: WallpaperComposition, directory: URL) throws {
        var design = composition
        design.deviceFittings.mac.x = 0.12
        design.deviceFittings.iPad.rotation = 35
        design.deviceFittings.iPhone.scale = 1.4
        design.deviceFittings.iPadLandscape = ArtworkTransform(x: -0.15)
        design.deviceLooks = DeviceLooks()
        design.deviceLooks?[.iPhone] = DeviceLook(complexity: 85)
        design.deviceLooks?[.iPadLandscape] = DeviceLook(complexity: 37)
        let plan = DeviceExportPlan.all(for: design)
        try check(plan[0].request.shapeViewport == WallpaperDevice.mac.size &&
                  plan[1].request.shapeViewport == WallpaperDevice.iPadPortrait.size &&
                  plan[2].request.shapeViewport == WallpaperDevice.iPadLandscape.size &&
                  plan[3].request.shapeViewport == WallpaperDevice.iPhone.size,
                  "Each device export retains its screen aspect for adaptive shapes")
        try check(plan.count == 4 && plan[0].request.size == WallpaperCanvas.size &&
                  plan[1].request.size == WallpaperSize(width: 2360, height: 2360) &&
                  plan[2].request.size == WallpaperSize(width: 2360, height: 2360) &&
                  plan[3].request.size == WallpaperDevice.iPhone.size,
                  "Device exports include a 6K Mac square, both iPad orientations, and an iPhone portrait")
        try check(plan[0].request.composition.framing == design.fitted(for: .mac).framing &&
                  plan[1].request.composition.framing == design.fitted(for: .iPadPortrait).framing &&
                  plan[2].request.composition.framing == design.fitted(for: .iPadLandscape).framing &&
                  plan[3].request.composition.framing == design.fitted(for: .iPhone).framing &&
                  plan[2].request.composition.adjustments.complexity == 37 &&
                  plan[3].request.composition.adjustments.complexity == 85,
                  "Each export snapshots the matching device framing, including both iPad orientations")
        try check(plan[0].request.composition.framing != plan[1].request.composition.framing &&
                  plan[1].request.composition.framing != plan[2].request.composition.framing &&
                  plan[2].request.composition.framing != plan[3].request.composition.framing,
                  "Device crops remain independent")
        let occupied = directory.appending(path: "occupied.png")
        try Data("keep".utf8).write(to: occupied)
        do {
            _ = try WallpaperExportDestination(newURL: occupied)
            throw Failure(description: "Batch export accepted an existing destination")
        } catch WallpaperExportError.destinationChanged {}
        try check(try Data(contentsOf: occupied) == Data("keep".utf8), "Batch exports never silently replace an existing file")
    }

    private static func checkGeneratorExports(_ composition: WallpaperComposition, directory: URL) throws {
        let size = WallpaperSize(width: 192, height: 120)
        for id in WallpaperGeneration.definitions.map(\.id).filter({ ![GradientGenerator.id, WallpaperGeneration.wavesID, WallpaperGeneration.contoursID].contains($0) }) {
            var design = composition
            design.generatorID = id
            design.adjustments = WallpaperAdjustments(complexity: 60, symmetry: 35, tone: .dark)
            let url = directory.appending(path: "\(id).png")
            let request = WallpaperExportRequest(composition: design, size: size, format: .png)
            try WallpaperExporter.write(request, to: WallpaperExportDestination(url: url))
            let exported = try load(url, size: size, format: .png)
            let rendered = try GradientRenderer.image(for: design.gradient, width: size.width, height: size.height,
                                                      adjustments: design.adjustments, viewport: size, generatorID: id)
            try check(pixel(exported, fractionX: 0.37, fractionY: 0.62) ==
                      pixel(rendered, fractionX: 0.37, fractionY: 0.62), "\(id) PNG preserves rendered pixels")
        }
        var scenery = composition
        scenery.generatorID = WallpaperGeneration.natureID
        scenery.natureOptions = NatureOptions.preset(.desert)
        let url = directory.appending(path: "desert-scenery.png")
        let request = WallpaperExportRequest(composition: scenery, size: size, format: .png)
        try WallpaperExporter.write(request, to: WallpaperExportDestination(url: url))
        let exported = try load(url, size: size, format: .png)
        guard let options = scenery.natureOptions else { throw Failure(description: "Missing scenery options") }
        let rendered = try GradientRenderer.image(for: scenery.gradient, width: size.width, height: size.height,
            adjustments: scenery.adjustments, viewport: size, generatorID: scenery.generatorID,
            natureOptions: options, backend: .cpu)
        try check(pixel(exported, fractionX: 0.37, fractionY: 0.62) == pixel(rendered, fractionX: 0.37, fractionY: 0.62),
                  "Scenery export uses the selected preset")
    }

    private static func checkWaveStyleExports(_ composition: WallpaperComposition, directory: URL) throws {
        let size = WallpaperSize(width: 160, height: 100)
        for style in WaveStyle.allCases {
            var design = composition
            design.generatorID = WallpaperGeneration.wavesID
            design.waveStyle = style
            let url = directory.appending(path: "waves-\(style.rawValue).png")
            try WallpaperExporter.write(WallpaperExportRequest(composition: design, size: size, format: .png),
                                        to: WallpaperExportDestination(url: url))
            let exported = try load(url, size: size, format: .png)
            let rendered = try GradientRenderer.image(for: design.gradient, width: size.width, height: size.height,
                viewport: size, generatorID: design.generatorID, waveStyle: style)
            try check(pixel(exported, fractionX: 0.37, fractionY: 0.62) == pixel(rendered, fractionX: 0.37, fractionY: 0.62),
                      "\(style.title) wave export matches the renderer")
        }
    }

    private static func checkContourStyleExports(_ composition: WallpaperComposition, directory: URL) throws {
        let size = WallpaperSize(width: 160, height: 100)
        for style in ContourStyle.allCases {
            var design = composition
            design.generatorID = WallpaperGeneration.contoursID
            design.contourStyle = style
            let url = directory.appending(path: "contours-\(style.rawValue).png")
            try WallpaperExporter.write(WallpaperExportRequest(composition: design, size: size, format: .png),
                                        to: WallpaperExportDestination(url: url))
            let exported = try load(url, size: size, format: .png)
            let rendered = try GradientRenderer.image(for: design.gradient, width: size.width, height: size.height,
                viewport: size, generatorID: design.generatorID, contourStyle: style)
            try check(pixel(exported, fractionX: 0.37, fractionY: 0.62) == pixel(rendered, fractionX: 0.37, fractionY: 0.62),
                      "\(style.title) contour export matches the renderer")
        }
    }

    private static func checkEditableGeneratorExports(_ composition: WallpaperComposition, directory: URL) throws {
        let size = WallpaperSize(width: 160, height: 100)
        var radiant = composition
        radiant.generatorID = WallpaperGeneration.radiantCoreID
        radiant.radiantCenter = GradientPoint(x: 0.68, y: 0.42)
        let radiantURL = directory.appending(path: "editable-star.png")
        try WallpaperExporter.write(WallpaperExportRequest(composition: radiant, size: size, format: .png),
                                    to: WallpaperExportDestination(url: radiantURL))
        let radiantExport = try load(radiantURL, size: size, format: .png)
        let radiantPreview = try GradientRenderer.image(for: radiant.gradient, width: size.width, height: size.height,
            viewport: size, generatorID: radiant.generatorID, radiantCenter: radiant.radiantCenter)
        for point in [(0.23, 0.31), (0.50, 0.50), (0.76, 0.72)] {
            try check(pixel(radiantExport, fractionX: point.0, fractionY: point.1) ==
                      pixel(radiantPreview, fractionX: point.0, fractionY: point.1),
                      "The moved star is retained in the exported wallpaper")
        }
        for id in [WallpaperGeneration.layeredPaperID, WallpaperGeneration.magneticFieldsID] {
            var design = composition
            design.generatorID = id
            design.objects = WallpaperObject.generated(for: id, seed: design.gradient.seed, symmetry: 0)
            design.magneticStyle = id == WallpaperGeneration.magneticFieldsID ? .glow : .filaments
            design.objects?[0].center.x += 0.1
            let url = directory.appending(path: "editable-\(id).png")
            try WallpaperExporter.write(WallpaperExportRequest(composition: design, size: size, format: .png),
                                        to: WallpaperExportDestination(url: url))
            let exported = try load(url, size: size, format: .png)
            let rendered = try GradientRenderer.image(for: design.gradient, width: size.width, height: size.height,
                viewport: size, generatorID: id, objects: design.objects, magneticStyle: design.magneticStyle)
            for point in [(0.23, 0.31), (0.50, 0.50), (0.76, 0.72)] {
                try check(pixel(exported, fractionX: point.0, fractionY: point.1) == pixel(rendered, fractionX: point.0, fractionY: point.1),
                          "Editable \(id) export matches its rendered style and objects")
            }
        }
    }

    private static func checkFormats(_ composition: WallpaperComposition, directory: URL) throws {
        let phone = WallpaperDevice.iPhone.size
        let png = directory.appending(path: "Phone.png")
        let pngRequest = WallpaperExportRequest(composition: composition, size: phone, format: .png)
        try WallpaperExporter.write(pngRequest, to: WallpaperExportDestination(url: png))
        let pngImage = try load(png, size: phone, format: .png)
        let rendered = try GradientRenderer.image(for: composition.gradient, width: phone.width, height: phone.height)
        let preview = try GradientRenderer.image(for: composition.gradient, width: phone.width / 2,
                                                 height: phone.height / 2, viewport: phone)
        let exported = try pixel(pngImage, fractionX: 0.06, fractionY: 0.71)
        try check(exported == pixel(rendered, fractionX: 0.06, fractionY: 0.71), "PNG preserves rendered pixels")
        let shown = try pixel(preview, fractionX: 0.06, fractionY: 0.71)
        try check(zip(exported, shown).allSatisfy { abs(Int($0) - Int($1)) <= 2 }, "PNG matches the phone preview crop")

        let custom = WallpaperSize(width: 737, height: 419)
        let jpeg = directory.appending(path: "Custom.jpeg")
        let jpegRequest = WallpaperExportRequest(composition: composition, size: custom, format: .jpeg)
        let vacant = try WallpaperExportDestination(url: jpeg)
        let original = Data("existing file".utf8)
        try original.write(to: jpeg)
        do {
            try WallpaperExporter.write(jpegRequest, to: vacant)
            throw Failure(description: "Export replaced an unconfirmed file")
        } catch WallpaperExportError.destinationChanged {}
        try check(Data(contentsOf: jpeg) == original, "Recoverable failure leaves the existing file intact")

        let confirmed = try WallpaperExportDestination(url: jpeg)
        try WallpaperExporter.write(jpegRequest, to: confirmed)
        let jpegImage = try load(jpeg, size: custom, format: .jpeg)
        let source = try GradientRenderer.image(for: composition.gradient, width: custom.width, height: custom.height)
        let compressed = try pixel(jpegImage, fractionX: 0.37, fractionY: 0.2)
        let uncompressed = try pixel(source, fractionX: 0.37, fractionY: 0.2)
        try check(zip(compressed, uncompressed).allSatisfy { abs(Int($0) - Int($1)) <= 4 }, "JPEG retains the expected colors")

        let heif = directory.appending(path: "Waves.heic")
        var waves = composition
        waves.generatorID = WallpaperGeneration.wavesID
        let heifRequest = WallpaperExportRequest(composition: waves, size: custom, format: .heif)
        try WallpaperExporter.write(heifRequest, to: WallpaperExportDestination(url: heif))
        let heifImage = try load(heif, size: custom, format: .heif)
        let wavesSource = try GradientRenderer.image(for: waves.gradient, width: custom.width, height: custom.height,
                                                     generatorID: waves.generatorID)
        let heifPixel = try pixel(heifImage, fractionX: 0.37, fractionY: 0.2)
        let wavesPixel = try pixel(wavesSource, fractionX: 0.37, fractionY: 0.2)
        try check(zip(heifPixel, wavesPixel).allSatisfy { abs(Int($0) - Int($1)) <= 8 }, "HEIF retains Waves colors")
        try check(WallpaperFormat.heif.accepts(directory.appending(path: "Image.HEIF")) &&
                  !WallpaperFormat.heif.accepts(directory.appending(path: "Image.jpg")), "HEIF extensions are validated")

        let changed = try WallpaperExportDestination(url: jpeg)
        try original.write(to: jpeg, options: .atomic)
        do {
            try WallpaperExporter.write(jpegRequest, to: changed)
            throw Failure(description: "Export overwrote a newly replaced file")
        } catch WallpaperExportError.destinationChanged {}
        try check(Data(contentsOf: jpeg) == original, "Confirmed overwrite is refused if the file changes")

        let wrongExtension = directory.appending(path: "Wrong.png")
        do {
            try WallpaperExporter.write(jpegRequest, to: WallpaperExportDestination(url: wrongExtension))
            throw Failure(description: "Accepted an incorrect file extension")
        } catch WallpaperExportError.wrongExtension(.jpeg) {}
        try check(!FileManager.default.fileExists(atPath: wrongExtension.path), "Invalid export creates no file")
    }

    @MainActor
    private static func checkCancellation(_ composition: WallpaperComposition, directory: URL) async throws {
        let url = directory.appending(path: "Cancelled.png")
        let data = Data("keep this file".utf8)
        try data.write(to: url)
        let destination = try WallpaperExportDestination(url: url)
        let request = WallpaperExportRequest(composition: composition,
                                             size: WallpaperSize(width: 6144, height: 6144), format: .png)
        let cancelled = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            try WallpaperExporter.write(request, to: destination)
        }
        do {
            try await cancelled.value
            throw Failure(description: "Cancelled export completed")
        } catch is CancellationError {}
        try check(Data(contentsOf: url) == data, "Cancellation preserves an existing destination")
        let batch = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            try WallpaperExporter.writeDevices(for: composition, in: directory)
        }
        do {
            try await batch.value
            throw Failure(description: "Canceled batch started rendering")
        } catch is CancellationError {}
    }

    @MainActor
    private static func checkLargeSnapshot(_ composition: WallpaperComposition, directory: URL) async throws {
        let editor = WallpaperEditor(composition: composition)
        let url = directory.appending(path: "6K.png")
        let destination = try WallpaperExportDestination(url: url)
        let size = WallpaperSize(width: 6144, height: 6144)
        let request = WallpaperExportRequest(composition: editor.composition, size: size, format: .png)
        let (started, signal) = AsyncStream<Void>.makeStream()
        let worker = Task.detached {
            signal.yield(())
            signal.finish()
            try WallpaperExporter.write(request, to: destination)
        }
        for await _ in started {
            editor.change("Recolor", undo: nil) {
                for stop in $0.gradient.stops { $0.gradient.recolorStop(stop.id, with: GradientColor(hex: 0xFA0000)) }
            }
        }
        try check(editor.composition != request.composition, "The editor changes while the worker holds its snapshot")
        try await worker.value

        let image = try load(url, size: size, format: .png)
        let output = try pixel(image, fractionX: 0.5, fractionY: 0.5)
        let expected = GradientRamp(stops: composition.gradient.stops).color(at: 0.5)
        try check(abs(Int(output[0]) - Int((expected.red * 255).rounded())) <= 5 && output[2] > 100,
                  "The 6K export retains the colors captured before the edit")
    }

    private static func load(_ url: URL, size: WallpaperSize, format: WallpaperFormat) throws -> CGImage {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              CGImageSourceGetType(source) == format.contentType.identifier as CFString,
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw Failure(description: "Couldn’t open the exported \(format.title)")
        }
        try check(image.width == size.width && image.height == size.height, "Export keeps the exact pixel dimensions")
        try check(image.colorSpace?.name == CGColorSpace.sRGB, "Export has an sRGB color profile")
        return image
    }

    private static func pixel(_ image: CGImage, fractionX: Double, fractionY: Double) throws -> [UInt8] {
        let rect = CGRect(x: Int(fractionX * Double(image.width)), y: Int(fractionY * Double(image.height)),
                          width: 1, height: 1)
        guard let pixel = image.cropping(to: rect), let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                      space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue |
                                          CGBitmapInfo.byteOrder32Big.rawValue),
              let data = context.data else { throw Failure(description: "Couldn’t read an image sample") }
        context.draw(pixel, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return Array(UnsafeRawBufferPointer(start: data, count: 3))
    }

    private static func check(_ condition: @autoclosure () throws -> Bool, _ message: String) throws {
        guard try condition() else { throw Failure(description: message) }
    }

    private struct Failure: Error, CustomStringConvertible {
        let description: String
    }
}
