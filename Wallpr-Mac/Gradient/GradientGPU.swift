import CoreGraphics
import Foundation
import Metal
import os

/// Shared Metal compute renderer. Unsupported requests use the CPU renderer.
enum GradientGPU {
    // Amortize command submission for previews while keeping large exports
    // cancellable at the original 128-row granularity.
    private static func tileHeight(width: Int, height: Int) -> Int {
        min(height, max(128, 524_288 / width))
    }

    private static let logger = Logger(subsystem: "com.davidalexcech.wallpr", category: "Metal")

    private final class Pipeline: Sendable {
        let natureAvailable: Bool
        let device: MTLDevice
        let queue: MTLCommandQueue
        let state: MTLComputePipelineState
        let grainState: MTLComputePipelineState
        let glassState: MTLComputePipelineState
        let pixelState: MTLComputePipelineState
        private typealias Texture = (buffer: MTLBuffer, width: Int, height: Int)
        // MTLBuffer has mutable contents. These textures are initialized under
        // the lock and bound only as read-only inputs for the rest of their lives.
        private let textures = OSAllocatedUnfairLock(uncheckedState: [PlanetModel: Texture]())

        func texture(for model: PlanetModel) -> (buffer: MTLBuffer, width: Int, height: Int)? {
            textures.withLockUnchecked { cache in
                if let cached = cache[model] { return cached }
                guard let texture = SpacePattern.texture(for: model),
                      texture.pixels.count <= device.maxBufferLength,
                      let buffer = device.makeBuffer(bytes: texture.pixels, length: texture.pixels.count,
                                                     options: .storageModeShared) else { return nil }
                let uploaded: Texture = (buffer, texture.width, texture.height)
                cache[model] = uploaded
                return uploaded
            }
        }

        init() throws {
            guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { throw GradientRenderer.RenderError.gpuUnavailable }
            let bundleURL = Bundle.main.url(forResource: "GradientCompute", withExtension: "metal.txt")
            #if WALLPR_TESTING
            let sourceURL = bundleURL ?? URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                .appendingPathComponent("Wallpr-Mac/Gradient/GradientCompute.metal.txt")
            #else
            guard let sourceURL = bundleURL else { throw CocoaError(.fileNoSuchFile) }
            #endif
            let source = try String(contentsOf: sourceURL, encoding: .utf8)
            let natureURL = sourceURL.deletingLastPathComponent().appendingPathComponent("NatureCompute.metal.txt")
            let options = MTLCompileOptions()
            if #available(macOS 15, *) { options.mathMode = .safe }
            else { options.fastMathEnabled = false }
            let stub = "#include <metal_stdlib>\nusing namespace metal;\nstatic float3 natureSample(float2 point, constant float *p, constant uint *m) { return float3(0); }\n"
            let library: MTLLibrary
            do {
                let nature = try String(contentsOf: natureURL, encoding: .utf8)
                library = try device.makeLibrary(source: nature + "\n" + source, options: options)
                natureAvailable = true
            } catch {
                logger.warning("Scenery shader unavailable, using CPU for scenery: \(error.localizedDescription)")
                library = try device.makeLibrary(source: stub + source, options: options)
                natureAvailable = false
            }
            func compile(_ name: String) throws -> MTLComputePipelineState {
                guard let function = library.makeFunction(name: name) else {
                    logger.error("Missing compute function: \(name, privacy: .public)")
                    throw GradientRenderer.RenderError.gpuUnavailable
                }
                return try device.makeComputePipelineState(function: function)
            }
            self.device = device
            self.queue = queue
            state = try compile("wallprRender")
            grainState = try compile("wallprGrain")
            glassState = try compile("wallprGlass")
            pixelState = try compile("wallprPixel")
        }
    }

    private static let pipeline: Pipeline? = {
        do { return try Pipeline() }
        catch {
            logger.error("Metal initialization failed, using CPU: \(error.localizedDescription)")
            return nil
        }
    }()

    private static func completed(_ command: MTLCommandBuffer) -> Bool {
        guard command.status == .completed else {
            logger.error("Metal command failed: \(command.error?.localizedDescription ?? "Unknown error")")
            return false
        }
        return true
    }

    static var isAvailable: Bool { pipeline != nil }
    static func supports(_ generatorID: String) -> Bool {
        guard let pipeline, let mode = mode(for: generatorID) else { return false }
        return mode != 14 || pipeline.natureAvailable
    }

