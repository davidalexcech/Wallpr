import CoreGraphics
import Foundation
import Metal

/// Shared Metal compute renderer. Unsupported requests use the CPU renderer.
enum GradientGPU {
    private final class Pipeline {
        let device: MTLDevice
        let queue: MTLCommandQueue
        let state: MTLComputePipelineState
        let grainState: MTLComputePipelineState
        let glassState: MTLComputePipelineState
        private let textureLock = NSLock()
        private var textureCache: [PlanetModel: (buffer: MTLBuffer, width: Int, height: Int)] = [:]

        func texture(for model: PlanetModel) -> (buffer: MTLBuffer, width: Int, height: Int)? {
            textureLock.lock()
            defer { textureLock.unlock() }
            if let cached = textureCache[model] { return cached }
            guard let texture = SpacePattern.texture(for: model), texture.pixels.count <= device.maxBufferLength,
                  let buffer = device.makeBuffer(bytes: texture.pixels, length: texture.pixels.count, options: .storageModeShared) else { return nil }
            let cached = (buffer: buffer, width: texture.width, height: texture.height)
            textureCache[model] = cached
            return cached
        }

        init?() {
            guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { return nil }
            let bundleURL = Bundle.main.url(forResource: "GradientCompute", withExtension: "metal.txt")
            #if WALLPR_TESTING
            let sourceURL = bundleURL ?? URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                .appendingPathComponent("Wallpr-Mac/Gradient/GradientCompute.metal.txt")
            #else
            guard let sourceURL = bundleURL else { return nil }
            #endif
            guard let source = try? String(contentsOf: sourceURL, encoding: .utf8) else { return nil }
            let options = MTLCompileOptions()
            if #available(macOS 15, *) { options.mathMode = .safe }
            else { options.fastMathEnabled = false }
            guard let library = try? device.makeLibrary(source: source, options: options),
                  let function = library.makeFunction(name: "wallprRender"),
                  let grainFunction = library.makeFunction(name: "wallprGrain"),
                  let glassFunction = library.makeFunction(name: "wallprGlass"),
                  let state = try? device.makeComputePipelineState(function: function),
                  let grainState = try? device.makeComputePipelineState(function: grainFunction),
                  let glassState = try? device.makeComputePipelineState(function: glassFunction) else { return nil }
            self.device = device
            self.queue = queue
            self.state = state
            self.grainState = grainState
            self.glassState = glassState
        }
    }

    private static let pipeline = Pipeline()
    static var isAvailable: Bool { pipeline != nil }

    private static func mode(for id: String) -> UInt32? {
        switch id {
        case GradientGenerator.id: 0
        case WallpaperGeneration.orbID: 13
        case WallpaperGeneration.wavesID: 1
        case WallpaperGeneration.causticsID: 2
        case WallpaperGeneration.prismsID: 3
        case WallpaperGeneration.liquidInkID: 4
        case WallpaperGeneration.liquidMetalID: 5
        case WallpaperGeneration.dichroicFilmID: 6
        case WallpaperGeneration.contoursID: 7
        case WallpaperGeneration.layeredPaperID: 8
        case WallpaperGeneration.glassArcsID: 9
        case WallpaperGeneration.magneticFieldsID: 10
        case WallpaperGeneration.auroraID: 11
        case WallpaperGeneration.planetsID, WallpaperGeneration.starfieldID, WallpaperGeneration.earthID: 12
        default: nil
        }
    }

