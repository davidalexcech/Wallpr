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
        var color = SIMD3(0.008, 0.012, 0.035) + SIMD3(0.30, 0.28, 0.48) * milkyWay + SIMD3(repeating: star * 0.8)

        if let objects = context.objects {
            for layer in objects where layer.object.kind == .planet || layer.object.kind == .earth {
                let (localX, localY) = layer.local(input.point)
                let dx = localX / layer.object.radius, dy = localY / layer.object.radius
                let distanceSquared = dx * dx + dy * dy
                let model = layer.object.kind == .earth ? PlanetModel.earth : (layer.object.planetModel ?? (layer.object.variant == 0 ? .jupiter : .mars))
                // Saturn's inclined rings pass behind the planet and in front of its lower half.
                if model == .saturn {
                    let ringY = (dy + dx * 0.22) / 0.28
                    let ringDistance = hypot(dx, ringY)
                    if (1.13...1.8).contains(ringDistance), distanceSquared >= 1 || dy > 0 {
                        let bands = 0.55 + 0.2 * sin(ringDistance * 75)
                        color = color * 0.35 + SIMD3(0.68, 0.59, 0.45) * bands
                    }
                }
                if distanceSquared < 1 {
                    let z = sqrt(max(0, 1 - distanceSquared))
                    let longitude = atan2(dx, max(0.00001, z)) +
                        (layer.object.surfaceRotation ?? context.phase * 180 / .pi) * .pi / 180
                    let latitude = asin((-1...1).clamping(-dy))
                    let surface = planetColor(model, longitude: longitude, latitude: latitude, complexity: detail)
                    let light = max(0.07, min(1, 0.22 + 0.78 * (z * 0.86 - dx * 0.42 - dy * 0.22)))
                    color = surface * light
                    if model == .earth {
                        let haze = pow(max(0, 1 - z), 3) * 0.20
                        color += SIMD3(0.05, 0.22, 0.42) * haze
                    }
                } else if model == .earth {
                    let haze = exp(-abs(sqrt(distanceSquared) - 1) * 40) * 0.10
                    color += SIMD3(0.12, 0.40, 0.85) * haze
                }
            }
        }
        return PatternSample(value: 0, color: SIMD3(min(1, color.x), min(1, color.y), min(1, color.z)))
    }

    static func texture(for model: PlanetModel) -> PlanetTexture? {
        switch model {
        case .earth: earthTexture
        case .mercury: mercuryTexture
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
        case .mercury: return SIMD3(0.43, 0.41, 0.39) * (0.65 + surface * 0.7)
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

    // Stable artwork-space cells keep the star catalogue fixed across preview and export sizes.
    static func starLight(x: Double, y: Double, seed: UInt64, complexity: Double) -> Double {
        let scale = 65.0
        let sx = x * scale, sy = y * scale
        let ix = Int64(floor(sx)), iy = Int64(floor(sy))
        var hash = UInt64(bitPattern: ix) &* 0x9E3779B97F4A7C15 ^ UInt64(bitPattern: iy) &* 0xBF58476D1CE4E5B9 ^ seed
        hash = (hash ^ (hash >> 30)) &* 0xBF58476D1CE4E5B9
        hash = (hash ^ (hash >> 27)) &* 0x94D049BB133111EB
        hash ^= hash >> 31
        let selection = Double(hash & 0xFFFF) / 65535
        guard selection < 0.025 + 0.22 * complexity else { return 0 }
        let fx = Double((hash >> 16) & 255) / 255, fy = Double((hash >> 24) & 255) / 255
        let distance = hypot(sx - floor(sx) - fx, sy - floor(sy) - fy)
        let brightness = 0.35 + 0.65 * Double((hash >> 32) & 255) / 255
        return brightness * max(0, 1 - distance * 5)
    }
}
