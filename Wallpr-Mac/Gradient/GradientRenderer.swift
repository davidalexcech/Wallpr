import CoreGraphics
import CoreImage
import Foundation

enum GradientRenderer {
    private static let blurContext = CIContext(options: [.useSoftwareRenderer: true, .cacheIntermediates: false])
    enum RenderError: Error {
        case invalidSize
        case imageCreationFailed
    }

    /// Rasterizes the viewport's center crop at the requested pixel resolution.
    /// Keep the viewport fixed when rendering a smaller preview of the same output.
    static func image(for wallpaper: GradientWallpaper, width: Int, height: Int,
                      framing: ArtworkTransform = ArtworkTransform(),
                      adjustments: WallpaperAdjustments = WallpaperAdjustments(),
                      viewport: WallpaperSize? = nil, generatorID: String = GradientGenerator.id,
                      warp: ArtworkWarp = ArtworkWarp(), extraWarps: [ArtworkWarp] = [],
                      waveStyle: WaveStyle = .flowing, contourStyle: ContourStyle = .flowing) throws -> CGImage {
        let viewport = viewport ?? WallpaperSize(width: width, height: height)
        let (rowBytes, rowOverflow) = width.multipliedReportingOverflow(by: 4)
        let (byteCount, imageOverflow) = rowBytes.multipliedReportingOverflow(by: height)
        guard width > 0, height > 0, viewport.isValid, !rowOverflow, !imageOverflow else {
            throw RenderError.invalidSize
        }

        let grain = adjustments.grain * 0.28
        let gradient = GradientRamp(stops: wallpaper.stops, smoothEnds: generatorID == GradientGenerator.id && wallpaper.geometry.shape == .angular)
        let ramp = (0...4096).map { sample in
            let color = gradient.color(at: Double(sample) / 4096)
            let toned = adjustments.tone.map { tonalColor(color, tone: $0) } ?? color
            return adjusted(toned, brightness: adjustments.tone == nil ? adjustments.brightness : 0,
                            saturation: adjustments.saturation)
        }
        let last = Double(ramp.count - 1)
        let canvasWidth = Double(WallpaperCanvas.size.width)
        let canvasHeight = Double(WallpaperCanvas.size.height)
        let crop = viewport.canvasCrop
        let left = crop.minX * canvasWidth
        let top = crop.minY * canvasHeight
        let stepX = crop.width * canvasWidth / Double(width)
        let stepY = crop.height * canvasHeight / Double(height)
        let project = projection(for: wallpaper.geometry, width: canvasWidth, height: canvasHeight)
        let mapping = framing.mapping(aspect: WallpaperCanvas.aspect)
        let basePosition: (Double, Double) -> Double = { x, y in
            let point = mapping.artworkPoint(GradientPoint(x: x / canvasWidth, y: y / canvasHeight))
            if generatorID == GradientGenerator.id {
                return project(point.x * canvasWidth, point.y * canvasHeight)
            }
            // Non-gradient generators use their own seeded pattern, not the saved gradient geometry.
            return point.y
        }
        let phase = Double(wallpaper.seed % 10_000) / 10_000 * 2 * Double.pi
        let isWaves = generatorID == WallpaperGeneration.wavesID
        let isContours = generatorID == WallpaperGeneration.contoursID
        let isAurora = generatorID == WallpaperGeneration.auroraID
        let isOrbits = generatorID == WallpaperGeneration.orbitsID
        let isPrisms = generatorID == WallpaperGeneration.prismsID
        let isLiquidInk = generatorID == WallpaperGeneration.liquidInkID
        let isCaustics = generatorID == WallpaperGeneration.causticsID
        let isLiquidMetal = generatorID == WallpaperGeneration.liquidMetalID
        let isDichroicFilm = generatorID == WallpaperGeneration.dichroicFilmID
        let isLayeredPaper = generatorID == WallpaperGeneration.layeredPaperID
        let isMagneticFields = generatorID == WallpaperGeneration.magneticFieldsID
        let isGlassArcs = generatorID == WallpaperGeneration.glassArcsID
        let isPlanets = generatorID == WallpaperGeneration.planetsID
        let isStarfield = generatorID == WallpaperGeneration.starfieldID
        let isEarth = generatorID == WallpaperGeneration.earthID
        let isSpace = isPlanets || isStarfield || isEarth
        let complexity = adjustments.complexity / 100
        let symmetry = adjustments.symmetry / 100
        let prismOffset = 0.12 * sin(phase)
        let causticsFrequency = 5 + 7 * complexity
        let causticsDistortion = 1.4 * (1 - 0.7 * symmetry)
        let bends = ([warp] + extraWarps).filter { $0.dx != 0 || $0.dy != 0 }
        let coordinates = (0..<width).map { left + (Double($0) + 0.5) * stepX }
        // Wave offsets depend on only one axis each, so avoid trigonometry per pixel.
        let waveY: [Double] = isWaves ? (0..<width).map { x -> Double in
            let angle = coordinates[x] / canvasWidth * 2 * .pi + phase * 0.7
            return canvasHeight * ((0.06 + complexity * 0.06) * sin(angle) +
                                   complexity * 0.022 * sin(angle * 2 - phase))
        } : []
        var pixels = Data(count: byteCount)
        try pixels.withUnsafeMutableBytes { rawBuffer in
            let buffer = rawBuffer.bindMemory(to: UInt8.self)
            for y in 0..<height {
                try Task.checkCancellation()
                let centerY = top + (Double(y) + 0.5) * stepY
                let angleY = centerY / canvasHeight * 2 * .pi + phase
                let waveX = isWaves ? canvasWidth * ((0.12 + complexity * 0.12) * sin(angleY) +
                    complexity * 0.035 * sin(angleY * 2 + phase)) : 0
                let noiseRow = wallpaper.seed ^ (UInt64(y) &* 0xBF58476D1CE4E5B9)
                var offset = y * rowBytes

                for x in 0..<width {
                    let centerX = coordinates[x]
                    var px = centerX + waveX * (1 - 0.65 * symmetry)
                    var py = centerY + (isWaves ? waveY[x] * (1 - 0.65 * symmetry) : 0)
                    for bend in bends {
                        let dx = (centerX / canvasWidth - bend.center.x) * WallpaperCanvas.aspect
                        let dy = centerY / canvasHeight - bend.center.y
                        let influence = exp(-(dx * dx + dy * dy) / 0.045)
                        px -= bend.dx * canvasWidth * influence
                        py -= bend.dy * canvasHeight * influence
                    }
                    var value = basePosition(px, py)
                    var highlight = 0.0
                    var shadow = 0.0
                    var spaceLight = 0.0
                    if isContours {
                        // Broad, irregular peaks and basins form a continuous elevation field.
                        let point = mapping.artworkPoint(GradientPoint(x: px / canvasWidth, y: py / canvasHeight))
                        let x = point.x - 0.5
                        let y = point.y - 0.5
                        let warpedX = x + 0.06 * sin(y * 6 + phase)
                        let warpedY = y + 0.05 * sin(x * 7 - phase * 0.7)
                        let hillX = warpedX + 0.20 + 0.08 * sin(phase)
                        let hillY = warpedY + 0.10 + 0.06 * cos(phase)
                        let valleyX = warpedX - 0.23 + 0.06 * cos(phase)
                        let valleyY = warpedY - 0.18 + 0.07 * sin(phase)
                        let peak = exp(-(hillX * hillX * 9 + hillY * hillY * 13))
                        let basin = exp(-(valleyX * valleyX * 12 + valleyY * valleyY * 8))
                        let foldX = warpedX * 8 + phase
                        let foldY = warpedY * 7 - phase * 0.4
                        let folds = sin(foldX) * cos(foldY)
                        let detailX = warpedX * 17 + warpedY * 5 + phase
                        let detailY = warpedY * 13 - warpedX * 4
                        let detail = sin(detailX) * cos(detailY) * complexity
                        let naturalElevation = 0.48 + 0.34 * peak - 0.28 * basin + 0.09 * folds + 0.035 * detail
                        // Blend the whole terrain into a centered radial field; do not reflect a half-map.
                        let radius = hypot(x, y)
                        let radialPhase = radius * 6 + phase * 0.3
                        let radialDetail = radius * 13 + phase
                        let radialElevation = 0.50 + 0.30 * cos(radialPhase) + 0.05 * complexity * cos(radialDetail)
                        let elevation = (0...1).clamping(naturalElevation * (1 - symmetry) + radialElevation * symmetry)
                        let frequency = 10 + 14 * complexity
                        let levels = elevation * frequency
                        let distance = abs((levels - floor(levels)) - 0.5)
                        // Estimate the local slope so contours stay thin on flat terrain too.
                        let naturalDX = -6.12 * hillX * peak + 6.72 * valleyX * basin + 0.72 * cos(foldX) * cos(foldY) +
                            0.035 * complexity * (17 * cos(detailX) * cos(detailY) + 4 * sin(detailX) * sin(detailY))
                        let naturalDY = -8.84 * hillY * peak + 4.48 * valleyY * basin - 0.63 * sin(foldX) * sin(foldY) +
                            0.035 * complexity * (5 * cos(detailX) * cos(detailY) - 13 * sin(detailX) * sin(detailY))
                        let radialSlope = -1.8 * sin(radialPhase) - 0.65 * complexity * sin(radialDetail)
                        let dx = naturalDX * (1 - symmetry) + radialSlope * x / max(radius, 0.000001) * symmetry
                        let dy = naturalDY * (1 - symmetry) + radialSlope * y / max(radius, 0.000001) * symmetry
                        let footprint = max(0.00001, hypot(dx * stepX / canvasWidth, dy * stepY / canvasHeight) * frequency)
                        let lineWidth = hypot(dx, dy) * frequency * 0.0013
                        let line = (0...1).clamping((lineWidth + 0.5 * footprint - distance) / footprint)
                        let indexLine = Int(floor(levels)) % 5 == 0
                        switch contourStyle {
                        case .flowing:
                            value = elevation
                        case .layered:
                            let count = wallpaper.stops.count
                            let band = contourBandIndex(level: levels, count: count)
                            value = wallpaper.stops[band].position
                        case .legacyLayered:
                            let count = wallpaper.stops.count
                            let band = min(count - 1, Int(elevation * Double(count)))
                            value = wallpaper.stops[band].position
                        }
                        shadow = line * (indexLine ? 0.48 : 0.28)
                    } else if isWaves {
                        // Broad, overlapping ribbons extend beyond the canvas instead of ending at its edges.
                        let point = mapping.artworkPoint(GradientPoint(x: px / canvasWidth, y: py / canvasHeight))
                        let angle = point.x * 2 * .pi + phase * 0.7
                        let curve = (0.06 + complexity * 0.06) * sin(angle) +
                            complexity * 0.022 * sin(angle * 2 - phase)
                        let flow = point.y + curve * 2.8 + 0.12 * value +
                            0.055 * sin(point.y * 2 * .pi + phase)
                        let turn = flow * (1.3 + complexity * 0.8) + phase / (2 * .pi)
                        let ridge = sin(turn * 2 * .pi)
                        value = 0.5 + 0.5 * ridge
                        switch waveStyle {
                        case .flowing:
                            let edge = max(0, 1 - abs(ridge) * 7)
                            highlight = edge * edge * 0.13
                        case .soft:
                            break
                        case .layered:
                            // Each band uses a complete editable color stop, including additional stops.
                            let band = Int(floor(turn * Double(wallpaper.stops.count)))
                            let count = wallpaper.stops.count
                            let index = ((band % count) + count) % count
                            value = wallpaper.stops[index].position
                        }
                    } else if isAurora {
                        let point = mapping.artworkPoint(GradientPoint(x: px / canvasWidth, y: py / canvasHeight))
                        let x = point.x - 0.5
                        let y = point.y - 0.5
                        let sweep = y + 0.2 * sin(x * 3.5 + phase) * (1 - 0.75 * symmetry)
                        let folds = sin(x * (5 + complexity * 8) + phase + sweep * 5)
                        let curtain = exp(-abs(sweep + folds * 0.035 * complexity) * (3.5 + complexity * 2))
                        value = 0.5 + (value - 0.5) * 0.45 + curtain * (0.32 + 0.15 * folds * complexity)
                        highlight = curtain * (0.07 + 0.10 * complexity * max(0, folds))
                    } else if isOrbits {
                        let point = mapping.artworkPoint(GradientPoint(x: px / canvasWidth, y: py / canvasHeight))
                        let x = (point.x - 0.5) * WallpaperCanvas.aspect
                        let y = (point.y - 0.5) * (1.45 - 0.45 * symmetry)
                        let radius = hypot(x, y)
                        let rings = cos((radius * (4 + 8 * complexity) + 0.12 * value) * 2 * .pi + phase)
                        let rim = pow(max(0, rings), 8)
                        value = 0.5 + 0.25 * sin(radius * 4 + phase) + 0.22 * value + 0.16 * rings
                        highlight = rim * (0.10 + 0.10 * complexity)
                    } else if isPrisms {
                        let point = mapping.artworkPoint(GradientPoint(x: px / canvasWidth, y: py / canvasHeight))
                        let x = (point.x - 0.5) * WallpaperCanvas.aspect
                        let y = point.y - 0.5
                        let ridge = abs(y + x * (0.45 * (1 - symmetry)) + prismOffset)
                        let facets = abs(x) * 0.35 + ridge * (1.3 + 0.7 * complexity)
                        let reflections = sin(facets * (8 + 12 * complexity) + phase)
                        value = 0.25 + value * 0.45 + facets * 0.55 + reflections * 0.08 * complexity
                        highlight = exp(-ridge * (25 + 25 * complexity)) * 0.18
                    } else if isLiquidInk {
                        let point = mapping.artworkPoint(GradientPoint(x: px / canvasWidth, y: py / canvasHeight))
                        let x = (point.x - 0.5) * WallpaperCanvas.aspect
                        let y = point.y - 0.5
                        let radius = hypot(x, y)
                        let swirl = (0.5 + complexity * 2.2) * exp(-radius * 1.8) * (1 - 0.7 * symmetry)
                        let flow = x * cos(swirl) - y * sin(swirl) +
                            0.12 * sin(y * (6 + complexity * 8) + phase)
                        value = 0.5 + 0.45 * sin(flow * (4 + 5 * complexity) + phase + value)
                        highlight = 0.05 * complexity * max(0, sin(flow * 18 + phase))
                    } else if isCaustics {
                        let point = mapping.artworkPoint(GradientPoint(x: px / canvasWidth, y: py / canvasHeight))
                        let x = (point.x - 0.5) * WallpaperCanvas.aspect
                        let y = point.y - 0.5
                        let a = sin(x * causticsFrequency + causticsDistortion * sin(y * 4 + phase) + phase)
                        let b = sin(y * causticsFrequency - causticsDistortion * sin(x * 4 - phase) - phase)
                        let interference = (a + b) * 0.5
                        let glint = pow(max(0, 1 - abs(interference) * (3 + 5 * complexity)), 2)
                        value = 0.5 + value * 0.25 + interference * 0.25
                        highlight = glint * (0.12 + 0.14 * complexity)
                    } else if isLiquidMetal {
                        let point = mapping.artworkPoint(GradientPoint(x: px / canvasWidth, y: py / canvasHeight))
                        let x = (point.x - 0.5) * WallpaperCanvas.aspect
                        let y = point.y - 0.5
                        let warp = sin(y * 5 + phase) * (0.18 + complexity * 0.12) * (1 - 0.7 * symmetry)
                        let reflection = sin((x + warp) * (8 + complexity * 8) + value * 2 + phase)
                        let secondary = sin(y * 9 - x * 4 + phase) * complexity * 0.12
                        value = 0.5 + 0.38 * reflection + secondary
                        let glare = max(0, reflection)
                        highlight = glare * glare * glare * (0.18 + complexity * 0.1)
                    } else if isDichroicFilm {
                        let point = mapping.artworkPoint(GradientPoint(x: px / canvasWidth, y: py / canvasHeight))
                        let x = (point.x - 0.5) * WallpaperCanvas.aspect
                        let y = point.y - 0.5
                        let curve = y + 0.3 * sin(x * 3 + phase) * (1 - 0.7 * symmetry)
                        let bands = sin(curve * (8 + 12 * complexity) + 2 * value + phase)
                        let sheen = max(0, 1 - abs(curve) * 2)
                        value = 0.5 + 0.32 * bands + 0.16 * (value - 0.5)
                        highlight = sheen * (0.08 + 0.1 * complexity * max(0, bands))
                    } else if isLayeredPaper {
                        let point = mapping.artworkPoint(GradientPoint(x: px / canvasWidth, y: py / canvasHeight))
                        let x = (point.x - 0.5) * WallpaperCanvas.aspect
                        let y = point.y - 0.5
                        // Each quantized band is a sheet, with a narrow shadow below its cut edge.
                        let curve = y + (1 - 0.75 * symmetry) * (0.12 * sin(x * 3 + phase) +
                            0.04 * complexity * sin(x * 7 - phase))
                        let layers = curve * (4 + 5 * complexity) + phase / (2 * .pi)
                        let edge = layers - floor(layers)
                        value = 0.18 + 0.14 * floor(layers) + 0.18 * value
                        shadow = 0.20 * exp(-edge * 16)
                        highlight = 0.045 * exp(-edge * 35)
                    } else if isMagneticFields {
                        let point = mapping.artworkPoint(GradientPoint(x: px / canvasWidth, y: py / canvasHeight))
                        let x = (point.x - 0.5) * WallpaperCanvas.aspect
                        let y = point.y - 0.5
                        // Difference of angles around two poles traces continuous dipole field lines.
                        let skew = (1 - symmetry) * 0.18 * sin(phase)
                        let angle = atan2(y - skew, x + 0.3) - atan2(y + skew, x - 0.3)
                        let lines = cos(angle * (4 + (8 * complexity).rounded()))
                        let filament = pow(max(0, lines), 12)
                        value = 0.22 + 0.42 * value + 0.18 * lines
                        highlight = filament * 0.24
                    } else if isGlassArcs {
                        let point = mapping.artworkPoint(GradientPoint(x: px / canvasWidth, y: py / canvasHeight))
                        let x = (point.x - 0.5) * WallpaperCanvas.aspect
                        let y = point.y - 0.5
                        var glass = 0.0
                        var rim = 0.0
                        for index in 0..<4 {
                            let i = Double(index)
                            let cx = (i - 1.5) * 0.22 * (1 - 0.6 * symmetry) + 0.1 * sin(phase + i)
                            let cy = (i - 1.5) * 0.09
                            let radius = hypot((x - cx) * (1.0 + i * 0.12), (y - cy) * 1.5)
                            let edge = abs(radius - (0.27 + i * 0.055))
                            let strength = index < 2 ? 1.0 : complexity
                            glass += strength * max(0, 1 - edge * 6) * 0.12
                            rim += strength * exp(-edge * 65) * 0.1
                        }
                        value = 0.2 + 0.55 * value + glass
                        highlight = min(0.7, rim)
                    } else if isSpace {
                        let point = mapping.artworkPoint(GradientPoint(x: px / canvasWidth, y: py / canvasHeight))
                        let x = (point.x - 0.5) * WallpaperCanvas.aspect
                        let y = point.y - 0.5
                        let band = y + (1 - symmetry) * (0.22 * x + 0.08 * sin(x * 4 + phase))
                        let nebula = exp(-band * band * 18) * (0.12 + 0.10 * complexity)
                        value = 0.2 + 0.35 * value + nebula
                        shadow = 0.76 - nebula
                        spaceLight = starLight(x: x, y: y, seed: wallpaper.seed, complexity: complexity)
                        if isPlanets || isEarth {
                            let cx = isEarth ? 0.0 : 0.12 * sin(phase)
                            let cy = isEarth ? 0.0 : 0.05 * cos(phase)
                            let radius = isEarth ? 0.32 : 0.25
                            let dx = (x - cx) / radius
                            let dy = (y - cy) / radius
                            let distance = hypot(dx, dy)
                            if distance < 1 {
                                let z = sqrt(max(0, 1 - distance * distance))
                                let illumination = max(0.12, min(1, 0.35 + 0.65 * (z * 0.8 - dx * 0.5 - dy * 0.3)))
                                if isEarth {
                                    // Procedural land and clouds avoid dependence on external texture assets.
                                    let longitude = atan2(dx, max(0.001, z)) + phase
                                    let latitude = asin((-1...1).clamping(dy))
                                    let terrain = sin(longitude * 3 + sin(latitude * 5)) +
                                        0.55 * sin(longitude * 7 - latitude * 8) + 0.3 * cos(longitude * 13 + latitude * 11)
                                    let land = terrain > 0.42 ? 1.0 : 0.0
                                    let clouds = max(0, sin(longitude * 12 + sin(latitude * 9) * 2 + phase) - 0.72)
                                    value = 0.18 + 0.48 * land + 0.18 * abs(latitude) / (.pi / 2)
                                    shadow = 1 - illumination * (0.68 + 0.22 * z)
                                    spaceLight = clouds * illumination * 0.5
                                } else {
                                    let bands = sin(dy * (15 + 10 * complexity) + 2 * sin(dx * 5 + phase))
                                    value = 0.35 + 0.24 * bands + 0.18 * value
                                    shadow = 1 - illumination * 0.85
                                    spaceLight = 0
                                }
                            } else if isEarth {
                                spaceLight += exp(-abs(distance - 1) * 28) * 0.22
                            } else {
                                let ring = abs((y - cy) / radius + 0.18 * dx)
                                if abs(dx) < 1.65 && ring < 0.10 && (distance >= 1 || dy > 0) {
                                    spaceLight += (1 - ring / 0.10) * 0.25
                                }
                            }
                        }
                        if isPlanets {
                            // Extra bodies are fixed by seed, so changing detail never moves them.
                            let count = 1 + Int(wallpaper.seed % 3)
                            if count > 1 {
                                for index in 1..<count {
                                    let i = Double(index)
                                    let moonX = -0.46 + 0.26 * (i - 1) + 0.08 * sin(phase + i)
                                    let moonY = -0.25 + 0.43 * (i - 1)
                                    let moonRadius = 0.075 + 0.015 * i
                                    let mx = (x - moonX) / moonRadius
                                    let my = (y - moonY) / moonRadius
                                    let distance = hypot(mx, my)
                                    if distance < 1 {
                                        let z = sqrt(max(0, 1 - distance * distance))
                                        value = 0.35 + 0.18 * sin(my * 12 + phase + i) + 0.12 * value
                                        shadow = 1 - max(0.1, min(0.9, 0.25 + 0.6 * z - 0.3 * mx))
                                        spaceLight = 0
                                    }
                                }
                            }
                        }
                    }
                    if !isWaves && !isContours && !isAurora && !isOrbits && !isPrisms && !isLiquidInk && !isCaustics && !isLiquidMetal && !isDichroicFilm && !isLayeredPaper && !isMagneticFields && !isGlassArcs && !isSpace {
                        if generatorID == GradientGenerator.id && (0...1).contains(value) {
                            // Detail adjusts contrast smoothly without creating additional bands.
                            value += complexity * 0.12 * value * (1 - value) * (2 * value - 1)
                        }
                        let centered = 1 - abs(2 * (0...1).clamping(value) - 1)
                        value = value * (1 - symmetry) + centered * symmetry
                    }
                    // Gradients extend their end colors; patterned generators continue by reflection.
                    let repeated = value - floor(value / 2) * 2
                    let position = generatorID == GradientGenerator.id ? (0...1).clamping(value) :
                        (repeated <= 1 ? repeated : 2 - repeated)
                    let sample = position * last
                    let index = Int(sample)
                    let fraction = sample - Double(index)
                    let base = ramp[index] + (ramp[min(index + 1, ramp.count - 1)] - ramp[index]) * fraction
                    let shaded = base * (1 - shadow)
                    let color = shaded + (SIMD3(repeating: 1) - shaded) * min(1, highlight + spaceLight)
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

        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let provider = CGDataProvider(data: pixels as CFData),
              let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                                  bytesPerRow: rowBytes, space: space,
                                  bitmapInfo: [.byteOrder32Big, CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue)],
                                  provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else {
            throw RenderError.imageCreationFailed
        }
        guard adjustments.blur > 0 else { return image }
        try Task.checkCancellation()
        let radius = adjustments.blur / 100 * min(Double(width) / crop.width, Double(height) / crop.height) * 0.025
        let bounds = CGRect(x: 0, y: 0, width: width, height: height)
        let input = CIImage(cgImage: image).clampedToExtent()
        let blurred = input.applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: radius]).cropped(to: bounds)
        guard let output = blurContext.createCGImage(blurred, from: bounds, format: .RGBA8, colorSpace: space) else {
            throw RenderError.imageCreationFailed
        }
        try Task.checkCancellation()
        guard grain > 0 else { return output }
        var finalPixels = Data(count: byteCount)
        try finalPixels.withUnsafeMutableBytes { rawBuffer in
            guard let context = CGContext(data: rawBuffer.baseAddress, width: width, height: height,
                                          bitsPerComponent: 8, bytesPerRow: rowBytes, space: space,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue |
                                            CGBitmapInfo.byteOrder32Big.rawValue) else { throw RenderError.imageCreationFailed }
            context.draw(output, in: bounds)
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
        return finalImage
    }

    // Contour lines lie at half-integer levels; change colors at those same lines.
    static func contourBandIndex(level: Double, count: Int) -> Int {
        let band = Int(floor(level + 0.5))
        return ((band % count) + count) % count
    }

    // Stable artwork-space cells keep the star catalogue fixed across preview and export sizes.
    static func starLight(x: Double, y: Double, seed: UInt64, complexity: Double) -> Double {
        let scale = 65.0
        let sx = x * scale
        let sy = y * scale
        let ix = Int64(floor(sx))
        let iy = Int64(floor(sy))
        var hash = UInt64(bitPattern: ix) &* 0x9E3779B97F4A7C15 ^ UInt64(bitPattern: iy) &* 0xBF58476D1CE4E5B9 ^ seed
        hash = (hash ^ (hash >> 30)) &* 0xBF58476D1CE4E5B9
        hash = (hash ^ (hash >> 27)) &* 0x94D049BB133111EB
        hash ^= hash >> 31
        let selection = Double(hash & 0xFFFF) / 65535
        guard selection < 0.025 + 0.22 * complexity else { return 0 }
        let fx = Double((hash >> 16) & 255) / 255
        let fy = Double((hash >> 24) & 255) / 255
        let distance = hypot(sx - floor(sx) - fx, sy - floor(sy) - fy)
        let brightness = 0.35 + 0.65 * Double((hash >> 32) & 255) / 255
        return brightness * max(0, 1 - distance * 5)
    }

    private static func tonalColor(_ color: GradientColor, tone: WallpaperTone) -> GradientColor {
        let value = SIMD3(color.red, color.green, color.blue)
        let luma = color.red * 0.2126 + color.green * 0.7152 + color.blue * 0.0722
        let target = tone == .dark ? 0.04 + 0.50 * luma : 0.42 + 0.54 * luma
        let result: SIMD3<Double>
        if target < luma { result = value * (target / max(luma, 0.000001)) }
        else { result = value + (SIMD3(repeating: 1) - value) * ((target - luma) / max(1 - luma, 0.000001)) }
        return GradientColor(red: result.x, green: result.y, blue: result.z)
    }

    // Saturation moves toward grey or the furthest in-gamut color on the same luminance ray.
    // Brightness blends toward black or white, avoiding channel clipping and giving useful endpoints.
    static func adjusted(_ color: GradientColor, brightness: Double, saturation: Double) -> SIMD3<Double> {
        let value = SIMD3(color.red, color.green, color.blue)
        let luminance = color.red * 0.2126 + color.green * 0.7152 + color.blue * 0.0722
        let grey = SIMD3<Double>(repeating: luminance)
        let delta = value - grey
        let amount = (-1...1).clamping(saturation / 100)
        var scale = 1 + amount
        if amount > 0 {
            var maximum = Double.infinity
            for channel in 0..<3 {
                if delta[channel] > 0 { maximum = min(maximum, (1 - luminance) / delta[channel]) }
                else if delta[channel] < 0 { maximum = min(maximum, -luminance / delta[channel]) }
            }
            if maximum.isFinite { scale = 1 + (maximum - 1) * amount }
        }
        let saturated = grey + delta * scale
        let light = (-1...1).clamping(brightness / 100)
        return light < 0 ? saturated * (1 + light) : saturated + (SIMD3(repeating: 1) - saturated) * light
    }

    private static func projection(for geometry: GradientGeometry, width: Double, height: Double)
        -> (Double, Double) -> Double {
        switch geometry {
        case let .linear(start, end):
            let startX = start.x * width
            let startY = start.y * height
            let dx = end.x * width - startX
            let dy = end.y * height - startY
            let lengthSquared = max(dx * dx + dy * dy, Double.leastNormalMagnitude)
            return { x, y in ((x - startX) * dx + (y - startY) * dy) / lengthSquared }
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
