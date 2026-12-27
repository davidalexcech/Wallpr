import CoreGraphics
import CoreImage
import Foundation
import Metal
import os

enum GradientRenderer {
    private static let gpuBlurContext: CIContext? = MTLCreateSystemDefaultDevice().map {
        CIContext(mtlDevice: $0, options: [.cacheIntermediates: false])
    }
    private static let cpuBlurContext = CIContext(options: [.useSoftwareRenderer: true, .cacheIntermediates: false])
    enum Backend { case automatic, cpu, gpu }

    enum RenderError: LocalizedError {
        case invalidSize
        case gpuUnavailable
        case imageCreationFailed
        case invalidArtwork

        var errorDescription: String? {
            switch self {
            case .invalidSize: "Choose an image size between 1 and 8192 pixels per side."
            case .gpuUnavailable: "Metal couldn’t render the wallpaper."
            case .imageCreationFailed: "Wallpr couldn’t create the image. Try a smaller size."
            case .invalidArtwork: "Check the wallpaper’s colors, geometry and effects."
            }
        }
    }

    // Edits to geometry, effects and zoom share the same 4097 palette samples.
    // Compute misses outside the lock so independent exports never wait on previews.
    private struct RampKey: Equatable, Sendable {
        let stops: [GradientStop]
        let smoothEnds: Bool
        let saturation: Double
    }

    private static let lastRamp = OSAllocatedUnfairLock(initialState: (RampKey, [SIMD3<Double>])?.none)

    private static func samples(for key: RampKey) -> [SIMD3<Double>] {
        if let hit = lastRamp.withLock({ $0?.0 == key ? $0?.1 : nil }) { return hit }
        let gradient = GradientRamp(stops: key.stops, smoothEnds: key.smoothEnds)
        let samples = (0...4096).map {
            adjusted(gradient.color(at: Double($0) / 4096), saturation: key.saturation)
        }
        lastRamp.withLock { $0 = (key, samples) }
        return samples
    }