    private static func mode(for id: String) -> UInt32? {
        switch id {
        case WallpaperGeneration.cosmicVeilID: 15
        case WallpaperGeneration.silkenCurrentID: 16
        case WallpaperGeneration.chromaticWhirlID: 17
        case WallpaperGeneration.luminousMistID: 18
        case WallpaperGeneration.radiantCoreID: 19
        case WallpaperGeneration.vaporDriftID: 20
        case WallpaperGeneration.spectralFlowID: 21
        case WallpaperGeneration.opticalOrbitsID: 22
        case WallpaperGeneration.fluidChromeID: 23
        case WallpaperGeneration.softHorizonID: 24
        case GradientGenerator.id: 0
        case WallpaperGeneration.wavesID: 1
        case WallpaperGeneration.causticsID: 2
        case WallpaperGeneration.prismsID: 3
        case WallpaperGeneration.liquidInkID: 4
        case WallpaperGeneration.liquidMetalID: 5
        case WallpaperGeneration.dichroicFilmID: 6
        case WallpaperGeneration.contoursID: 7
        case WallpaperGeneration.layeredPaperID: 8
        case WallpaperGeneration.magneticFieldsID: 10
        case WallpaperGeneration.auroraID: 11
        case WallpaperGeneration.planetsID, WallpaperGeneration.starfieldID, WallpaperGeneration.earthID: 12
        case WallpaperGeneration.natureID: 14
        default: nil
        }
    }

    /// Applies post-blur grain in bounded tiles. A false result may leave partial output;
    /// the caller must restore the source image before falling back to the CPU.
    static func applyGrain(to destination: UnsafeMutableRawBufferPointer, width: Int, height: Int,
                           seed: UInt64, grain: Double) throws -> Bool {
        guard let pipeline, let base = destination.baseAddress,
              WallpaperSize(width: width, height: height).isExportable,
              destination.count >= width * height * 4 else { return false }
        let rowBytes = width * 4, tileRows = tileHeight(width: width, height: height)
        guard rowBytes * tileRows <= pipeline.device.maxBufferLength,
              let buffer = pipeline.device.makeBuffer(length: rowBytes * tileRows, options: .storageModeShared) else { return false }
        var grainValue = Float(grain)
        for start in stride(from: 0, to: height, by: tileRows) {
            try Task.checkCancellation()
            let rows = min(tileRows, height - start), size = rows * rowBytes
            memcpy(buffer.contents(), base.advanced(by: start * rowBytes), size)
            let metadata: [UInt32] = [UInt32(width), UInt32(height), UInt32(start),
                                      UInt32(truncatingIfNeeded: seed), UInt32(truncatingIfNeeded: seed >> 32)]
            guard let command = pipeline.queue.makeCommandBuffer(), let encoder = command.makeComputeCommandEncoder() else { return false }
            encoder.setComputePipelineState(pipeline.grainState)
            encoder.setBuffer(buffer, offset: 0, index: 0)
            encoder.setBytes(metadata, length: metadata.count * MemoryLayout<UInt32>.stride, index: 1)
            encoder.setBytes(&grainValue, length: MemoryLayout<Float>.stride, index: 2)
            let threadsWide = pipeline.grainState.threadExecutionWidth
            let threadsHigh = max(1, min(8, pipeline.grainState.maxTotalThreadsPerThreadgroup / threadsWide))
            encoder.dispatchThreads(MTLSize(width: width, height: rows, depth: 1),
                                    threadsPerThreadgroup: MTLSize(width: threadsWide, height: threadsHigh, depth: 1))
            encoder.endEncoding()
            command.commit()
            command.waitUntilCompleted()
            try Task.checkCancellation()
            guard completed(command) else { return false }
            memcpy(base.advanced(by: start * rowBytes), buffer.contents(), size)
        }
        return true
    }