    /// Applies post-blur grain in bounded tiles. A false result may leave partial output;
    /// the caller must restore the source image before falling back to the CPU.
    static func applyGrain(to destination: UnsafeMutableRawBufferPointer, width: Int, height: Int,
                           seed: UInt64, grain: Double) throws -> Bool {
        guard let pipeline, let base = destination.baseAddress,
              width <= Int(UInt32.max), height <= Int(UInt32.max) else { return false }
        let rowBytes = width * 4, tileRows = min(height, 128)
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
            metadata.withUnsafeBytes { encoder.setBytes($0.baseAddress!, length: $0.count, index: 1) }
            encoder.setBytes(&grainValue, length: MemoryLayout<Float>.stride, index: 2)
            let threadsWide = pipeline.grainState.threadExecutionWidth
            let threadsHigh = max(1, min(8, pipeline.grainState.maxTotalThreadsPerThreadgroup / threadsWide))
            encoder.dispatchThreads(MTLSize(width: width, height: rows, depth: 1),
                                    threadsPerThreadgroup: MTLSize(width: threadsWide, height: threadsHigh, depth: 1))
            encoder.endEncoding()
            command.commit()
            command.waitUntilCompleted()
            try Task.checkCancellation()
            guard command.status == .completed else { return false }
            memcpy(base.advanced(by: start * rowBytes), buffer.contents(), size)
        }
        return true
    }

    /// Refracts the already blurred raster in bounded output tiles.
    static func opticalGlass(source: [UInt8], width: Int, height: Int, viewport: WallpaperSize,
                             framing: ArtworkTransform, panes: Double, arcs: [WallpaperObject],
                             complexity: Double, phase: Double) throws -> Data? {
        guard let pipeline, source.count <= pipeline.device.maxBufferLength,
              let input = pipeline.device.makeBuffer(bytes: source, length: source.count, options: .storageModeShared) else { return nil }
        let tileRows = min(128, height), rowBytes = width * 4
        guard let output = pipeline.device.makeBuffer(length: rowBytes * tileRows, options: .storageModeShared) else { return nil }
        let crop = viewport.canvasCrop, angle = framing.rotation * .pi / 180
        let parameters: [Float] = [Float(crop.minX), Float(crop.minY), Float(crop.width), Float(crop.height),
                                   Float(framing.x), Float(framing.y), Float(framing.scale), Float(cos(angle)), Float(sin(angle)),
                                   Float(panes), Float(complexity), Float(phase)]
        let objects = arcs.flatMap { object -> [SIMD4<Float>] in
            let a = object.rotation * .pi / 180
            return [SIMD4(Float(object.center.x), Float(object.center.y), Float(object.radius), Float(object.variant)),
                    SIMD4(Float(cos(a)), Float(sin(a)), 0, 0)]
        }
        let objectsData = objects.isEmpty ? [SIMD4<Float>.zero] : objects
        var result = Data(count: rowBytes * height)
        do { try result.withUnsafeMutableBytes { raw in
            guard let base = raw.baseAddress else { return }
            for start in stride(from: 0, to: height, by: tileRows) {
                try Task.checkCancellation()
                let rows = min(tileRows, height - start)
                let metadata = [UInt32(width), UInt32(height), UInt32(start), UInt32(arcs.count)]
                guard let command = pipeline.queue.makeCommandBuffer(), let encoder = command.makeComputeCommandEncoder() else { throw GradientRenderer.RenderError.gpuUnavailable }
                encoder.setComputePipelineState(pipeline.glassState)
                encoder.setBuffer(input, offset: 0, index: 0)
                encoder.setBuffer(output, offset: 0, index: 1)
                parameters.withUnsafeBytes { encoder.setBytes($0.baseAddress!, length: $0.count, index: 2) }
                metadata.withUnsafeBytes { encoder.setBytes($0.baseAddress!, length: $0.count, index: 3) }
                objectsData.withUnsafeBytes { encoder.setBytes($0.baseAddress!, length: $0.count, index: 4) }
                let wide = pipeline.glassState.threadExecutionWidth
                let high = max(1, min(8, pipeline.glassState.maxTotalThreadsPerThreadgroup / wide))
                encoder.dispatchThreads(MTLSize(width: width, height: rows, depth: 1),
                                        threadsPerThreadgroup: MTLSize(width: wide, height: high, depth: 1))
                encoder.endEncoding()
                command.commit()
                command.waitUntilCompleted()
                try Task.checkCancellation()
                guard command.status == .completed else { throw GradientRenderer.RenderError.gpuUnavailable }
                memcpy(base.advanced(by: start * rowBytes), output.contents(), rows * rowBytes)
            }
        } } catch is CancellationError { throw CancellationError() }
        catch { return nil }
        return result
    }

    /// Returns nil for unsupported requests or Metal errors; cancellation always propagates.
    static func pixels(for wallpaper: GradientWallpaper, width: Int, height: Int,
                       framing: ArtworkTransform, adjustments: WallpaperAdjustments,
                       viewport: WallpaperSize, generatorID: String, bends: [ArtworkWarp],
                       brushStrokes: [BrushStroke], waveStyle: WaveStyle, contourStyle: ContourStyle,
                       prismStyle: PrismStyle, magneticStyle: MagneticStyle, objects: [WallpaperObject]?,
                       pairedAurora: Bool, ramp: [SIMD3<Double>], auroraRamp: [SIMD3<Double>]) throws -> Data? {
        guard let mode = mode(for: generatorID), let pipeline,
              width <= Int(UInt32.max), height <= Int(UInt32.max),
              ramp.count == 4097, !wallpaper.stops.isEmpty else { return nil }
        try Task.checkCancellation()
        let crop = viewport.canvasCrop
        let angle = framing.rotation * .pi / 180
        let brightness: Double
        switch adjustments.toneIsPaletteFilter ? .default : adjustments.tone {
        case .light: brightness = 12
        case .dark: brightness = -15
        case .oled: brightness = 0
        case .default: brightness = 0
        case nil: brightness = adjustments.brightness
        }
        let variation = WallpaperGeneration.patternVariation(seed: wallpaper.seed)
        var values: [Float] = [Float(crop.minX), Float(crop.minY), Float(crop.width), Float(crop.height),
                               Float(framing.x), Float(framing.y), Float(1 / framing.scale),
                               Float(cos(angle)), Float(sin(angle)), Float(adjustments.complexity / 100),
                               Float(adjustments.symmetry / 100), Float(Double(wallpaper.seed % 10_000) / 10_000 * 2 * .pi),
                               Float(adjustments.blur == 0 ? adjustments.grainAmount : 0), 0, 0, 0, 0, 0, 0,
                               Float(adjustments.saturation), Float(brightness),
                               Float(crop.width / Double(width)), Float(crop.height / Double(height)),
                               Float(!adjustments.toneIsPaletteFilter && generatorID == WallpaperGeneration.dichroicFilmID ? (adjustments.tone == .dark ? 1 : adjustments.tone == .light ? 2 : adjustments.tone == .oled ? 3 : 0) : 0),
                               Float(variation.x), Float(variation.y), Float(variation.z), Float(variation.w)]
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
        let activeBends = bends.filter { $0.dx != 0 || $0.dy != 0 }
        let bendData = activeBends.map { SIMD4<Float>(Float($0.center.x), Float($0.center.y), Float($0.dx), Float($0.dy)) }
        let gpuRamp = ramp.map { SIMD4<Float>(Float($0.x), Float($0.y), Float($0.z), 0) }
        let stopPositions = wallpaper.stops.map { Float($0.position) }
        let targetKind: WallpaperObjectKind? = switch mode {
        case 8: .paperLayer
        case 9: .glassArc
        case 10: .magneticPole
        case 11: .aurora
        default: nil
        }
        let layers = objects?.filter {
            mode == 12 ? ($0.kind == .planet || $0.kind == .earth) : $0.kind == targetKind
        } ?? []
        let objectData = layers.flatMap { object -> [SIMD4<Float>] in
            let angle = object.rotation * .pi / 180
            let model: PlanetModel = object.kind == .earth ? .earth : (object.planetModel ?? (object.variant == 0 ? .jupiter : .mars))
            let modelIndex = PlanetModel.allCases.firstIndex(of: model) ?? 0
            let rotation = (object.surfaceRotation ?? Double(wallpaper.seed % 10_000) / 10_000 * 360) * .pi / 180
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
        let auroraData = auroraRamp.isEmpty ? [SIMD4<Float>.zero] : auroraRamp.map { SIMD4<Float>(Float($0.x), Float($0.y), Float($0.z), 0) }
        let contour: UInt32 = switch contourStyle { case .flowing: 0; case .layered: 1; case .legacyLayered: 2 }
        let magnetic: UInt32 = switch magneticStyle { case .filaments: 0; case .ribbons: 1; case .contours: 2; case .glow: 3 }
        // Upload each planetary texture once per process; unrelated models use a harmless dummy buffer.
        var textures: [(buffer: MTLBuffer, width: Int, height: Int)?] = Array(repeating: nil, count: PlanetModel.allCases.count)
        if mode == 12 {
            for object in layers {
                let model: PlanetModel = object.kind == .earth ? .earth : (object.planetModel ?? (object.variant == 0 ? .jupiter : .mars))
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
        let tileRows = min(height, 128)
        let bufferLength = rowBytes * tileRows
        guard bufferLength <= pipeline.device.maxBufferLength,
              let output = pipeline.device.makeBuffer(length: bufferLength, options: .storageModeShared),
              let rampBuffer = pipeline.device.makeBuffer(bytes: gpuRamp, length: gpuRamp.count * MemoryLayout<SIMD4<Float>>.stride, options: .storageModeShared),
              let stopsBuffer = pipeline.device.makeBuffer(bytes: stopPositions, length: stopPositions.count * MemoryLayout<Float>.stride, options: .storageModeShared) else { return nil }
        let bendsForBuffer = bendData.isEmpty ? [SIMD4<Float>.zero] : bendData
        guard let bendBuffer = pipeline.device.makeBuffer(bytes: bendsForBuffer, length: bendsForBuffer.count * MemoryLayout<SIMD4<Float>>.stride, options: .storageModeShared),
              let objectBuffer = pipeline.device.makeBuffer(bytes: objectBufferData, length: objectBufferData.count * MemoryLayout<SIMD4<Float>>.stride, options: .storageModeShared),
              let auroraBuffer = pipeline.device.makeBuffer(bytes: auroraData, length: auroraData.count * MemoryLayout<SIMD4<Float>>.stride, options: .storageModeShared),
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
                                          UInt32(bendData.count), UInt32(stopPositions.count), style,
                                          UInt32(truncatingIfNeeded: wallpaper.seed), UInt32(truncatingIfNeeded: wallpaper.seed >> 32),
                                          UInt32(layers.count), objects == nil ? 0 : 1, pairedAurora ? 1 : 0, contour, magnetic,
                                          brushData.isEmpty ? 0 : 1]
                guard let command = pipeline.queue.makeCommandBuffer(), let encoder = command.makeComputeCommandEncoder() else { return false }
                encoder.setComputePipelineState(pipeline.state)
                encoder.setBuffer(output, offset: 0, index: 0)
                encoder.setBuffer(rampBuffer, offset: 0, index: 1)
                values.withUnsafeBytes { encoder.setBytes($0.baseAddress!, length: $0.count, index: 2) }
                metadata.withUnsafeBytes { encoder.setBytes($0.baseAddress!, length: $0.count, index: 3) }
                encoder.setBuffer(bendBuffer, offset: 0, index: 4)
                encoder.setBuffer(stopsBuffer, offset: 0, index: 5)
                encoder.setBuffer(objectBuffer, offset: 0, index: 6)
                encoder.setBuffer(auroraBuffer, offset: 0, index: 7)
                encoder.setBuffer(brushBuffer, offset: 0, index: 8)
                encoder.setBuffer(offsetBuffer, offset: 0, index: 9)
                encoder.setBuffer(indexBuffer, offset: 0, index: 10)
                for index in textures.indices { encoder.setBuffer(textures[index]?.buffer ?? indexBuffer, offset: 0, index: 11 + index) }
                textureInfo.withUnsafeBytes { encoder.setBytes($0.baseAddress!, length: $0.count, index: 19) }
                let threadsWide = pipeline.state.threadExecutionWidth
                let threadsHigh = max(1, min(8, pipeline.state.maxTotalThreadsPerThreadgroup / threadsWide))
                encoder.dispatchThreads(MTLSize(width: width, height: rows, depth: 1),
                                        threadsPerThreadgroup: MTLSize(width: threadsWide, height: threadsHigh, depth: 1))
                encoder.endEncoding()
                command.commit()
                command.waitUntilCompleted()
                try Task.checkCancellation()
                guard command.status == .completed else { return false }
                memcpy(base.advanced(by: start * rowBytes), output.contents(), rows * rowBytes)
            }
            return true
        }
        return succeeded ? data : nil
    }
}