    /// Rasterizes the viewport's center crop at the requested pixel resolution.
    /// Keep the viewport fixed when rendering a smaller preview of the same output.
    static func image(for wallpaper: GradientWallpaper, width: Int, height: Int,
                      framing: ArtworkTransform = ArtworkTransform(),
                      adjustments originalAdjustments: WallpaperAdjustments = WallpaperAdjustments(),
                      viewport: WallpaperSize? = nil, shapeViewport: WallpaperSize? = nil,
                      generatorID: String = GradientGenerator.id,
                      waveStyle: WaveStyle = .flowing, contourStyle: ContourStyle = .flowing,
                      brushStrokes: [BrushStroke] = [], objects: [WallpaperObject]? = nil, prismStyle: PrismStyle = .waves,
                      magneticStyle: MagneticStyle = .filaments, natureOptions: NatureOptions = NatureOptions(), starfieldStyle: StarfieldStyle = .starfield,
                      radiantCenter: GradientPoint? = nil,
                      backend: Backend = .automatic) throws -> CGImage {
        let viewport = viewport ?? WallpaperSize(width: width, height: height)
        let shapeViewport = shapeViewport ?? viewport
        var adjustments = originalAdjustments
        if WallpaperGeneration.usesColorOnlyControls(generatorID) {
            // This design is controlled by its palette and viewport only.
            adjustments.saturation = 0; adjustments.complexity = 0; adjustments.symmetry = 0
            adjustments.blur = 0; adjustments.grain = 0
        }
        try Task.checkCancellation()
        guard WallpaperSize(width: width, height: height).isExportable, viewport.isValid, shapeViewport.isValid else {
            throw RenderError.invalidSize
        }
        // Both samplers clamp legacy angular sweeps to the editable range.
        var validated = wallpaper
        if case let .angular(center, angle, sweep) = wallpaper.geometry, sweep.isFinite {
            validated.geometry = .angular(center: center, startAngle: angle,
                                          sweep: GradientGeometry.editableSweepRange.clamping(sweep))
        }
        guard validated.isValid, framing.isValid, radiantCenter?.isValid != false,
              brushStrokes.allSatisfy(\.isValid), objects?.allSatisfy(\.isValid) != false,
              adjustments.isValid(for: generatorID) else {
            throw RenderError.invalidArtwork
        }
        let rowBytes = width * 4
        let byteCount = rowBytes * height

        let grain = adjustments.grainAmount
        let stops: [GradientStop]
        if generatorID == WallpaperGeneration.prismsID {
            let spectrum: [UInt32] = [0xEC386C, 0xFF934D, 0xFFE2A0, 0xA6E5F8, 0x698FF4, 0xAD72E5, 0xEC386C]
            stops = prismStyle == .hypernova ? hypernovaStops(seed: wallpaper.seed) : spectrum.enumerated().map {
                GradientStop(id: $0.offset, color: GradientColor(hex: $0.element), position: Double($0.offset) / Double(spectrum.count - 1))
            }
        } else {
            stops = wallpaper.stops
        }
        let ramp = samples(for: RampKey(stops: stops,
            smoothEnds: generatorID == GradientGenerator.id && wallpaper.geometry.shape == .angular,
            saturation: adjustments.saturation))
        try Task.checkCancellation()
        // Shaded materials supply their own black. Skip a long near-black ramp
        // prefix so dark palettes retain visible pigment inside the lit surfaces.
        let materialOffset: Double
        if WallpaperGeneration.usesShadedMaterial(generatorID) {
            func luma(_ color: SIMD3<Double>) -> Double { color.x * 0.2126 + color.y * 0.7152 + color.z * 0.0722 }
            let peak = ramp.reduce(0.0) { max($0, luma($1)) }
            let threshold = max(0.005, peak * 0.10)
            let firstVisible = ramp.firstIndex { luma($0) > threshold } ?? 0
            materialOffset = min(0.35, Double(firstVisible) / 4096)
        } else {
            materialOffset = 0
        }
        let crop = viewport.canvasCrop
        let resolvedObjects: [WallpaperObject]?
        if let objects {
            resolvedObjects = objects
        } else if [WallpaperGeneration.layeredPaperID,
                   WallpaperGeneration.planetsID, WallpaperGeneration.earthID].contains(generatorID) {
            resolvedObjects = WallpaperObject.generated(for: generatorID, seed: wallpaper.seed, symmetry: adjustments.symmetry, creationComplexity: adjustments.complexity)
        } else {
            resolvedObjects = nil
        }
        let visibleObjects = resolvedObjects.map { $0.filter(\.isVisible) }
        let pairedAurora: Bool
        if let items = visibleObjects, items.count == 2, items[0].kind == .aurora, items[1].kind == .aurora {
            pairedAurora = items[0].variant == 0 && items[1].variant == 1 &&
                items[0].center == items[1].center && items[0].radius == items[1].radius &&
                items[0].rotation == items[1].rotation
        } else {
            pairedAurora = false
        }
        let radiantCenter = radiantCenter ?? PrismaticFlarePattern.defaultCenter(seed: wallpaper.seed)
        let gpuPixels = backend == .cpu ? nil : try GradientGPU.pixels(
            for: wallpaper, width: width, height: height, framing: framing, adjustments: adjustments,
            viewport: viewport, shapeViewport: shapeViewport, generatorID: generatorID, brushStrokes: brushStrokes,
            waveStyle: waveStyle, contourStyle: contourStyle, prismStyle: prismStyle,
            magneticStyle: magneticStyle, objects: visibleObjects, pairedAurora: pairedAurora,
            ramp: ramp, materialOffset: materialOffset,
            natureOptions: natureOptions, starfieldStyle: starfieldStyle, radiantCenter: radiantCenter)
        var pixels: Data
        if let gpuPixels {
            pixels = gpuPixels
        } else {
            if backend == .gpu { throw RenderError.gpuUnavailable }
            let last = Double(ramp.count - 1)
            let canvasWidth = Double(WallpaperCanvas.size.width), canvasHeight = Double(WallpaperCanvas.size.height)
            let left = crop.minX * canvasWidth, top = crop.minY * canvasHeight
            let stepX = crop.width * canvasWidth / Double(width), stepY = crop.height * canvasHeight / Double(height)
            let project = projection(for: wallpaper.geometry, width: canvasWidth, height: canvasHeight)
            let mapping = framing.mapping(aspect: WallpaperCanvas.aspect)
            let phase = Double(wallpaper.seed % 10_000) / 10_000 * 2 * Double.pi
            let isWaves = generatorID == WallpaperGeneration.wavesID
            let complexity = adjustments.complexity / 100, symmetry = adjustments.symmetry / 100
            let sampler = WallpaperGeneration.pattern(for: generatorID)
            let patternVariation = WallpaperGeneration.patternVariation(seed: wallpaper.seed)
            let shapeCrop = shapeViewport.canvasCrop
            let shapeVector = SIMD4(Double(shapeCrop.minX), Double(shapeCrop.minY), Double(shapeCrop.width), Double(shapeCrop.height))
            let flareAngle = PrismaticFlarePattern.orientation(variation: patternVariation.z, symmetry: symmetry)
            let vortices = [WallpaperGeneration.cosmicVeilID, WallpaperGeneration.chromaticWhirlID].contains(generatorID)
                ? MarbleFlowPattern.vortices(variation: patternVariation, symmetry: symmetry) : []
            let patternContext = PatternContext(wallpaper: wallpaper, phase: phase, variation: patternVariation,
                marbleVortices: vortices, shapeCrop: shapeVector,
                glowParameters: AdaptiveGlowPattern.Parameters(crop: shapeVector),
                spectralParameters: SpectralFlowPattern.Parameters(variation: patternVariation, phase: phase, symmetry: symmetry),
                flareRotation: SIMD2(cos(flareAngle), sin(flareAngle)), radiantCenter: radiantCenter,
                complexity: complexity, symmetry: symmetry, stepX: stepX, stepY: stepY,
                canvasWidth: canvasWidth, canvasHeight: canvasHeight,
                waveStyle: waveStyle, contourStyle: contourStyle, prismStyle: prismStyle,
                magneticStyle: magneticStyle, natureOptions: natureOptions, starfieldStyle: starfieldStyle,
                prismOffset: 0.12 * sin(phase), causticsFrequency: 3 + 19 * complexity,
                causticsDistortion: 2.2 * (1 - symmetry),
                objects: visibleObjects.map { $0.map(PatternObject.init) }, pairedAurora: pairedAurora)
            pixels = Data(count: byteCount)
            // Index brush dabs by canvas cell so export cost depends on nearby strokes.
            let gridSize = 16
            var brushGrid = Array(repeating: [(BrushDab, Double, Double)](), count: gridSize * gridSize)
            for stroke in brushStrokes where stroke.strength > 0 {
                for dab in stroke.dabs {
                    let reach = stroke.radius * 2
                    let minX = max(0, Int(floor((dab.center.x - reach) * Double(gridSize))))
                    let maxX = min(gridSize - 1, Int(floor((dab.center.x + reach) * Double(gridSize))))
                    let minY = max(0, Int(floor((dab.center.y - reach) * Double(gridSize))))
                    let maxY = min(gridSize - 1, Int(floor((dab.center.y + reach) * Double(gridSize))))
                    if minX <= maxX && minY <= maxY {
                        for row in minY...maxY {
                            for column in minX...maxX {
                                brushGrid[row * gridSize + column].append((dab, stroke.radius, stroke.strength))
                            }
                        }
                    }
                }
            }
            let coordinates = (0..<width).map { left + (Double($0) + 0.5) * stepX }
            // Wave offsets depend on only one axis each, so avoid trigonometry per pixel.
            let waveY: [Double] = isWaves ? coordinates.map {
                WavesPattern.verticalOffset(x: $0, canvasWidth: canvasWidth, canvasHeight: canvasHeight,
                                            phase: phase, complexity: complexity)
            } : []
            try pixels.withUnsafeMutableBytes { rawBuffer in
                let buffer = rawBuffer.bindMemory(to: UInt8.self)
                for y in 0..<height {
                    try Task.checkCancellation()
                    let centerY = top + (Double(y) + 0.5) * stepY
                    let waveX = isWaves ? WavesPattern.horizontalOffset(y: centerY, canvasWidth: canvasWidth,
                        canvasHeight: canvasHeight, phase: phase, complexity: complexity) : 0
                    let noiseRow = wallpaper.seed ^ (UInt64(y) &* 0xBF58476D1CE4E5B9)
                    var offset = y * rowBytes

                    for x in 0..<width {
                        let centerX = coordinates[x]
                        var px = centerX + waveX * (1 - 0.65 * symmetry)
                        var py = centerY + (isWaves ? waveY[x] * (1 - 0.65 * symmetry) : 0)
                        if !brushStrokes.isEmpty {
                            let nx = centerX / canvasWidth
                            let ny = centerY / canvasHeight
                            let column = min(gridSize - 1, max(0, Int(nx * Double(gridSize))))
                            let row = min(gridSize - 1, max(0, Int(ny * Double(gridSize))))
                            for (dab, radius, strength) in brushGrid[row * gridSize + column] {
                                let dx = nx - dab.center.x
                                let dy = ny - dab.center.y
                                let distance = dx * dx + dy * dy
                                if distance < 4 * radius * radius {
                                    let influence = exp(-distance / (radius * radius * 0.5)) * strength
                                    px -= dab.dx * canvasWidth * influence
                                    py -= dab.dy * canvasHeight * influence
                                }
                            }
                        }
                        let point = mapping.artworkPoint(GradientPoint(x: px / canvasWidth, y: py / canvasHeight))
                        var sample = PatternSample(value: generatorID == GradientGenerator.id ?
                            project(point.x * canvasWidth, point.y * canvasHeight) : point.y)
                        if let sampler {
                            sample = sampler(PatternInput(point: point, value: sample.value), patternContext)
                        } else {
                            if generatorID == GradientGenerator.id && (0...1).contains(sample.value) {
                                // Detail adjusts contrast smoothly without creating additional bands.
                                sample.value += complexity * 0.12 * sample.value * (1 - sample.value) * (2 * sample.value - 1)
                            }
                            let centered = 1 - abs(2 * (0...1).clamping(sample.value) - 1)
                            sample.value = sample.value * (1 - symmetry) + centered * symmetry
                        }
                        let value = sample.value
                        let highlight = sample.highlight
                        let shadow = sample.shadow
                        let spaceLight = sample.spaceLight
                        // Gradients extend their end colors; patterned generators continue by reflection.
                        let repeated = value - floor(value / 2) * 2
                        let rawPosition = generatorID == GradientGenerator.id ? (0...1).clamping(value) :
                            (repeated <= 1 ? repeated : 2 - repeated)
                        let position = materialOffset + (1 - materialOffset) * rawPosition
                        let rampSample = position * last
                        let index = Int(rampSample)
                        let fraction = rampSample - Double(index)
                        let base = ramp[index] + (ramp[min(index + 1, ramp.count - 1)] - ramp[index]) * fraction
                        let background = generatorID == WallpaperGeneration.auroraID ? ramp[ramp.count / 2] : base
                        let shaded = background * (1 - shadow)
                        var color = shaded + (SIMD3(repeating: 1) - shaded) * min(1, highlight + spaceLight)
                        if let intrinsic = sample.color {
                            let source = GradientColor(red: intrinsic.x, green: intrinsic.y, blue: intrinsic.z)
                            color = adjusted(source, saturation: adjustments.saturation)
                        }
                        if sample.auroraGlow > 0 {
                            let source = base
                            let luma = source.x * 0.2126 + source.y * 0.7152 + source.z * 0.0722
                            let lift = max(0, (0.62 - luma) / max(1 - luma, 0.000001))
                            let luminous = source + (SIMD3(repeating: 1) - source) * lift
                            color = color * (1 - sample.auroraGlow) + luminous * sample.auroraGlow
                        }
                        let noise = noise(x: x, row: noiseRow)
                        let dither = noise + (adjustments.blur == 0 ? grain : 0) * (noise - 0.5)
                        buffer[offset] = quantize(color.x, offset: dither)
                        buffer[offset + 1] = quantize(color.y, offset: dither)
                        buffer[offset + 2] = quantize(color.z, offset: dither)
                        buffer[offset + 3] = 255
                        offset += 4
                    }
                }
            }
        }

        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let provider = CGDataProvider(data: pixels as CFData),
              let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                                  bytesPerRow: rowBytes, space: space,
                                  bitmapInfo: [.byteOrder32Big, CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue)],
                                  provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else {
            throw RenderError.imageCreationFailed
        }
        func finish(_ image: CGImage) throws -> CGImage {
            try Task.checkCancellation()
            switch adjustments.overlay {
            case .glassPanes where WallpaperGeneration.supportsGlassPanes(generatorID):
                return try opticalGlass(image, viewport: viewport, framing: framing,
                                        panes: adjustments.glassPanes, useGPU: backend != .cpu)
            case .pixel where WallpaperGeneration.supportsPixelOverlay(generatorID):
                return try pixelScreen(image, viewport: viewport, intensity: adjustments.pixelIntensity ?? 0,
                                       useGPU: backend != .cpu)
            default:
                return image
            }
        }
        guard adjustments.blur > 0 else { return try finish(image) }
        try Task.checkCancellation()
        let radius = adjustments.blur / 100 * min(Double(width) / crop.width, Double(height) / crop.height) * 0.025
        let bounds = CGRect(x: 0, y: 0, width: width, height: height)
        let input = CIImage(cgImage: image).clampedToExtent()
        let blurred = input.applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: radius]).cropped(to: bounds)
        guard let output = gpuBlurContext?.createCGImage(blurred, from: bounds, format: .RGBA8, colorSpace: space) ??
                           cpuBlurContext.createCGImage(blurred, from: bounds, format: .RGBA8, colorSpace: space) else {
            throw RenderError.imageCreationFailed
        }
        try Task.checkCancellation()
        guard grain > 0 else { return try finish(output) }
        var finalPixels = Data(count: byteCount)
        try finalPixels.withUnsafeMutableBytes { rawBuffer in
            guard let context = CGContext(data: rawBuffer.baseAddress, width: width, height: height,
                                          bitsPerComponent: 8, bytesPerRow: rowBytes, space: space,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue |
                                            CGBitmapInfo.byteOrder32Big.rawValue) else { throw RenderError.imageCreationFailed }
            context.draw(output, in: bounds)
            let gpuGrain = backend == .cpu ? false : try GradientGPU.applyGrain(
                to: rawBuffer, width: width, height: height, seed: wallpaper.seed, grain: grain)
            if gpuGrain { return }
            if backend == .gpu { throw RenderError.gpuUnavailable }
            // A failed GPU pass may have changed earlier tiles; restore the source first.
            if backend != .cpu { context.draw(output, in: bounds) }
            let buffer = rawBuffer.bindMemory(to: UInt8.self)
            for y in 0..<height {
                try Task.checkCancellation()
                let noiseRow = wallpaper.seed ^ (UInt64(y) &* 0xBF58476D1CE4E5B9)
                for x in 0..<width {
                    let delta = grain * (noise(x: x, row: noiseRow) - 0.5)
                    let offset = y * rowBytes + x * 4
                    for channel in 0..<3 { buffer[offset + channel] = UInt8(clamping: Int((Double(buffer[offset + channel]) + delta).rounded())) }
                }
            }
        }
        guard let finalProvider = CGDataProvider(data: finalPixels as CFData),
              let finalImage = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                                       bytesPerRow: rowBytes, space: space,
                                       bitmapInfo: [.byteOrder32Big, CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)],
                                       provider: finalProvider, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else {
            throw RenderError.imageCreationFailed
        }
        return try finish(finalImage)
    }

    /// Color-responsive diagonal screen in reference-canvas coordinates, after blur and grain.
    private static func pixelScreen(_ image: CGImage, viewport: WallpaperSize, intensity: Double,
                                    useGPU: Bool) throws -> CGImage {
        guard intensity > 0 else { return image }
        let width = image.width, height = image.height, rowBytes = width * 4
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { throw RenderError.imageCreationFailed }
        let bounds = CGRect(x: 0, y: 0, width: width, height: height)
        let crop = viewport.canvasCrop
        let pitch = 14 + intensity * 0.18
        let stepX = crop.width * Double(WallpaperCanvas.size.width) / Double(width)
        let stepY = crop.height * Double(WallpaperCanvas.size.height) / Double(height)
        let visibility = (0...1).clamping(pitch / max(stepX, stepY) - 1)
        guard visibility > 0 else { return image }
        var pixels = Data(count: rowBytes * height)
        try pixels.withUnsafeMutableBytes { raw in
            guard let context = CGContext(data: raw.baseAddress, width: width, height: height,
                                          bitsPerComponent: 8, bytesPerRow: rowBytes, space: space,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue |
                                            CGBitmapInfo.byteOrder32Big.rawValue) else { throw RenderError.imageCreationFailed }
            context.draw(image, in: bounds)
            if useGPU, try GradientGPU.applyPixel(to: raw, width: width, height: height,
                                                  viewport: viewport, intensity: intensity) { return }
            if useGPU { context.draw(image, in: bounds) }
            let buffer = raw.bindMemory(to: UInt8.self)
            for y in 0..<height {
                try Task.checkCancellation()
                let fy = (crop.minY * Double(WallpaperCanvas.size.height) + (Double(y) + 0.5) * stepY) / pitch
                for x in 0..<width {
                    let fx = (crop.minX * Double(WallpaperCanvas.size.width) + (Double(x) + 0.5) * stepX) / pitch
                    // Diagonal cells vary in size and contrast with the local color.
                    let sx = (fx + fy) * 0.7071067811865476
                    let sy = (fy - fx) * 0.7071067811865476
                    let dx = sx - floor(sx) - 0.5, dy = sy - floor(sy) - 0.5
                    let offset = y * rowBytes + x * 4
                    let red = Double(buffer[offset]), green = Double(buffer[offset + 1]), blue = Double(buffer[offset + 2])
                    let luminance = (red * 0.2126 + green * 0.7152 + blue * 0.0722) / 255
                    let t = (0...1).clamping((luminance - 0.04) / 0.68)
                    let tone = t * t * (3 - 2 * t)
                    let radius = 0.12 + 0.10 * tone
                    let edge = (0...1).clamping((max(abs(dx), abs(dy)) - radius) / 0.12)
                    let dot = 1 - edge * edge * (3 - 2 * edge)
                    let amount = intensity / 100 * visibility * tone
                    let shade = amount * 0.16 * (1 - dot)
                    let lift = amount * 0.32 * dot
                    for channel in 0..<3 {
                        let shaded = Double(buffer[offset + channel]) * (1 - shade)
                        let result = shaded + (255 - shaded) * lift
                        buffer[offset + channel] = UInt8(clamping: Int(result.rounded()))
                    }
                }
            }
        }
        guard let provider = CGDataProvider(data: pixels as CFData),
              let result = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                                   bytesPerRow: rowBytes, space: space,
                                   bitmapInfo: [.byteOrder32Big, CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)],
                                   provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else {
            throw RenderError.imageCreationFailed
        }
        return result
    }

    /// Refract the completed image, so glass edges remain crisp over a blurred wallpaper.
    private static func opticalGlass(_ image: CGImage, viewport: WallpaperSize, framing: ArtworkTransform,
                                     panes: Double, useGPU: Bool) throws -> CGImage {
        guard panes >= 1 else { return image }
        let width = image.width, height = image.height, rowBytes = width * 4
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { throw RenderError.imageCreationFailed }
        if useGPU, let accelerated = try GradientGPU.opticalGlass(image: image, space: space,
                viewport: viewport, framing: framing, panes: panes) {
            guard let provider = CGDataProvider(data: accelerated as CFData),
                  let result = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                                       bytesPerRow: rowBytes, space: space,
                                       bitmapInfo: [.byteOrder32Big, CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue)],
                                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else {
                throw RenderError.imageCreationFailed
            }
            return result
        }
        try Task.checkCancellation()
        var source = [UInt8](repeating: 0, count: rowBytes * height)
        try source.withUnsafeMutableBytes { raw in
            guard let context = CGContext(data: raw.baseAddress, width: width, height: height,
                                          bitsPerComponent: 8, bytesPerRow: rowBytes, space: space,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue |
                                            CGBitmapInfo.byteOrder32Big.rawValue) else { throw RenderError.imageCreationFailed }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        let crop = viewport.canvasCrop
        let mapping = framing.mapping(aspect: WallpaperCanvas.aspect)
        let angle = framing.rotation * .pi / 180
        let cosAngle = cos(angle), sinAngle = sin(angle)
        let origin = mapping.artworkPoint(GradientPoint(x: crop.minX + 0.5 * crop.width / Double(width),
                                                        y: crop.minY + 0.5 * crop.height / Double(height)))
        let nextX = mapping.artworkPoint(GradientPoint(x: crop.minX + 1.5 * crop.width / Double(width),
                                                       y: crop.minY + 0.5 * crop.height / Double(height)))
        let nextY = mapping.artworkPoint(GradientPoint(x: crop.minX + 0.5 * crop.width / Double(width),
                                                       y: crop.minY + 1.5 * crop.height / Double(height)))
        let paneXStep = (nextX.x - origin.x) * panes
        let paneYStep = (nextY.x - origin.x) * panes
        var destination = Data(count: rowBytes * height)
        try destination.withUnsafeMutableBytes { raw in
            let out = raw.bindMemory(to: UInt8.self)
            for y in 0..<height {
                try Task.checkCancellation()
                for x in 0..<width {
                    var dx = 0.0, dy = 0.0, highlight = 0.0, shade = 0.0
                    var dispersionX = 0.0, dispersionY = 0.0
                    if panes >= 1 {
                        let position = origin.x * panes + Double(x) * paneXStep + Double(y) * paneYStep
                        let local = position - floor(position)
                        let t = (0...1).clamping((local - 0.60) / 0.40)
                        let offset = -0.22 * t * t / panes * framing.scale
                        dx = offset * cosAngle
                        dy = offset * sinAngle
                        dispersionX = abs(offset) * 0.16 * cosAngle
                        dispersionY = abs(offset) * 0.16 * sinAngle
                        highlight = exp(-local * 28) * 0.38
                        shade = exp(-(1 - local) * 18) * 0.24
                    }
                    let output = (y * width + x) * 4
                    for channel in 0..<3 {
                        let chromatic = Double(1 - channel)
                        let sx = (0...Double(width - 1)).clamping(Double(x) + (dx + chromatic * dispersionX) * Double(width) / crop.width)
                        let sy = (0...Double(height - 1)).clamping(Double(y) + (dy + chromatic * dispersionY) * Double(height) / crop.height)
                        let y0 = Int(sy), y1 = min(height - 1, y0 + 1), fy = sy - Double(y0)
                        let x0 = Int(sx), x1 = min(width - 1, x0 + 1), fx = sx - Double(x0)
                        let a = Double(source[(y0 * width + x0) * 4 + channel])
                        let b = Double(source[(y0 * width + x1) * 4 + channel])
                        let c = Double(source[(y1 * width + x0) * 4 + channel])
                        let d = Double(source[(y1 * width + x1) * 4 + channel])
                        let color = ((a + (b - a) * fx) * (1 - fy) + (c + (d - c) * fx) * fy) * (1 - shade)
                        out[output + channel] = UInt8(clamping: Int((color + (255 - color) * highlight).rounded()))
                    }
                    out[output + 3] = 255
                }
            }
        }
        guard let provider = CGDataProvider(data: destination as CFData),
              let result = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                                   bytesPerRow: rowBytes, space: space,
                                   bitmapInfo: [.byteOrder32Big, CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue)],
                                   provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else {
            throw RenderError.imageCreationFailed
        }
        return result
    }

    static func adjusted(_ color: GradientColor, saturation: Double) -> SIMD3<Double> {
        let value = SIMD3(color.red, color.green, color.blue)
        let luminance = color.red * 0.2126 + color.green * 0.7152 + color.blue * 0.0722
        let grey = SIMD3<Double>(repeating: luminance)
        let delta = value - grey
        let amount = (-1...1).clamping(saturation / 100)
        var scale = 1 + amount
        let chroma = max(abs(delta.x), max(abs(delta.y), abs(delta.z)))
        if amount > 0 && chroma > 0.000001 {
            var maximum = Double.infinity
            for channel in 0..<3 {
                if delta[channel] > 0 { maximum = min(maximum, (1 - luminance) / delta[channel]) }
                else if delta[channel] < 0 { maximum = min(maximum, -luminance / delta[channel]) }
            }
            if maximum.isFinite { scale = 1 + (maximum - 1) * amount }
        } else if amount > 0 {
            // Floating-point noise in a neutral color must not be amplified to full saturation.
            scale = 1
        }
        let saturated = grey + delta * scale
        return saturated
    }

    private static func projection(for geometry: GradientGeometry, width: Double, height: Double)
        -> (Double, Double) -> Double {
        switch geometry {
        case let .linear(start, end):
            let startX = start.x * width
            let startY = start.y * height
            let dx = end.x * width - startX
            let dy = end.y * height - startY
            let minimum = min(0, dx * width) + min(0, dy * height)
            let extent = max(abs(dx * width) + abs(dy * height), Double.leastNormalMagnitude)
            return { x, y in (x * dx + y * dy - minimum) / extent }
        case let .radial(center, radius):
            let centerX = center.x * width
            let centerY = center.y * height
            let pixelRadius = radius * hypot(width, height)
            return { x, y in
                let dx = x - centerX
                let dy = y - centerY
                return (dx * dx + dy * dy).squareRoot() / pixelRadius
            }
        case let .angular(center, startAngle, sweep):
            let centerX = center.x * width
            let centerY = center.y * height
            let sweep = GradientGeometry.editableSweepRange.clamping(sweep)
            let focus = min(width, height) * 0.001
            let focusSquared = focus * focus
            return { x, y in
                let dx = x - centerX
                let dy = y - centerY
                let turns = atan2(dy, dx) / (2 * .pi) - startAngle
                let angle = turns - floor(turns)
                // Trace the same ramp in both directions so the return reaches every color.
                let progress = angle <= sweep ? angle / sweep : (1 - angle) / (1 - sweep)
                let distanceSquared = dx * dx + dy * dy
                // Ease into the middle of the palette at the pivot, where direction is undefined.
                let weight = distanceSquared / (distanceSquared + focusSquared)
                return 0.5 + (progress - 0.5) * weight
            }
        }
    }

    /// Rotate and gently vary a full spectrum per seed, without depending on the editable palette.
    static func hypernovaStops(seed: UInt64) -> [GradientStop] {
        var random = SeededRandom(state: seed ^ 0xD6E8FEB86659FD93)
        let rotation = random.value(in: 0...1)
        return (0...10).map { index in
            let hue = (rotation + Double(index) / 10 + random.value(in: -0.025...0.025)).truncatingRemainder(dividingBy: 1)
            let h = (hue < 0 ? hue + 1 : hue) * 6
            let saturation = random.value(in: 0.78...1)
            let brightness = random.value(in: 0.72...1)
            let chroma = brightness * saturation
            let secondary = chroma * (1 - abs(h.truncatingRemainder(dividingBy: 2) - 1))
            let base = brightness - chroma
            let rgb: (Double, Double, Double)
            switch Int(h) {
            case 0: rgb = (chroma, secondary, 0)
            case 1: rgb = (secondary, chroma, 0)
            case 2: rgb = (0, chroma, secondary)
            case 3: rgb = (0, secondary, chroma)
            case 4: rgb = (secondary, 0, chroma)
            default: rgb = (chroma, 0, secondary)
            }
            return GradientStop(id: index, color: GradientColor(red: rgb.0 + base, green: rgb.1 + base, blue: rgb.2 + base),
                                position: Double(index) / 10)
        }
    }

    private static func quantize(_ value: Double, offset: Double) -> UInt8 {
        UInt8(clamping: Int(value * 255 + offset))
    }

    // Deterministic noise spreads rounding error without a tiled pattern.
    private static func noise(x: Int, row: UInt64) -> Double {
        var hash = row ^ (UInt64(x) &* 0x9E3779B97F4A7C15)
        hash = (hash ^ (hash >> 30)) &* 0xBF58476D1CE4E5B9
        hash = (hash ^ (hash >> 27)) &* 0x94D049BB133111EB
        return (Double(hash >> 56) + 0.5) / 256
    }
}