    /// Applies a dot screen in bounded tiles. On failure the caller restores the image.
    static func applyPixel(to destination: UnsafeMutableRawBufferPointer, width: Int, height: Int,
                           viewport: WallpaperSize, intensity: Double) throws -> Bool {
        guard let pipeline, let base = destination.baseAddress,
              WallpaperSize(width: width, height: height).isExportable,
              destination.count >= width * height * 4 else { return false }
        let rowBytes = width * 4, tileRows = tileHeight(width: width, height: height)
        guard rowBytes * tileRows <= pipeline.device.maxBufferLength,
              let buffer = pipeline.device.makeBuffer(length: rowBytes * tileRows, options: .storageModeShared) else { return false }
        let crop = viewport.canvasCrop
        let parameters: [Float] = [Float(crop.minX), Float(crop.minY), Float(crop.width), Float(crop.height), Float(intensity)]
        for start in stride(from: 0, to: height, by: tileRows) {
            try Task.checkCancellation()
            let rows = min(tileRows, height - start), size = rows * rowBytes
            memcpy(buffer.contents(), base.advanced(by: start * rowBytes), size)
            let metadata: [UInt32] = [UInt32(width), UInt32(height), UInt32(start)]
            guard let command = pipeline.queue.makeCommandBuffer(), let encoder = command.makeComputeCommandEncoder() else { return false }
            encoder.setComputePipelineState(pipeline.pixelState)
            encoder.setBuffer(buffer, offset: 0, index: 0)
            encoder.setBytes(metadata, length: metadata.count * MemoryLayout<UInt32>.stride, index: 1)
            encoder.setBytes(parameters, length: parameters.count * MemoryLayout<Float>.stride, index: 2)
            let wide = pipeline.pixelState.threadExecutionWidth
            let high = max(1, min(8, pipeline.pixelState.maxTotalThreadsPerThreadgroup / wide))
            encoder.dispatchThreads(MTLSize(width: width, height: rows, depth: 1),
                                    threadsPerThreadgroup: MTLSize(width: wide, height: high, depth: 1))
            encoder.endEncoding()
            command.commit()
            command.waitUntilCompleted()
            try Task.checkCancellation()
            guard completed(command) else { return false }
            memcpy(base.advanced(by: start * rowBytes), buffer.contents(), size)
        }
        return true
    }

    /// Refracts the already blurred raster in bounded output tiles.
    static func opticalGlass(image: CGImage, space: CGColorSpace, viewport: WallpaperSize,
                             framing: ArtworkTransform, panes: Double) throws -> Data? {
        let width = image.width, height = image.height
        let length = width * height * 4
        // Draw into shared Metal storage directly. A second 6K source would cost 144 MiB.
        guard let pipeline, length <= pipeline.device.maxBufferLength,
              let input = pipeline.device.makeBuffer(length: length, options: .storageModeShared),
              let context = CGContext(data: input.contents(), width: width, height: height,
                                      bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue |
                                        CGBitmapInfo.byteOrder32Big.rawValue) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        try Task.checkCancellation()
        let tileRows = tileHeight(width: width, height: height), rowBytes = width * 4
        guard let output = pipeline.device.makeBuffer(length: rowBytes * tileRows, options: .storageModeShared) else { return nil }
        let crop = viewport.canvasCrop, angle = framing.rotation * .pi / 180
        let parameters: [Float] = [Float(crop.minX), Float(crop.minY), Float(crop.width), Float(crop.height),
                                   Float(framing.x), Float(framing.y), Float(framing.scale), Float(cos(angle)), Float(sin(angle)),
                                   Float(panes), 0, 0]
        var result = Data(count: rowBytes * height)
        let succeeded = try result.withUnsafeMutableBytes { raw -> Bool in
            guard let base = raw.baseAddress else { throw GradientRenderer.RenderError.imageCreationFailed }
            for start in stride(from: 0, to: height, by: tileRows) {
                try Task.checkCancellation()
                let rows = min(tileRows, height - start)
                let metadata = [UInt32(width), UInt32(height), UInt32(start), 0]
                guard let command = pipeline.queue.makeCommandBuffer(), let encoder = command.makeComputeCommandEncoder() else { return false }
                encoder.setComputePipelineState(pipeline.glassState)
                encoder.setBuffer(input, offset: 0, index: 0)
                encoder.setBuffer(output, offset: 0, index: 1)
                encoder.setBytes(parameters, length: parameters.count * MemoryLayout<Float>.stride, index: 2)
                encoder.setBytes(metadata, length: metadata.count * MemoryLayout<UInt32>.stride, index: 3)
                let wide = pipeline.glassState.threadExecutionWidth
                let high = max(1, min(8, pipeline.glassState.maxTotalThreadsPerThreadgroup / wide))
                encoder.dispatchThreads(MTLSize(width: width, height: rows, depth: 1),
                                        threadsPerThreadgroup: MTLSize(width: wide, height: high, depth: 1))
                encoder.endEncoding()
                command.commit()
                command.waitUntilCompleted()
                try Task.checkCancellation()
                guard completed(command) else { return false }
                memcpy(base.advanced(by: start * rowBytes), output.contents(), rows * rowBytes)
            }
            return true
        }
        return succeeded ? result : nil
    }

