import CoreGraphics
import Foundation
import ImageIO

/// Samples an equirectangular surface map without involving SwiftUI.
struct PlanetTexture {
    let width: Int
    let height: Int
    let pixels: [UInt8]

    static func load(_ name: String) -> PlanetTexture? {
        let bundleURL = Bundle.main.url(forResource: name, withExtension: "jpg")
        #if WALLPR_TESTING
        let sourceURL = bundleURL ?? URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("Wallpr-Mac/Resources/\(name).jpg")
        #else
        guard let sourceURL = bundleURL else { return nil }
        #endif
        guard let source = CGImageSourceCreateWithURL(sourceURL as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let width = image.width, height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let rendered = pixels.withUnsafeMutableBytes { bytes -> Bool in
            guard let context = CGContext(data: bytes.baseAddress, width: width, height: height,
                                          bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue |
                                            CGBitmapInfo.byteOrder32Big.rawValue) else { return false }
            // Core Graphics stores this draw with the texture's north row first.
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return rendered ? PlanetTexture(width: width, height: height, pixels: pixels) : nil
    }

    func color(longitude: Double, latitude: Double) -> SIMD3<Double> {
        let u = (longitude / (2 * .pi) + 0.5).truncatingRemainder(dividingBy: 1)
        let x = min(width - 1, Int((u < 0 ? u + 1 : u) * Double(width)))
        let y = min(height - 1, max(0, Int((0.5 - latitude / .pi) * Double(height))))
        let offset = (y * width + x) * 4
        return SIMD3(Double(pixels[offset]), Double(pixels[offset + 1]), Double(pixels[offset + 2])) / 255
    }
}

enum SpacePattern {
    private static let earthTexture = PlanetTexture.load("earth-blue-marble")
    private static let mercuryTexture = PlanetTexture.load("mercury")
    private static let venusTexture = PlanetTexture.load("venus_atmosphere")
    private static let marsTexture = PlanetTexture.load("mars")
    private static let jupiterTexture = PlanetTexture.load("jupiter")
    private static let saturnTexture = PlanetTexture.load("saturn")
    private static let uranusTexture = PlanetTexture.load("uranus")
    private static let neptuneTexture = PlanetTexture.load("neptune")

    static func sample(_ input: PatternInput, _ context: PatternContext, isPlanets: Bool, isEarth: Bool) -> PatternSample {
        let x = (input.point.x - 0.5) * WallpaperCanvas.aspect
        let y = input.point.y - 0.5
        let detail = context.complexity
        let band = y + (1 - context.symmetry) * (0.32 * x + 0.07 * sin(x * 5 + context.phase))
        let clouds = 0.5 + 0.5 * sin(x * 17 + context.phase + 2 * sin(y * 13)) * cos(y * 23 - x * 7)
        let dust = 0.5 + 0.5 * sin(x * 29 - y * 17 + context.phase) * sin(y * 31 + x * 9)
        let milkyWay = exp(-band * band * 30) * (0.24 + 0.42 * clouds) * (0.70 + 0.30 * dust)
        let star = starLight(x: x, y: y, seed: context.wallpaper.seed, complexity: detail)
        let rich = !isPlanets && !isEarth
        var color = SIMD3(0.008, 0.012, 0.035) + SIMD3(0.30, 0.28, 0.48) * (rich ? 0 : milkyWay) + SIMD3(repeating: star * 0.8)
        if rich {
            let spread = 1 - context.symmetry * 0.75
            let cx = 0.18 * sin(context.phase) * spread, cy = 0.15 * cos(context.phase * 0.7) * spread
            let dx = x - cx, dy = y - cy
            let firstCloud = exp(-(dx * dx * 6 + dy * dy * 11))
            let secondCloud = exp(-((x + cx + 0.27) * (x + cx + 0.27) * 14 + (y + cy - 0.23) * (y + cy - 0.23) * 16))
            let envelope = min(1, firstCloud + 0.65 * secondCloud)
            let cloud = 0.5 + 0.5 * sin(x * 13 + sin(y * 17 + context.phase) * 2) * cos(y * 19 - x * 7)
            let wisps = 0.5 + 0.5 * sin(x * 27 - y * 21 + sin(x * 9 + y * 12)) * cos(y * 35 + x * 11)
            let dustLane = pow(0.5 + 0.5 * sin(x * 7 + sin(y * 10 + context.phase) * 2.4) * cos(y * 9 - x * 5), 3)
            let tint = 0.5 + 0.5 * sin(x * 4 - y * 9 + context.phase)
            let glow = envelope * (0.18 + 0.52 * cloud + 0.20 * wisps) * (1 - 0.72 * dustLane)
            let warm: SIMD3<Double>
            let cool: SIMD3<Double>
            switch context.wallpaper.seed % 3 {
            case 0: warm = SIMD3(0.48, 0.08, 0.26); cool = SIMD3(0.035, 0.20, 0.48)
            case 1: warm = SIMD3(0.48, 0.23, 0.10); cool = SIMD3(0.05, 0.24, 0.27)
            default: warm = SIMD3(0.39, 0.14, 0.28); cool = SIMD3(0.10, 0.30, 0.35)
            }
            color += (warm * tint + cool * (1 - tint)) * glow * (context.starfieldStyle == .nebula ? 1.4 : 0.35)
            color += richStar(x: x, y: y, seed: context.wallpaper.seed ^ 0xA785, complexity: detail)
            color += brightStar(x: x, y: y, seed: context.wallpaper.seed)
        }

        if let objects = context.objects {
            for layer in objects where layer.object.kind == .planet || layer.object.kind == .earth {
                let (localX, localY) = layer.local(input.point)
                let dx = localX / layer.object.radius, dy = localY / layer.object.radius
                let distanceSquared = dx * dx + dy * dy
                let model = layer.object.kind == .earth ? PlanetModel.earth : layer.object.planetModel
                if distanceSquared < 1 {
                    let z = sqrt(max(0, 1 - distanceSquared))
                    let longitude = atan2(dx, max(0.00001, z)) +
                        layer.object.surfaceRotation * .pi / 180
                    let latitude = asin((-1...1).clamping(-dy))
                    let surface = planetColor(model, longitude: longitude, latitude: latitude, complexity: detail)
                    let incidence = max(0, min(1, z * 0.86 - dx * 0.42 - dy * 0.22))
                    let light = 0.11 + 0.89 * pow(incidence, 0.85)
                    color = surface * light
                    let atmosphere: SIMD3<Double> = model == .earth ? SIMD3(0.08, 0.38, 0.90) :
                        model == .venus ? SIMD3(0.55, 0.34, 0.12) :
                        model == .neptune || model == .uranus ? SIMD3(0.10, 0.35, 0.55) :
                        model == .jupiter || model == .saturn ? SIMD3(0.28, 0.22, 0.14) : .zero
                    color += atmosphere * pow(max(0, 1 - z), 3) * (0.08 + 0.16 * incidence)
                } else if model == .earth || model == .venus || model == .neptune || model == .uranus {
                    let atmosphere: SIMD3<Double> = model == .earth ? SIMD3(0.12, 0.40, 0.85) :
                        model == .venus ? SIMD3(0.45, 0.27, 0.10) : SIMD3(0.10, 0.28, 0.52)
                    let haze = exp(-abs(sqrt(distanceSquared) - 1) * 55) * 0.08
                    color += atmosphere * haze
                }
                // Saturn's inclined rings pass behind the planet and in front of its lower half.
                if model == .saturn {
                    let ringY = (dy + dx * 0.22) / 0.28
                    let ringDistance = hypot(dx, ringY)
                    if (1.13...1.8).contains(ringDistance), distanceSquared >= 1 || dy + dx * 0.22 > 0 {
                        let bands = 0.60 + 0.12 * sin(ringDistance * 73) + 0.07 * sin(ringDistance * 151) + 0.035 * sin(ringDistance * 319)
                        let gap = 1 - 0.68 * exp(-pow((ringDistance - 1.53) / 0.018, 2))
                        let edge = min(1, max(0, min((ringDistance - 1.13) * 35, (1.8 - ringDistance) * 35)))
                        let shadow = dx > 0.8 ? 0.48 * exp(-pow((dy + dx * 0.22) / 0.12, 2)) : 0
                        let opacity = 0.66 * edge * gap
                        color = color * (1 - opacity) + SIMD3(0.73, 0.64, 0.50) * bands * (1 - shadow) * opacity
                    }
                }
            }
        }
        return PatternSample(value: 0, color: SIMD3(min(1, color.x), min(1, color.y), min(1, color.z)))
    }

    static func texture(for model: PlanetModel) -> PlanetTexture? {
        switch model {
        case .earth: earthTexture
        case .mercury, .moon: mercuryTexture
        case .venus: venusTexture
        case .mars: marsTexture
        case .jupiter: jupiterTexture
        case .saturn: saturnTexture
        case .uranus: uranusTexture
        case .neptune: neptuneTexture
        }
    }

    private static func planetColor(_ model: PlanetModel, longitude: Double, latitude: Double, complexity: Double) -> SIMD3<Double> {
        let texture = texture(for: model)
        if let texture { return texture.color(longitude: longitude, latitude: latitude) }
        let variation = sin(longitude * 5 + sin(latitude * 8)) * cos(latitude * 9 - longitude * 3)
        let fine = sin(longitude * 19 + latitude * 13) * cos(latitude * 23 - longitude * 11)
        let surface = 0.5 + 0.28 * variation + 0.12 * fine
        switch model {
        case .mercury, .moon: return SIMD3(0.43, 0.41, 0.39) * (0.65 + surface * 0.7)
        case .venus: return SIMD3(0.78, 0.65, 0.43) * (0.75 + 0.20 * sin(latitude * 10 + variation))
        case .mars: return SIMD3(0.69, 0.31, 0.18) * (0.65 + surface * 0.7) + SIMD3(repeating: pow(abs(sin(latitude)), 18) * 0.35)
        case .jupiter, .saturn:
            let bands = 0.5 + 0.5 * sin(latitude * (25 + complexity * 6) + variation * 1.4)
            let base = model == .jupiter ? SIMD3(0.76, 0.61, 0.46) : SIMD3(0.78, 0.70, 0.53)
            return base * (0.65 + 0.35 * bands)
        case .uranus: return SIMD3(0.43, 0.75, 0.79) * (0.86 + 0.08 * variation)
        case .neptune: return SIMD3(0.13, 0.30, 0.72) * (0.8 + 0.18 * variation)
        case .earth: return SIMD3(0.08, 0.20, 0.34)
        }
    }

    private static func brightStar(x: Double, y: Double, seed: UInt64) -> SIMD3<Double> {
        let sx = x * 28, sy = y * 28
        let ix = Int64(floor(sx)), iy = Int64(floor(sy))
        var hash = UInt64(bitPattern: ix) &* 0x9E3779B97F4A7C15 ^ UInt64(bitPattern: iy) &* 0xBF58476D1CE4E5B9 ^ (seed ^ 0xD357)
        hash = (hash ^ (hash >> 30)) &* 0xBF58476D1CE4E5B9
        hash = (hash ^ (hash >> 27)) &* 0x94D049BB133111EB
        hash ^= hash >> 31
        guard Double(hash & 0xFFFF) / 65535 < 0.025 else { return .zero }
        let dx = sx - floor(sx) - (0.15 + 0.70 * Double((hash >> 16) & 255) / 255)
        let dy = sy - floor(sy) - (0.15 + 0.70 * Double((hash >> 24) & 255) / 255)
        let d = hypot(dx, dy)
        let light = max(0, 1 - d / 0.15) * 0.95 + max(0, 1 - d / 0.15) * 0.24
        let warm = Double((hash >> 40) & 255) / 255
        return (SIMD3(0.66, 0.81, 1.0) * (1 - warm) + SIMD3(1.0, 0.78, 0.56) * warm) * light
    }

    private static func richStar(x: Double, y: Double, seed: UInt64, complexity: Double) -> SIMD3<Double> {
        let sx = x * 260.7, sy = y * 260.7
        let ix = Int64(floor(sx)), iy = Int64(floor(sy))
        var hash = UInt64(bitPattern: ix) &* 0x9E3779B97F4A7C15 ^ UInt64(bitPattern: iy) &* 0xBF58476D1CE4E5B9 ^ seed
        hash = (hash ^ (hash >> 30)) &* 0xBF58476D1CE4E5B9
        hash = (hash ^ (hash >> 27)) &* 0x94D049BB133111EB
        hash ^= hash >> 31
        guard Double(hash & 0xFFFF) / 65535 < 0.10 + 0.35 * complexity else { return .zero }
        let fx = 0.15 + 0.70 * Double((hash >> 16) & 255) / 255, fy = 0.15 + 0.70 * Double((hash >> 24) & 255) / 255
        let distance = hypot(sx - floor(sx) - fx, sy - floor(sy) - fy)
        let size = Double((hash >> 40) & 255) / 255
        let brightness = 0.18 + 0.82 * pow(Double((hash >> 32) & 255) / 255, 2)
        let core = max(0, 1 - distance * (12 - 5.34 * size))
        let halo = max(0, 1 - distance / 0.15) * 0.16 * size * size
        let temperature = Double((hash >> 48) & 255) / 255
        let tint = SIMD3(1.0, 0.55, 0.28) * (1 - temperature) + SIMD3(0.48, 0.68, 1.0) * temperature
        return tint * brightness * (core + halo)
    }

    // Stable artwork-space cells keep the star catalogue fixed across preview and export sizes.
    static func starLight(x: Double, y: Double, seed: UInt64, complexity: Double) -> Double {
        let scale = 110.0
        let sx = x * scale, sy = y * scale
        let ix = Int64(floor(sx)), iy = Int64(floor(sy))
        var hash = UInt64(bitPattern: ix) &* 0x9E3779B97F4A7C15 ^ UInt64(bitPattern: iy) &* 0xBF58476D1CE4E5B9 ^ seed
        hash = (hash ^ (hash >> 30)) &* 0xBF58476D1CE4E5B9
        hash = (hash ^ (hash >> 27)) &* 0x94D049BB133111EB
        hash ^= hash >> 31
        let selection = Double(hash & 0xFFFF) / 65535
        guard selection < 0.06 + 0.25 * complexity else { return 0 }
        let fx = 0.15 + 0.70 * Double((hash >> 16) & 255) / 255, fy = 0.15 + 0.70 * Double((hash >> 24) & 255) / 255
        let distance = hypot(sx - floor(sx) - fx, sy - floor(sy) - fy)
        let brightness = 0.35 + 0.65 * Double((hash >> 32) & 255) / 255
        return brightness * max(0, 1 - distance * 7)
    }
}
