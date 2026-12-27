import CoreGraphics
import Foundation
import Metal

enum GradientGPUChecks {
    private struct Failure: Error, CustomStringConvertible { let description: String }

    static func run() async throws {
        guard MTLCreateSystemDefaultDevice() != nil else {
            print("Skipped Metal parity checks: no Metal device")
            return
        }
        guard GradientGPU.isAvailable else { throw Failure(description: "Metal device exists but the compute pipeline did not load") }
        // Check scene geometry and feature switches on both renderers, including crops.
        for scene in NatureScene.allCases {
            for seed: UInt64 in [719, 1701, UInt64.max, 117, 392] {
                let wallpaper = GradientGenerator.generate(seed: seed, selection: .linear)
                var options = NatureOptions.preset(scene)
                if seed == 1701 { options.showClouds = false; options.showSun = false }
                options.timeOfDay = seed == 719 ? .sunrise : seed == 1701 || seed == 392 ? .sunset : seed == 117 ? .day : .night
                options.style = seed == 719 ? .simple : seed == 1701 ? .oilPainting : .photorealistic
                let symmetry: Double = seed == 719 ? 50 : seed == 117 ? 100 : seed == 1701 ? 20 : seed == 392 ? 37 : 0
                let look = WallpaperAdjustments(saturation: 17, complexity: 55, symmetry: symmetry)
                func nature(_ backend: GradientRenderer.Backend) throws -> Data {
                    let result = try GradientRenderer.image(for: wallpaper, width: 191, height: 163,
                        framing: ArtworkTransform(x: 0.05, y: -0.07, scale: 1.15, rotation: 9),
                        adjustments: look, viewport: WallpaperSize(width: 3024, height: 1964),
                        generatorID: WallpaperGeneration.natureID, natureOptions: options, backend: backend)
                    guard let pixels = result.dataProvider?.data else { throw Failure(description: "Missing scenery pixels") }
                    return pixels as Data
                }
                let cpu = try nature(.cpu), gpu = try nature(.gpu)
                var sum = 0, outliers = 0
                for (a, b) in zip(cpu, gpu) {
                    let delta = abs(Int(a) - Int(b))
                    sum += delta
                    if delta > 8 { outliers += 1 }
                }
                guard cpu.count == gpu.count, Double(sum) / Double(cpu.count) < 0.5,
                      Double(outliers) / Double(cpu.count) < 0.01 else {
                    throw Failure(description: "Nature Metal parity failed for \(scene), seed \(seed): mean \(Double(sum) / Double(cpu.count)), outliers \(outliers)")
                }
            }
        }
        do {
            let wallpaper = GradientGenerator.generate(seed: 233)
            var moon = WallpaperObject(kind: .planet, center: GradientPoint(x: 0.5, y: 0.5), radius: 0.22)
            moon.planetModel = .moon
            func renderMoon(_ backend: GradientRenderer.Backend) throws -> Data {
                let image = try GradientRenderer.image(for: wallpaper, width: 129, height: 137,
                    generatorID: WallpaperGeneration.planetsID, objects: [moon], backend: backend)
                guard let pixels = image.dataProvider?.data else { throw Failure(description: "Missing Moon pixels") }
                return pixels as Data
            }
            let cpu = try renderMoon(.cpu), gpu = try renderMoon(.gpu)
            let total = zip(cpu, gpu).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }
            guard Double(total) / Double(cpu.count) < 0.1 else {
                throw Failure(description: "Moon Metal parity failed: mean \(Double(total) / Double(cpu.count))")
            }
        }
        do {
            let wallpaper = GradientGenerator.generate(seed: 240, selection: .linear)
            let objects = WallpaperObject.generated(for: WallpaperGeneration.planetsID, seed: 240, symmetry: 20)
            func mercury(_ backend: GradientRenderer.Backend) throws -> Data {
                let image = try GradientRenderer.image(for: wallpaper, width: 129, height: 137,
                    framing: ArtworkTransform(x: 0.1, y: -0.07, scale: 1.3, rotation: 17),
                    adjustments: WallpaperAdjustments(saturation: 17, grain: 23, complexity: 56, symmetry: 20),
                    viewport: WallpaperSize(width: 3024, height: 1964),
                    generatorID: WallpaperGeneration.planetsID, objects: objects, backend: backend)
                guard let bytes = image.dataProvider?.data else { throw Failure(description: "Missing planet pixels") }
                return bytes as Data
            }
            let cpu = try mercury(.cpu), gpu = try mercury(.gpu)
            let error = zip(cpu, gpu).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }
            guard Double(error) / Double(cpu.count) < 0.05 else {
                throw Failure(description: "Neutral planet Metal parity failed: mean \(Double(error) / Double(cpu.count))")
            }
        }
        let generators = [GradientGenerator.id, WallpaperGeneration.cosmicVeilID, WallpaperGeneration.silkenCurrentID, WallpaperGeneration.chromaticWhirlID, WallpaperGeneration.luminousMistID, "radiant-core", WallpaperGeneration.vaporDriftID, WallpaperGeneration.wavesID, WallpaperGeneration.causticsID,
                          WallpaperGeneration.prismsID, WallpaperGeneration.liquidInkID,
                          WallpaperGeneration.liquidMetalID, WallpaperGeneration.dichroicFilmID,
                          WallpaperGeneration.contoursID, WallpaperGeneration.layeredPaperID,
                          WallpaperGeneration.magneticFieldsID,
                          WallpaperGeneration.auroraID, WallpaperGeneration.planetsID,
                          WallpaperGeneration.starfieldID, WallpaperGeneration.earthID, WallpaperGeneration.spectralFlowID,
                          WallpaperGeneration.opticalOrbitsID, WallpaperGeneration.fluidChromeID, WallpaperGeneration.softHorizonID]
        let framing = ArtworkTransform(x: 0.1, y: -0.07, scale: 1.3, rotation: 17)
        let look = WallpaperAdjustments(saturation: 17, grain: 23, complexity: 56, symmetry: 20, tone: .light)
        for (number, id) in generators.enumerated() {
            let styles: [WaveStyle] = id == WallpaperGeneration.wavesID || id == WallpaperGeneration.causticsID || id == WallpaperGeneration.layeredPaperID ? WaveStyle.allCases : [.flowing]
            for shape in [GradientShapeSelection.linear, .radial, .angular] {
                let wallpaper = GradientGenerator.generate(seed: UInt64(222 + number), selection: shape)
                for style in styles {
                    for prism in id == WallpaperGeneration.prismsID ? PrismStyle.allCases : [.waves] {
                      for contour in id == WallpaperGeneration.contoursID ? ContourStyle.allCases : [.flowing] {
                       for magnetic in id == WallpaperGeneration.magneticFieldsID ? MagneticStyle.allCases : [.filaments] {
                        let objects = WallpaperObject.generated(for: id, seed: wallpaper.seed, symmetry: look.symmetry)
                        func render(_ backend: GradientRenderer.Backend) throws -> Data {
                            let image = try GradientRenderer.image(for: wallpaper, width: 129, height: 137,
                                framing: framing, adjustments: look, viewport: WallpaperSize(width: 3024, height: 1964),
                                generatorID: id, waveStyle: style, contourStyle: contour,
                                objects: objects, prismStyle: prism, magneticStyle: magnetic, backend: backend)
                            guard let bytes = image.dataProvider?.data else { throw Failure(description: "Missing image pixels") }
                            return bytes as Data
                        }
                        let cpu = try render(.cpu), gpu = try render(.gpu)
                        var total = 0, outliers = 0
                        for (a, b) in zip(cpu, gpu) {
                            let error = abs(Int(a) - Int(b))
                            total += error
                            if error > 3 { outliers += 1 }
                        }
                        guard cpu.count == gpu.count, Double(total) / Double(cpu.count) < 0.05,
                              Double(outliers) / Double(cpu.count) < 0.002 else {
                            throw Failure(description: "Metal parity failed for \(id), \(shape), \(style), \(prism): mean \(Double(total) / Double(cpu.count)), outliers \(outliers)")
                        }
                       }
                      }
                    }
                }
            }
        }
        for size in [WallpaperSize(width: 150, height: 100), WallpaperSize(width: 100, height: 150)] {
            for seed: UInt64 in [12, 91, 718] {
                for detail in [0.0, 100.0] {
                    let wallpaper = GradientGenerator.generate(seed: seed, selection: .linear)
                    func chrome(_ backend: GradientRenderer.Backend) throws -> Data {
                        let image = try GradientRenderer.image(for: wallpaper, width: size.width, height: size.height,
                            adjustments: WallpaperAdjustments(complexity: detail, symmetry: 35), viewport: size,
                            generatorID: WallpaperGeneration.fluidChromeID, backend: backend)
                        guard let pixels = image.dataProvider?.data else { throw Failure(description: "Missing fluid chrome pixels") }
                        return pixels as Data
                    }
                    let cpu = try chrome(.cpu), gpu = try chrome(.gpu)
                    let error = zip(cpu, gpu).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }
                    guard Double(error) / Double(cpu.count) < 0.05 else {
                        throw Failure(description: "Fluid Chrome Metal parity failed at \(size), seed \(seed), detail \(detail)")
                    }
                }
            }
        }
        var glassLook = WallpaperAdjustments(blur: 45, tone: .default)
        glassLook.glassPanes = 12
        let glassWallpaper = GradientGenerator.generate(seed: 472, selection: .radial)
        let glassTransform = ArtworkTransform(rotation: 27)
        func glass(_ backend: GradientRenderer.Backend) throws -> Data {
            let image = try GradientRenderer.image(for: glassWallpaper, width: 160, height: 128,
                framing: glassTransform, adjustments: glassLook, backend: backend)
            guard let data = image.dataProvider?.data else { throw Failure(description: "Missing glass pixels") }
            return data as Data
        }
        let cpuGlass = try glass(.cpu), gpuGlass = try glass(.gpu)
        let glassError = zip(cpuGlass, gpuGlass).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }
        guard Double(glassError) / Double(cpuGlass.count) < 0.3 else {
            throw Failure(description: "Metal parity failed for rotated post-blur glass")
        }
        do {
            var look = WallpaperAdjustments(blur: 28)
            look.selectOverlay(.pixel)
            look.pixelIntensity = 100
            let wallpaper = GradientGenerator.generate(seed: 916, selection: .radial)
            func pixelImage(_ backend: GradientRenderer.Backend) throws -> Data {
                let image = try GradientRenderer.image(for: wallpaper, width: 512, height: 512,
                    adjustments: look, viewport: WallpaperCanvas.size, backend: backend)
                guard let pixels = image.dataProvider?.data else { throw Failure(description: "Missing pixel overlay pixels") }
                return pixels as Data
            }
            let cpu = try pixelImage(.cpu), gpu = try pixelImage(.gpu)
            var sum = 0, outliers = 0
            for (a, b) in zip(cpu, gpu) {
                let delta = abs(Int(a) - Int(b))
                sum += delta
                if delta > 4 { outliers += 1 }
            }
            guard Double(sum) / Double(cpu.count) < 0.6 && Double(outliers) / Double(cpu.count) < 0.02 else {
                throw Failure(description: "Pixel overlay Metal parity failed: mean \(Double(sum) / Double(cpu.count)), outliers \(outliers)")
            }
        }
        // Extreme detail, symmetry, seed, and transform values exercise precision and hard bands.
        for id in generators {
            let wallpaper = GradientGenerator.generate(seed: UInt64.max, selection: .angular)
            let detail = WallpaperGeneration.isSpace(id) ? 200.0 : 100.0
            let look = WallpaperAdjustments(saturation: 100, grain: 100, complexity: detail, symmetry: 100, tone: .dark)
            let transform = ArtworkTransform(x: 0.1, y: -0.15, scale: 0.5, rotation: 179)
            let objects = WallpaperObject.generated(for: id, seed: wallpaper.seed, symmetry: look.symmetry)
            func image(_ backend: GradientRenderer.Backend) throws -> Data {
                let result = try GradientRenderer.image(for: wallpaper, width: 257, height: 193,
                    framing: transform, adjustments: look, generatorID: id, waveStyle: .layered,
                    contourStyle: .layered, objects: objects, prismStyle: .hypernova,
                    magneticStyle: .contours, backend: backend)
                guard let pixels = result.dataProvider?.data else { throw Failure(description: "Missing extreme-setting pixels") }
                return pixels as Data
            }
            let cpu = try image(.cpu), gpu = try image(.gpu)
            var total = 0, outliers = 0
            for (a, b) in zip(cpu, gpu) { let delta = abs(Int(a) - Int(b)); total += delta; if delta > 3 { outliers += 1 } }
            guard Double(total) / Double(cpu.count) < 0.2 && Double(outliers) / Double(cpu.count) < 0.005 else {
                throw Failure(description: "Metal parity failed at extreme settings for \(id): mean \(Double(total) / Double(cpu.count)), outliers \(outliers)")
            }
        }
        // Exercise all texture bindings, individual layer edits, and extended space detail.
        let spaceWallpaper = GradientGenerator.generate(seed: 889, selection: .linear)
        for model in PlanetModel.allCases {
            var planet = WallpaperObject(kind: .planet, center: GradientPoint(x: 0.48, y: 0.5), radius: 0.38)
            planet.planetModel = model
            planet.surfaceRotation = 37
            planet.rotation = 12
            let look = WallpaperAdjustments(saturation: -22, grain: 12, complexity: 180, symmetry: 45, tone: .dark)
            func image(_ backend: GradientRenderer.Backend) throws -> Data {
                let result = try GradientRenderer.image(for: spaceWallpaper, width: 257, height: 193,
                    adjustments: look, generatorID: WallpaperGeneration.planetsID, objects: [planet], backend: backend)
                guard let pixels = result.dataProvider?.data else { throw Failure(description: "Missing planet pixels") }
                return pixels as Data
            }
            let cpu = try image(.cpu), gpu = try image(.gpu)
            var total = 0, outliers = 0
            for (a, b) in zip(cpu, gpu) { let delta = abs(Int(a) - Int(b)); total += delta; if delta > 3 { outliers += 1 } }
            guard Double(total) / Double(cpu.count) < 0.08 && Double(outliers) / Double(cpu.count) < 0.003 else {
                throw Failure(description: "Metal texture parity failed for \(model): mean \(Double(total) / Double(cpu.count)), outliers \(outliers)")
            }
        }
        for id in [WallpaperGeneration.auroraID, WallpaperGeneration.magneticFieldsID,
                   WallpaperGeneration.layeredPaperID] {
            guard var layers = WallpaperObject.generated(for: id, seed: 54, symmetry: 20), !layers.isEmpty else {
                throw Failure(description: "Missing layers for \(id)")
            }
            layers[0].center.x += 0.08
            layers[0].rotation = 29
            layers[0].radius *= 0.8
            if layers.count > 1 { layers[1].isVisible = false }
            let look = WallpaperAdjustments(complexity: 67, symmetry: 20, tone: .default)
            func image(_ backend: GradientRenderer.Backend) throws -> Data {
                let result = try GradientRenderer.image(for: spaceWallpaper, width: 129, height: 137,
                    adjustments: look, generatorID: id, objects: layers, backend: backend)
                guard let pixels = result.dataProvider?.data else { throw Failure(description: "Missing editable layer pixels") }
                return pixels as Data
            }
            let cpu = try image(.cpu), gpu = try image(.gpu)
            let total = zip(cpu, gpu).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }
            guard Double(total) / Double(cpu.count) < 0.05 else { throw Failure(description: "Metal parity failed for edited \(id) layers") }
        }
        let wallpaper = GradientGenerator.generate(seed: 55, selection: .linear)
        let stroke = BrushStroke(radius: 0.1, strength: 1, dabs: [
            BrushDab(center: GradientPoint(x: 0.5, y: 0.5), dx: 0.2, dy: 0.1),
            BrushDab(center: GradientPoint(x: 0.02, y: 0.95), dx: -0.1, dy: -0.2),
            BrushDab(center: GradientPoint(x: 0.6, y: 0.48), dx: 0.1, dy: 0.05)])
        let gpuBrush = try GradientRenderer.image(for: wallpaper, width: 129, height: 137, brushStrokes: [stroke], backend: .gpu)
        let cpuBrush = try GradientRenderer.image(for: wallpaper, width: 129, height: 137, brushStrokes: [stroke], backend: .cpu)
        func bytes(_ image: CGImage) throws -> Data {
            guard let data = image.dataProvider?.data else { throw Failure(description: "Missing pixel buffer") }
            return data as Data
        }
        let gpuBytes = try bytes(gpuBrush), cpuBytes = try bytes(cpuBrush)
        let brushError = zip(gpuBytes, cpuBytes).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }
        guard Double(brushError) / Double(gpuBytes.count) < 0.05 else { throw Failure(description: "GPU brush displacement differs from the CPU") }
        let blurLook = WallpaperAdjustments(grain: 80, complexity: 35, blur: 20, tone: .default)
        let blurredCPU = try GradientRenderer.image(for: wallpaper, width: 129, height: 137, adjustments: blurLook, backend: .cpu)
        let blurredGPU = try GradientRenderer.image(for: wallpaper, width: 129, height: 137, adjustments: blurLook, backend: .gpu)
        let blurCPUBytes = try bytes(blurredCPU), blurGPUBytes = try bytes(blurredGPU)
        let blurError = zip(blurCPUBytes, blurGPUBytes).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }
        guard Double(blurError) / Double(blurCPUBytes.count) < 0.08 else { throw Failure(description: "GPU grain after blur differs from the CPU") }
        let auto = try GradientRenderer.image(for: wallpaper, width: 80, height: 60, generatorID: "unsupported")
        let cpu = try GradientRenderer.image(for: wallpaper, width: 80, height: 60, generatorID: "unsupported", backend: .cpu)
        guard try bytes(auto) == bytes(cpu) else { throw Failure(description: "Unsupported generators must use the CPU fallback") }
        do {
            _ = try GradientRenderer.image(for: wallpaper, width: 80, height: 60, generatorID: "unsupported", backend: .gpu)
            throw Failure(description: "Forced GPU must reject unsupported generators")
        } catch GradientRenderer.RenderError.gpuUnavailable {}
        var sharedEarth = WallpaperObject(kind: .earth, center: GradientPoint(x: 0.5, y: 0.5), radius: 0.3)
        sharedEarth.surfaceRotation = 30
        let earthLayer = sharedEarth
        func renderEarth() throws -> Data {
            let image = try GradientRenderer.image(for: wallpaper, width: 129, height: 137,
                generatorID: WallpaperGeneration.earthID, objects: [earthLayer], backend: .gpu)
            guard let data = image.dataProvider?.data else { throw Failure(description: "Missing concurrent Earth pixels") }
            return data as Data
        }
        let expected = try renderEarth()
        try await withThrowingTaskGroup(of: Data.self) { group in
            for _ in 0..<4 { group.addTask { try renderEarth() } }
            for try await data in group {
                guard data == expected else { throw Failure(description: "Concurrent GPU renders must remain independent") }
            }
        }
        let cancelled = Task { () throws -> CGImage in
            withUnsafeCurrentTask { $0?.cancel() }
            return try GradientRenderer.image(for: wallpaper, width: 512, height: 512, backend: .gpu)
        }
        do {
            _ = try await cancelled.value
            throw Failure(description: "Cancelled GPU render unexpectedly completed")
        } catch is CancellationError {}
        let (started, signal) = AsyncStream<Void>.makeStream()
        let layers = WallpaperObject.generated(for: WallpaperGeneration.planetsID, seed: 55, symmetry: 0)
        let inFlight = Task.detached { () throws -> CGImage in
            signal.yield(())
            signal.finish()
            return try GradientRenderer.image(for: wallpaper, width: 6144, height: 6144,
                                              generatorID: WallpaperGeneration.planetsID,
                                              objects: layers, backend: .gpu)
        }
        var iterator = started.makeAsyncIterator()
        _ = await iterator.next()
        try await Task.sleep(for: .milliseconds(5))
        inFlight.cancel()
        do {
            _ = try await inFlight.value
            throw Failure(description: "In-flight GPU render unexpectedly completed before cancellation")
        } catch is CancellationError {}
        print("Passed Metal/CPU parity, brush displacement, concurrency, fallback, and cancellation")
    }
}