    /// Returns nil for unsupported requests or Metal errors; cancellation always propagates.
    static func pixels(for wallpaper: GradientWallpaper, width: Int, height: Int,
                       framing: ArtworkTransform, adjustments: WallpaperAdjustments,
                       viewport: WallpaperSize, shapeViewport: WallpaperSize, generatorID: String,
                       brushStrokes: [BrushStroke], waveStyle: WaveStyle, contourStyle: ContourStyle,
                       prismStyle: PrismStyle, magneticStyle: MagneticStyle, objects: [WallpaperObject]?,
                       pairedAurora: Bool, ramp: [SIMD3<Double>],
                       materialOffset: Double, natureOptions: NatureOptions = NatureOptions(), starfieldStyle: StarfieldStyle = .starfield, radiantCenter: GradientPoint) throws -> Data? {
        guard let baseMode = mode(for: generatorID), let pipeline,
              width <= Int(UInt32.max), height <= Int(UInt32.max),
              ramp.count == 4097, !wallpaper.stops.isEmpty else { return nil }
        let mode = baseMode
        if mode == 14 && !pipeline.natureAvailable { return nil }
        try Task.checkCancellation()
        let crop = viewport.canvasCrop
        let angle = framing.rotation * .pi / 180
        let variation = WallpaperGeneration.patternVariation(seed: wallpaper.seed)
        var values: [Float] = [Float(crop.minX), Float(crop.minY), Float(crop.width), Float(crop.height),
                               Float(framing.x), Float(framing.y), Float(1 / framing.scale),
                               Float(cos(angle)), Float(sin(angle)), Float(adjustments.complexity / 100),
                               Float(adjustments.symmetry / 100), Float(Double(wallpaper.seed % 10_000) / 10_000 * 2 * .pi),
                               Float(adjustments.blur == 0 ? adjustments.grainAmount : 0), 0, 0, 0, 0, 0, 0,
                               Float(adjustments.saturation), 0,
                               Float(crop.width / Double(width)), Float(crop.height / Double(height)),
                               0,
                               Float(variation.x), Float(variation.y), Float(variation.z), Float(variation.w),
                               Float(floor((Double(wallpaper.seed % 10_000) / 10_000 * 2 * .pi * 0.71 + variation.x * 8) * 256) / 256)]
        if mode == 18 || mode == 19 || mode == 22 || mode == 24 {
            let shape = shapeViewport.canvasCrop
            values.append(contentsOf: [Float(shape.width), Float(shape.height)])
        }
        if mode == 19 {
            let angle = PrismaticFlarePattern.orientation(variation: variation.z, symmetry: adjustments.symmetry / 100)
            values.append(contentsOf: [Float(cos(angle)), Float(sin(angle)), Float(radiantCenter.x), Float(radiantCenter.y)])
        }
        if mode == 21 || mode == 23 {
            let phase = Double(wallpaper.seed % 10_000) / 10_000 * 2 * Double.pi
            let parameters = SpectralFlowPattern.Parameters(variation: variation, phase: phase, symmetry: adjustments.symmetry / 100)
            values.append(contentsOf: [Float(parameters.rotation.x), Float(parameters.rotation.y),
                                       Float(parameters.phases.x), Float(parameters.phases.y),
                                       Float(parameters.phases.z), Float(parameters.warpScale)])
            for eddy in parameters.eddies {
                values.append(contentsOf: [Float(eddy.x), Float(eddy.y), Float(eddy.z), Float(eddy.w)])
            }
        }
        if mode == 15 || mode == 17 {
            for vortex in MarbleFlowPattern.vortices(variation: variation, symmetry: adjustments.symmetry / 100) {
                values.append(contentsOf: [Float(vortex.x), Float(vortex.y), Float(vortex.z), Float(vortex.w)])
            }
        }
        values[23] = Float(materialOffset)
        let shape: UInt32
        switch wallpaper.geometry {
        case let .linear(start, end):
            shape = 0
            values[13] = Float(start.x); values[14] = Float(start.y)
            values[15] = Float(end.x - start.x); values[16] = Float(end.y - start.y)
        case let .radial(center, radius):
            shape = 1
            values[13] = Float(center.x); values[14] = Float(center.y); values[17] = Float(radius * sqrt(2))
        case let .angular(center, startAngle, sweep):
            shape = 2
            values[13] = Float(center.x); values[14] = Float(center.y)
            values[17] = Float(GradientGeometry.editableSweepRange.clamping(sweep)); values[18] = Float(startAngle)
        }
        let style: UInt32
        if mode == 3 { style = prismStyle == .waves ? 0 : prismStyle == .hypernova ? 1 : 2 }
        else {
            switch waveStyle {
            case .flowing: style = 0
            case .soft: style = 1
            case .layered: style = 2
            }
        }
        let gpuRamp = ramp.map { SIMD4<Float>(Float($0.x), Float($0.y), Float($0.z), 0) }
        let stopPositions = wallpaper.stops.map { Float($0.position) }
        let targetKind: WallpaperObjectKind? = switch mode {
        case 8: .paperLayer
        case 10: .magneticPole
        case 11: .aurora
        default: nil
        }
        let layers = objects?.filter {
            mode == 12 ? ($0.kind == .planet || $0.kind == .earth) : $0.kind == targetKind
        } ?? []
        let objectData = layers.flatMap { object -> [SIMD4<Float>] in
            let angle = object.rotation * .pi / 180
            let model: PlanetModel = object.kind == .earth ? .earth : (object.planetModel == .moon ? .mercury : object.planetModel)
            let modelIndex = PlanetModel.allCases.firstIndex(of: model) ?? 0
            let rotation = object.surfaceRotation * .pi / 180
            return [SIMD4(Float(object.center.x), Float(object.center.y), Float(object.radius), Float(object.variant)),
                    SIMD4(Float(cos(angle)), Float(sin(angle)), Float(modelIndex), Float(rotation))]
        }
        let objectBufferData = objectData.isEmpty ? [SIMD4<Float>.zero] : objectData
        // The same 16×16 spatial index as the CPU path avoids scanning every dab per pixel.
        let gridSize = 16
        var brushData: [SIMD4<Float>] = []
        var cells = Array(repeating: [UInt32](), count: gridSize * gridSize)
        for stroke in brushStrokes where stroke.strength > 0 {
            for dab in stroke.dabs {
                let index = UInt32(brushData.count / 2)
                brushData.append(SIMD4(Float(dab.center.x), Float(dab.center.y), Float(dab.dx), Float(dab.dy)))
                brushData.append(SIMD4(Float(stroke.radius), Float(stroke.strength), 0, 0))
                let reach = stroke.radius * 2
                let minX = max(0, Int(floor((dab.center.x - reach) * Double(gridSize))))
                let maxX = min(gridSize - 1, Int(floor((dab.center.x + reach) * Double(gridSize))))
                let minY = max(0, Int(floor((dab.center.y - reach) * Double(gridSize))))
                let maxY = min(gridSize - 1, Int(floor((dab.center.y + reach) * Double(gridSize))))
                if minX <= maxX && minY <= maxY {
                    for row in minY...maxY {
                        for column in minX...maxX { cells[row * gridSize + column].append(index) }
                    }
                }
            }
        }
        var offsets: [UInt32] = [0]
        var indices: [UInt32] = []
        for cell in cells { indices.append(contentsOf: cell); offsets.append(UInt32(indices.count)) }
        let brushBufferData = brushData.isEmpty ? [SIMD4<Float>.zero] : brushData
        let indexBufferData = indices.isEmpty ? [UInt32(0)] : indices
        let contour: UInt32 = switch contourStyle { case .flowing: 0; case .layered: 1 }
        let magnetic: UInt32 = switch magneticStyle { case .filaments: 0; case .ribbons: 1; case .contours: 2; case .glow: 3 }
        // Upload each planetary texture once per process; unrelated models use a harmless dummy buffer.
        var textures: [(buffer: MTLBuffer, width: Int, height: Int)?] = Array(repeating: nil, count: 8)
        if mode == 12 {
            for object in layers {
                let model: PlanetModel = object.kind == .earth ? .earth : (object.planetModel == .moon ? .mercury : object.planetModel)
                guard let index = PlanetModel.allCases.firstIndex(of: model), let texture = pipeline.texture(for: model) else { return nil }
                textures[index] = texture
            }
        }
        var textureInfo: [UInt32] = []
        for texture in textures {
            textureInfo.append(UInt32(texture?.width ?? 0))
            textureInfo.append(UInt32(texture?.height ?? 0))
        }
        let rowBytes = width * 4
        let tileRows = tileHeight(width: width, height: height)
        let bufferLength = rowBytes * tileRows
        guard bufferLength <= pipeline.device.maxBufferLength,
              let output = pipeline.device.makeBuffer(length: bufferLength, options: .storageModeShared),
              let rampBuffer = pipeline.device.makeBuffer(bytes: gpuRamp, length: gpuRamp.count * MemoryLayout<SIMD4<Float>>.stride, options: .storageModeShared),
              let stopsBuffer = pipeline.device.makeBuffer(bytes: stopPositions, length: stopPositions.count * MemoryLayout<Float>.stride, options: .storageModeShared) else { return nil }
        guard let objectBuffer = pipeline.device.makeBuffer(bytes: objectBufferData, length: objectBufferData.count * MemoryLayout<SIMD4<Float>>.stride, options: .storageModeShared),
              let brushBuffer = pipeline.device.makeBuffer(bytes: brushBufferData, length: brushBufferData.count * MemoryLayout<SIMD4<Float>>.stride, options: .storageModeShared),
              let offsetBuffer = pipeline.device.makeBuffer(bytes: offsets, length: offsets.count * MemoryLayout<UInt32>.stride, options: .storageModeShared),
              let indexBuffer = pipeline.device.makeBuffer(bytes: indexBufferData, length: indexBufferData.count * MemoryLayout<UInt32>.stride, options: .storageModeShared) else { return nil }
        var data = Data(count: rowBytes * height)
        let succeeded = try data.withUnsafeMutableBytes { destination -> Bool in
            guard let base = destination.baseAddress else { return false }
            for start in stride(from: 0, to: height, by: tileRows) {
                try Task.checkCancellation()
                let rows = min(tileRows, height - start)
                let metadata: [UInt32] = [UInt32(width), UInt32(height), UInt32(start), mode, shape,
                                          0, UInt32(stopPositions.count), style,
                                          UInt32(truncatingIfNeeded: wallpaper.seed), UInt32(truncatingIfNeeded: wallpaper.seed >> 32),
                                          UInt32(layers.count), objects == nil ? 0 : 1, pairedAurora ? 1 : 0, contour, magnetic,
                                          brushData.isEmpty ? 0 : 1, generatorID == WallpaperGeneration.starfieldID ? (starfieldStyle == .nebula ? 2 : 1) : 0,
                                          UInt32(NatureScene.allCases.firstIndex(of: natureOptions.scene) ?? 0),
                                          (natureOptions.showSun ? 1 : 0) | (natureOptions.showClouds ? 2 : 0) | (natureOptions.showTrees ? 4 : 0) | (natureOptions.showWater ? 8 : 0) | (UInt32(NatureTimeOfDay.allCases.firstIndex(of: natureOptions.resolvedTimeOfDay) ?? 0) << 4),
                                          UInt32(NatureStyle.allCases.firstIndex(of: natureOptions.resolvedStyle) ?? 0)]
                guard let command = pipeline.queue.makeCommandBuffer(), let encoder = command.makeComputeCommandEncoder() else { return false }
                encoder.setComputePipelineState(pipeline.state)
                encoder.setBuffer(output, offset: 0, index: 0)
                encoder.setBuffer(rampBuffer, offset: 0, index: 1)
                encoder.setBytes(values, length: values.count * MemoryLayout<Float>.stride, index: 2)
                encoder.setBytes(metadata, length: metadata.count * MemoryLayout<UInt32>.stride, index: 3)
                encoder.setBuffer(stopsBuffer, offset: 0, index: 5)
                encoder.setBuffer(objectBuffer, offset: 0, index: 6)
                encoder.setBuffer(brushBuffer, offset: 0, index: 8)
                encoder.setBuffer(offsetBuffer, offset: 0, index: 9)
                encoder.setBuffer(indexBuffer, offset: 0, index: 10)
                for index in textures.indices { encoder.setBuffer(textures[index]?.buffer ?? indexBuffer, offset: 0, index: 11 + index) }
                encoder.setBytes(textureInfo, length: textureInfo.count * MemoryLayout<UInt32>.stride, index: 19)
                let threadsWide = pipeline.state.threadExecutionWidth
                let threadsHigh = max(1, min(8, pipeline.state.maxTotalThreadsPerThreadgroup / threadsWide))
                encoder.dispatchThreads(MTLSize(width: width, height: rows, depth: 1),
                                        threadsPerThreadgroup: MTLSize(width: threadsWide, height: threadsHigh, depth: 1))
                encoder.endEncoding()
                command.commit()
                command.waitUntilCompleted()
                try Task.checkCancellation()
                guard completed(command) else { return false }
                memcpy(base.advanced(by: start * rowBytes), output.contents(), rows * rowBytes)
            }
            return true
        }
        return succeeded ? data : nil
    }
}
