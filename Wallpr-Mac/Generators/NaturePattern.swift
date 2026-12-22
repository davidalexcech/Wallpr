import Foundation

enum NatureScene: String, CaseIterable, Codable, Sendable {
    case mountains, desert, coast, waterfall, yosemite, bigSur, hills

    var title: String {
        switch self {
        case .mountains: return "Mountain Valley"
        case .desert: return "Desert Dunes"
        case .coast: return "Coastal Cliffs"
        case .yosemite: return "Yosemite River"
        case .bigSur: return "Big Sur Sea Arches"
        case .hills: return "Golden Foothills"
        case .waterfall: return "Forest Waterfall"
        }
    }
}

enum NatureStyle: String, CaseIterable, Codable, Sendable {
    case oilPainting, photorealistic, simple

    var title: String {
        switch self {
        case .oilPainting: return "Oil Painting"
        case .photorealistic: return "Photorealistic"
        case .simple: return "Simple"
        }
    }
}

enum NatureTimeOfDay: String, CaseIterable, Codable, Sendable {
    case day, sunrise, sunset, night
    var title: String { rawValue.capitalized }
}

struct NatureOptions: Codable, Equatable, Sendable {
    var scene: NatureScene = .mountains
    var randomScene: Bool = true
    var showSun: Bool = true
    var showClouds: Bool = true
    var showTrees: Bool = true
    var showWater: Bool = true
    // Optional for compatibility with compositions saved before time-of-day was added.
    var style: NatureStyle?
    var resolvedStyle: NatureStyle { style ?? .oilPainting }
    var timeOfDay: NatureTimeOfDay?
    var resolvedTimeOfDay: NatureTimeOfDay { timeOfDay ?? .day }

    static func preset(_ scene: NatureScene) -> NatureOptions {
        var result = NatureOptions()
        result.scene = scene
        result.randomScene = false
        if scene == .desert { result.showTrees = false; result.showWater = false }
        if scene == .hills { result.showWater = false }
        if scene == .coast || scene == .bigSur { result.showTrees = false }
        return result
    }

    static func randomized(seed: UInt64) -> NatureOptions {
        var result = preset(NatureScene.allCases[Int(seed % UInt64(NatureScene.allCases.count))])
        result.randomScene = true
        return result
    }
}

/// A deterministic, layered illustration. All geometry is in normalized canvas space.
enum NaturePattern {
    private static func mix(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ t: Double) -> SIMD3<Double> {
        a * (1 - t) + b * t
    }
    private static func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
    private static func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double {
        let t = clamp((x - a) / (b - a))
        return t * t * (3 - 2 * t)
    }
    private static func hash(_ x: Double, _ seed: Double) -> Double {
        var value = UInt32(truncatingIfNeeded: Int64(x.rounded(.down))) &* 0x9E3779B9
        value ^= UInt32(truncatingIfNeeded: Int64((seed * 256).rounded(.down))) &* 0x85EBCA6B
        value ^= value >> 16
        value = value &* 0x7FEB352D
        value ^= value >> 15
        value = value &* 0x846CA68B
        value ^= value >> 16
        return Double(value >> 8) / 16777216
    }
    private static func noise(_ x: Double, _ y: Double, _ seed: Double) -> Double {
        let ix = floor(x), iy = floor(y)
        let fx = x - ix, fy = y - iy
        let u = fx * fx * (3 - 2 * fx), v = fy * fy * (3 - 2 * fy)
        let a = hash(ix + iy * 59, seed), b = hash(ix + 1 + iy * 59, seed)
        let c = hash(ix + (iy + 1) * 59, seed), d = hash(ix + 1 + (iy + 1) * 59, seed)
        return (a + (b - a) * u) * (1 - v) + (c + (d - c) * u) * v
    }
    private static func ridge(_ x: Double, _ phase: Double, _ scale: Double) -> Double {
        let u = x * scale + phase
        let spine = 1 - abs(noise(u, 3.1, phase) - 0.5) * 2
        let spur = 1 - abs(noise(u * 3.7, 7.2, phase) - 0.5) * 2
        let crag = 1 - abs(noise(u * 11.3, 11.4, phase) - 0.5) * 2
        let grit = noise(u * 37, 5.3, phase)
        return clamp(0.08 + 0.49 * spine + 0.25 * spur + 0.11 * crag + 0.055 * grit)
    }

    // Three points on the sun's path; the Moon uses its own nighttime position.
    static func sunPosition(_ time: NatureTimeOfDay, drift: Double, elevation: Double) -> (Double, Double) {
        switch time {
        case .sunrise: return (0.72 + 0.13 * drift, 0.34 + 0.035 * elevation)
        case .day: return (0.43 + 0.14 * drift, 0.22 + 0.035 * elevation)
        case .sunset: return (0.15 + 0.13 * drift, 0.34 + 0.035 * elevation)
        case .night: return (0.30 + 0.40 * drift, 0.22 + 0.035 * elevation)
        }
    }

    // Pair samples before shaping silhouettes. Both sides contribute equally at full symmetry.
    private static func field(_ u: Double, _ v: Double, _ seed: Double, _ balance: Double, _ bias: Double) -> Double {
        let local = noise(u + bias, v, seed)
        if balance == 0 { return local }
        return local + (noise(-u + bias, v, seed) - local) * (balance * 0.5)
    }

    private static func weathered(_ surface: SIMD3<Double>, _ u: Double, _ y: Double, _ seed: Double, _ light: Double) -> SIMD3<Double> {
        let grain = noise(u * 693, y * 864, seed) - 0.5
        let fault = noise(u * 37 + y * 5, y * 8, seed)
        let runoff = noise(u * 244 + fault * 2, y * 16, seed)
        let band = y * 116 + u * 29 + fault * 2.7 + grain * 0.38
        let joint = noise(u * 49, band, seed)
        let cut = smooth(0.71, 0.84, joint) * smooth(0.16, 0.57, fault)
        let lip = smooth(0.69, 0.83, noise(u * 49, band + 0.34, seed)) - cut
        let oxide = smooth(0.43, 0.77, runoff * 0.42 + fault * 0.58)
        let patina = SIMD3(0.089, 0.012, -0.058) * oxide - SIMD3(repeating: runoff * runoff * 0.105)
        return surface + patina + SIMD3(repeating: 0.15 * grain + lip * (0.05 + light * 0.17) - cut * 0.11)
    }

    private static func pairedRidge(_ x: Double, _ phase: Double, _ scale: Double, _ balance: Double) -> Double {
        let height = ridge(x, phase, scale)
        return balance == 0 ? height : height + (ridge(-x, phase, scale) - height) * (balance * 0.5)
    }

    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        let options = context.natureOptions
        let simple = options.resolvedStyle == .simple
        let photo = options.resolvedStyle == .photorealistic
        let balance = context.symmetry
        let x = input.point.x
        let y = input.point.y
        let phase = context.phase
        let seed = floor((phase * 0.71 + context.variation.x * 8) * 256) / 256
        let px = x - 0.5
        let detail = clamp(context.complexity)
        let time = options.resolvedTimeOfDay
        let marine = options.scene == .coast || options.scene == .bigSur
        let drift = hash(2, seed)
        let (originX, sunY) = sunPosition(time, drift: drift, elevation: hash(3, seed))
        let sunX = originX + (0.5 - originX) * balance
        let sunDistance = abs(input.point.x - sunX)
        var skyTop: SIMD3<Double>
        var skyBottom: SIMD3<Double>
        let paletteShift = (context.variation.y - 0.5) * 0.12
        switch options.scene {
        case .desert: skyTop = SIMD3(0.30, 0.47, 0.58); skyBottom = SIMD3(0.97, 0.72, 0.50)
        case .coast, .bigSur: skyTop = SIMD3(0.24, 0.48, 0.61); skyBottom = SIMD3(0.84, 0.78, 0.67)
        case .mountains, .waterfall, .yosemite, .hills: skyTop = SIMD3(0.24, 0.39, 0.49); skyBottom = SIMD3(0.85, 0.75, 0.63)
        }
        switch time {
        case .day: break
        case .sunrise: skyTop = SIMD3(0.20, 0.31, 0.48); skyBottom = SIMD3(0.98, 0.65, 0.48)
        case .sunset: skyTop = SIMD3(0.23, 0.24, 0.42); skyBottom = SIMD3(0.97, 0.48, 0.30)
        case .night: skyTop = SIMD3(0.012, 0.022, 0.064); skyBottom = SIMD3(0.09, 0.15, 0.24)
        }
        var color = mix(skyTop, skyBottom, smooth(0, 0.7, y))
        color += SIMD3(paletteShift * 0.7, paletteShift * 0.12, -paletteShift * 0.45) * (1 - smooth(0.1, 0.8, y))
        if time == .night && y < 0.45 {
            let sx = (0.5 + abs(px)) * 140 + (px < 0 ? 13 * (1 - balance) : 0), sy = y * 140
            let ix = floor(sx), iy = floor(sy)
            let starHash = hash(ix + iy * 401, seed + 13)
            if starHash > 0.987 {
                let dx = sx - ix - 0.5, dy = sy - iy - 0.5
                let star = max(0, 1 - hypot(dx, dy) * 4) * (1 - smooth(0.30, 0.45, y))
                color += SIMD3(0.55, 0.62, 0.72) * star * 0.6
            }
        }
        if options.showSun {
            let dx = sunDistance * context.canvasWidth / max(1, context.canvasHeight)
            let distance = hypot(dx, y - sunY)
            let glow: SIMD3<Double> = time == .night ? SIMD3(0.48, 0.60, 0.78) : SIMD3(1.0, 0.79, 0.53)
            let disk: SIMD3<Double> = time == .night ? SIMD3(0.79, 0.84, 0.84) : SIMD3(1.0, 0.91, 0.71)
            let radius = time == .night ? 0.010 : 0.018
            color = mix(color, glow, (time == .night ? 0.12 : 0.22) * exp(-distance * 12))
            color = mix(color, disk, 1 - smooth(radius, radius + 0.003, distance))
        }
        if options.showClouds && y < 0.48 {
            let warp = field(px * 3, y * 6, seed, balance, 0) - 0.5
            let cloudShape = 0.55 * field(px * 6, y * 13, seed, balance, warp * 1.4)
                + 0.30 * field(px * 15, y * 31, seed, balance, warp * 2)
                + 0.15 * field(px * 37, y * 72, seed, balance, 0)
            let altitude = smooth(0.02, 0.11, y) * (1 - smooth(0.34, 0.48, y))
            let vapor = photo ? (field(px * 72, y * 186, seed, balance, 0) + field(px * 161, y * 310, seed, balance, 0) - 1) * 0.105 : 0
            let density = cloudShape + vapor
            let opacity = altitude * (simple ? 0.33 : (photo ? 0.87 : 0.60)) * smooth(photo ? 0.42 : 0.48, 0.68, density)
            let cloudColor: SIMD3<Double> = time == .night ? SIMD3(0.17, 0.22, 0.31) :
                (time == .day ? SIMD3(0.92, 0.91, 0.86) : SIMD3(1.0, 0.70, 0.54))
            if photo {
                let above = field(px * 15, y * 31 - 0.48, seed, balance, warp * 2)
                let shadow = smooth(0.35, 0.77, above * 0.44 + density * 0.56)
                let edge = (1 - smooth(0.53, 0.69, density)) * exp(-sunDistance * 5)
                let tint = cloudColor * (1.07 + 0.24 * edge - 0.40 * shadow) + SIMD3(0.0, 0.022, 0.052) * shadow
                color = mix(color, tint, opacity)
            } else {
                color = mix(color, cloudColor, opacity)
            }
        }
        switch options.scene {
        case .desert:
            if photo && y > 0.21 {
                // A distant escarpment behind the dunes.
                let range = pairedRidge(px, seed + 3, 3.2, balance)
                let horizon = 0.46 - 0.14 * range
                if y > horizon {
                    let strata = field(px * 134, y * 42, seed, balance, y * 17)
                    let face = field(px * 32, y * 14, seed, balance, strata * 0.41)
                    let sandstone = mix(SIMD3(0.31, 0.24, 0.28), SIMD3(0.86, 0.51, 0.29), face + strata * 0.16)
                    color = mix(sandstone, skyBottom, 0.39 + 0.46 * smooth(0.0, 0.145, y - horizon))
                }
            }
            for i in (0..<5).reversed() {
                let layer = Double(i)
                let duneNoise = field(px * (2.3 + layer * 0.35), layer * 4 + 8, seed, balance, 0) - 0.5
                let line = 0.43 + layer * 0.12 + 0.08 * (sin(px * (2.5 + layer * 0.2) + seed + layer * 1.2) * (1 - 0.5 * balance) + sin(-px * (2.5 + layer * 0.2) + seed + layer * 1.2) * (0.5 * balance)) + (0.014 + 0.022 * detail) * duneNoise
                if y > line {
                    let base = mix(SIMD3(0.70, 0.43, 0.32), SIMD3(0.90, 0.65, 0.40), layer / 5)
                    let slope = (cos(px * (2.5 + layer * 0.2) + seed + layer * 1.2) * (1 - 0.5 * balance) + cos(-px * (2.5 + layer * 0.2) + seed + layer * 1.2) * (0.5 * balance))
                    let crest = exp(-(y - line) * 42)
                    let ripples = field(px * 28, y * 210 + layer * 9, seed, balance, y * 11) - 0.5
                    let grains = field(px * 155, y * 220, seed + layer, balance, 0) - 0.5
                    let sand = simple ? 0 : ripples * (0.025 + detail * 0.020) + grains * 0.025
                    let shade = 0.11 * slope + 0.10 * crest + sand
                    color = base * (1 - shade) + SIMD3(0.10, 0.065, 0.025) * crest
                    if photo {
                        // Wind scours a steep lee face beside a long, gently rippled windward slope.
                        let wind = originX < 0.5 ? -1.0 : 1.0
                        let aspect = (0.53 * slope + 0.47 * (sin(px * 7 + layer + seed) * (1 - balance) + cos(px * 7) * balance)) * wind
                        let slip = smooth(-0.63, 0.49, aspect + duneNoise * 0.64 - (y - line) * 2)
                        let gust = field(px * 13, y * 18, seed, balance, layer)
                        let ripple = sin((y - line * 0.34) * 970 + gust * 5)
                        let relief = ripple * 0.024 * gust + grains * 0.04 + ripples * 0.05
                        color = mix(SIMD3(0.49, 0.30, 0.24), SIMD3(0.99, 0.74, 0.46), slip * 0.74 + 0.25 * crest)
                        color += SIMD3(repeating: relief + 0.09 * slope)
                        color = mix(color, skyBottom, 0.48 - layer * 0.116)
                    }
                    break
                }
            }
        case .mountains, .waterfall, .coast, .bigSur, .yosemite, .hills:
            for i in (0..<4).reversed() {
                if marine { break }
                // Only the nearest visible range contributes to this pixel.
                let layer = Double(i)
                if options.scene == .hills {
                    let roll = field(px * 3.8, layer * 3, seed, balance, 0)
                    var line = 0.49 + layer * 0.124 - 0.24 * roll
                    if photo {
                        let hummock = field(px * 15, layer + 9, seed, balance, 0)
                        let brush = field(px * 219, layer, seed, balance, 0)
                        line += 0.034 * (hummock - 0.5) + 0.006 * brush
                    }
                    if y > line {
                        let grass = mix(SIMD3(0.41, 0.30, 0.12), SIMD3(0.97, 0.77, 0.34), roll)
                        let blades = simple ? 0.0 : field(px * 397, y * 206, seed, balance, 0) * 0.097
                        color = mix(grass, skyBottom, 0.71 - layer * 0.22) + SIMD3(repeating: blades - 0.24 * smooth(line, line + 0.19, y))
                        if photo {
                            let pasture = field(px * 16, y * 27, seed, balance, layer)
                            let straw = field(px * 119, y * 195, seed, balance, pasture)
                            let fold = field(px * 6, y * 6, seed, balance, layer + pasture * 0.24)
                            let lit = smooth(0.03, 0.92, fold + roll * 0.25 - (y - line) * 1.8)
                            let stubble = blades + 0.11 * straw + 0.09 * pasture - 0.14
                            color = mix(SIMD3(0.32, 0.22, 0.12), SIMD3(0.94, 0.73, 0.35), lit) + SIMD3(repeating: stubble)
                            color = mix(color, skyBottom, 0.70 - layer * 0.226)
                        }
                        break
                    }
                    continue
                }
                let ridgePhase = seed + layer * 1.7
                let ridgeScale = 3.4 + layer * 0.37
                let valley = smooth(0.01, 0.46, abs(px + (1 - balance) * 0.04 * sin(seed)))
                let elevation = simple ? 0.24 + valley * 0.32 + 0.31 * field(px * 7, layer, seed, balance, 0) : pairedRidge(px, ridgePhase, ridgeScale, balance) * (0.68 + 0.32 * valley)
                let relief = simple ? 0 : field(px * 360, layer * 3, seed, balance, 0) - 0.5
                let line = 0.49 + layer * 0.090 - (0.212 + 0.08 * detail - layer * 0.039) * elevation + relief * 0.008
                if y > line {
                    let depth = y - line
                    if simple {
                        color = mix(SIMD3(0.52, 0.61, 0.68), SIMD3(0.09, 0.26, 0.23), layer / 3)
                        break
                    }
                    let warp = field(px * 8, y * 10, seed, balance, layer) - 0.5
                    let erosion = field(px * 27, y * 38, seed, balance, 0) - 0.5
                    let orientation = 1 - balance * (px < 0 ? 2 : 0)
                    let slopeX = px + orientation * (depth * (warp * 0.52 + 0.12) + erosion * 0.017)
                    let slope = pairedRidge(slopeX - 0.005, ridgePhase, ridgeScale, balance) - pairedRidge(slopeX + 0.005, ridgePhase, ridgeScale, balance)
                    let lightDirection = (originX < 0.5 ? -1.0 : 1.0) * orientation
                    let flutes = field(slopeX * 53, y * 14, seed + layer, balance, 0) - 0.5
                    let stone = field(slopeX * 152, y * 58, seed, balance, flutes * 2) - 0.5
                    let facet = slope * lightDirection * 7 + flutes + stone * 0.55
                    let light = smooth(-0.15, 0.36, facet) * exp(-depth * 6)
                    if !photo {
                        let near = options.scene == .coast ? SIMD3(0.20, 0.29, 0.26) : SIMD3(0.085, 0.21, 0.18)
                        color = mix(SIMD3(0.35, 0.42, 0.50), near, layer / 3)
                        color += SIMD3(0.18, 0.14, 0.086) * light + SIMD3(repeating: stone * 0.085 + flutes * 0.08)
                        if i < 2 && options.scene != .coast {
                            let snowLine = 0.339 + layer * 0.055 + flutes * 0.068 + stone * 0.042 + light * 0.018
                            let snow = 1 - smooth(snowLine - 0.013, snowLine + 0.008, y)
                            let snowTint = mix(SIMD3(0.54, 0.65, 0.74), SIMD3(1.0, 0.95, 0.83), light)
                            color = mix(color, snowTint, snow * 0.93)
                        }
                        if i >= 2 {
                            let canopy = field(px * 196, y * 96, seed, balance, 0) + field(px * 465, y * 239, seed, balance, 0) - 1
                            let patch = field(px * 19, y * 14, seed, balance, 0)
                            color = mix(color, SIMD3(0.06, 0.18, 0.15) + SIMD3(0.19, 0.20, 0.08) * (patch + canopy * 0.5), 0.71)
                        }
                    } else {
                        // Project successive spurs down the slope. Fine ridges break up snow and the forest edge.
                        let spur = field(px * 16, y * 11, seed, balance, erosion * 0.6 + layer)
                        let ravine = abs(spur - 0.5) * 2
                        let fracture = field(px * 85, y * 69, seed, balance, spur * 2 + stone)
                        let debris = field(px * 315, y * 317, seed, balance, fracture)
                        let reliefLight = smooth(-0.15, 0.91, light * 0.47 + stone * 0.54 + fracture * 0.42 - ravine * 0.39 + (debris - 0.5) * 0.3)
                        if i < 2 {
                            let snow = smooth(0.0, 0.054, 0.389 + layer * 0.055 - y + 0.047 * (fracture - ravine) + stone * 0.037)
                            let shade = mix(SIMD3(0.17, 0.22, 0.29), SIMD3(0.53, 0.65, 0.77), snow)
                            let sun = mix(SIMD3(0.64, 0.54, 0.44), SIMD3(1.0, 0.98, 0.93), snow)
                            color = mix(shade, sun, reliefLight) + SIMD3(repeating: (debris - 0.5) * 0.13)
                        } else {
                            let cover = field(px * 290, y * 95, seed, balance, spur)
                            let lit = smooth(0.2, 0.78, spur + 0.38 * flutes + 0.27 * cover - depth * 1.8)
                            let leaf = (debris + cover - 1) * (0.065 + lit * 0.09)
                            color = mix(SIMD3(0.033, 0.084, 0.10), SIMD3(0.245, 0.32, 0.18), lit) + SIMD3(repeating: leaf)
                        }
                    }
                    let haze = (0.08 + 0.43 * smooth(0, 0.18, depth)) * (1 - layer / 3.7)
                    color = mix(color, skyBottom, haze)
                    break
                }
            }
            // Rounded granite shoulders drop into a narrow glacial valley.
            if (options.scene == .mountains || options.scene == .yosemite) && y > 0.12 && abs(px) > 0.065 {
                let sideWeight = (px < 0 ? 1.0 : 0.0)
                let west = sideWeight + (0.5 - sideWeight) * balance
                let crown = 0.34 - 0.082 * west + 0.052 * (hash(11, seed) * (1 - west) + hash(12, seed) * west)
                let joint = simple ? 0.5 : field(px * 58, y * 11, seed, balance, y * 3)
                let ledge = simple ? 0.5 : field(px * 36, y * 149 + joint * 2, seed, balance, 0)
                let radius = 0.19 + 0.05 * (hash(7, seed) * (1 - west) + hash(8, seed) * west)
                let u = (abs(px) - 0.345 + (y - crown) * 0.075) / radius
                let dome = crown + (0.105 - west * 0.083) * u * u + (0.085 + west * 0.17) * u * u * u * u * u * u
                let face = (abs(px) - 0.40 + 0.07 * y) / (radius + 0.045)
                let shoulder = face * face * face * face
                let summit = 0.33 - 0.158 * west + 0.066 * hash(6, seed) + 0.031 * shoulder + 0.23 * shoulder * shoulder
                var rim = (options.scene == .yosemite ? summit : dome) + joint * 0.018 + ledge * 0.007
                if photo {
                    let spur = field(px * 11, 6, seed, balance, 0)
                    let talus = field(px * 28, 12, seed, balance, 0)
                    rim += 0.105 * (spur - 0.5) + 0.044 * (talus - 0.5)
                    if options.scene == .mountains {
                        rim += 0.19 + 0.12 * spur
                    }
                }
                let foot = 0.73 - abs(px) * 0.27 + 0.027 * joint
                if y > rim && y < foot {
                    let seam = field(px * 327, y * 86, seed, balance, joint * 3 + y * 17)
                    let slabs = field(px * 16, y * 8, seed, balance, y * 2.8 + joint * 0.38)
                    let fissure = smooth(0.68, 0.89, seam) * smooth(0.21, 0.58, joint)
                    let angle = (sunX - x) * (sideWeight * 2 - 1)
                    let facet = 0.39 + 0.62 * angle + 0.48 * (slabs - 0.5) + 0.28 * (joint - 0.5) + 0.13 * (seam - 0.5)
                    var sunlit = simple ? 0.45 : smooth(0.25, 0.86, facet) * (1 - smooth(rim, foot + 0.08, y))
                    if photo {
                        let plane = field(px * 22, y * 5, seed, balance, joint * 0.44 + y * 2)
                        let fracture = smooth(0.31, 0.47, plane + 0.23 * (ledge - 0.5) + seam * 0.13)
                        sunlit = smooth(0.31, 0.92, facet + 0.23 * (fracture - 0.58)) * (1 - smooth(0.39, 0.69, y))
                    }
                    let texture = simple ? 0 : (ledge - 0.5) * 0.07 + (seam - 0.5) * 0.19 - fissure * 0.12
                    let granite = mix(SIMD3(0.27, 0.32, 0.37), SIMD3(0.89, 0.79, 0.64), sunlit)
                    color = mix((photo ? weathered(granite, abs(px), y, seed, sunlit) : granite) + SIMD3(repeating: texture), color, smooth(foot - 0.095, foot, y))
                }
            }
            if options.showWater && !marine {
                if options.scene == .waterfall {
                    let center = 0.50 + (1 - balance) * 0.014 * sin(seed)
                    let dx = input.point.x - center
                    let lip = 0.468 + 0.023 * sin(seed) + (simple ? 0 : 0.009 * field(px * 65, 3, seed, balance, 0))
                    let drop = max(0, y - lip)
                    let cliff = simple ? 0.5 : field(px * 41, y * 13, seed, balance, y * 6)
                    let cracks = simple ? 0.5 : field(px * 129, y * 27, seed, balance, cliff * 3)
                    let ledge = simple ? 0.5 : field(px * 25, y * 128 + cliff * 3, seed, balance, 0)
                    let shelf = lip - smooth(0.03, 0.22, abs(dx)) * cliff * 0.13
                    let rock = cliff * 0.115 + ledge * 0.085 + cracks * 0.095
                    let bank = 0.706 + 0.025 * ledge + 0.3 * abs(dx)
                    if y > shelf {
                        let wall = 1 - smooth(0.12, 0.36, abs(dx))
                        color = mix(color, SIMD3(0.015 + rock, 0.069 + rock, 0.062 + rock), wall)
                        if photo {
                            let wet = smooth(0.19, 0.88, cracks + ledge * 0.26 - cliff * 0.34)
                            let moss = smooth(0.48, 0.75, ledge * 0.43 + cliff * 0.57)
                            let stone = mix(SIMD3(0.11, 0.13, 0.14), SIMD3(0.35, 0.30, 0.25), wet)
                            let bankColor = weathered(stone, abs(px), y, seed, wet) + SIMD3(0.04, 0.12, 0.01) * moss
                            color = mix(color, bankColor, wall)
                        }
                    }
                    if y > bank {
                        let ripple = simple ? 0.5 : field(px * 39, y * 265, seed, balance, 0)
                        let foam = exp(-(y - bank) * 19 - abs(dx) * 9)
                        color = mix(color, SIMD3(0.14, 0.34, 0.33) + SIMD3(repeating: ripple * (0.12 + foam)), 1 - smooth(0.19, 0.35, abs(dx)))
                    }
                    if y > lip && y < bank && abs(dx) < 0.13 {
                        var flow = dx / (1 + drop * drop * 6) + 0.012 * ledge * drop * (1 - balance)
                        if photo {
                            let turbulence = field(px * 86, y * 46, seed, balance, 0)
                            flow += dx * drop * (turbulence - 0.5) * 2 + dx * drop * drop * 3
                        }
                        let stream = simple ? 0.78 : noise(abs(flow) * 104 + (flow < 0 ? 1 - balance : 0), drop * 3, seed)
                        let spray = simple ? 0.5 : noise(abs(flow) * 395 + (flow < 0 ? 1 - balance : 0), drop * 21, seed)
                        let width = (photo ? 0.017 : 0.011) + stream * 0.044 + spray * 0.005
                        let veil = 1 - smooth(width - 0.003, width + 0.004, abs(flow))
                        let streak = 0.19 * stream + 0.24 * spray + (photo ? (field(px * 710, y * 129, seed, balance, spray) - 0.5) * 0.24 : 0)
                        color = mix(color, SIMD3(0.59 + streak, 0.69 + streak, 0.68 + streak), veil * (0.26 + 0.74 * smooth(0.32, 0.65, stream)))
                    }
                    let mist = hypot(dx * 0.8, (y - 0.715) * 2.2) + rock * 0.23
                    color = mix(color, SIMD3(0.85, 0.91, 0.87), (1 - smooth(0.04, 0.155, mist)) * 0.87)
                } else {
                    let shore = 0.73 + 0.025 * (sin(px * 3 + seed) * (1 - balance * 0.5) + sin(-px * 3 + seed) * balance * 0.5) + 0.008 * (field(px * 8, 5, seed, balance, 0) - 0.5)
                    if y > shore {
                        let bend = (1 - balance) * 0.094 * sin(y * 33 + seed)
                        let wave = simple ? 0.5 : field(px * 23, y * 115, seed, balance, y * 3) * 0.65 + field(px * 61, y * 245, seed, balance, 0) * 0.35
                        let ripple = smooth(0.60, 0.78, wave) * (0.025 + 0.045 * smooth(shore, 1, y))
                        let reflectionWidth = 0.015 + 0.10 * (y - shore)
                        let reflection = options.showSun ? exp(-sunDistance / reflectionWidth) * smooth(0.45, 0.75, wave) * 0.13 : 0
                        if options.scene == .yosemite && abs(px - bend) > 0.032 + (y - shore) * 0.56 + wave * 0.026 {
                            color = SIMD3(0.28, 0.36, 0.13) * (0.60 + wave)
                            if photo {
                                let tuft = field(px * 301, y * 459, seed, balance, 0)
                                let marsh = field(px * 29, y * 72, seed, balance, 0)
                                color = mix(SIMD3(0.055, 0.091, 0.053), SIMD3(0.48, 0.51, 0.19), marsh * 0.72 + tuft * 0.35)
                            }
                        } else {
                            color = mix(SIMD3(0.20, 0.38, 0.41), SIMD3(0.36, 0.57, 0.57), (y - shore) * 1.5) + SIMD3(repeating: ripple + reflection)
                            if photo {
                                // Reflected tree line, cliffs and open sky, distorted by short capillary waves.
                                let chop = field(px * 92, y * 876, seed, balance, wave * 2)
                                let reflectionY = (y - shore) + (wave + chop - 1) * 0.065
                                let tree = field(px * 168, 1, seed, balance, chop)
                                let patch = field(px * 22, 3, seed, balance, wave)
                                let forest = smooth(0.032, 0.062, reflectionY - tree * 0.041 - patch * 0.040)
                                let window = 1 - smooth(0.075, 0.21, abs(px) + (chop - 0.5) * 0.067)
                                let shade = mix(SIMD3(0.045, 0.11, 0.095), SIMD3(0.15, 0.27, 0.22), patch)
                                let reflectionColor = mix(SIMD3(0.24, 0.29, 0.31), skyBottom, window * 0.55)
                                color = mix(shade, reflectionColor, forest) + SIMD3(repeating: (wave + chop - 1) * 0.106 + reflection)
                            }
                        }
                    }
                }
            }
            if marine {
                let horizon = 0.49
                let chop = simple ? 0.5 : field(px * 52, y * 370, seed, balance, y * 6)
                let swell = simple ? 0.5 : field(px * 23, y * 141, seed, balance, 0)
                if y > horizon {
                    let depth = smooth(horizon, 0.84, y)
                    let glint = options.showSun ? exp(-sunDistance * 19) * smooth(0.43, 0.82, chop) : 0
                    let sea = mix(SIMD3(0.38, 0.57, 0.64), SIMD3(0.035, 0.29, 0.37), depth)
                    let glitter = photo ? smooth(0.68, 0.96, field(px * 157, y * 791, seed, balance, 0)) * 0.21 : 0
                    let wave = (chop + swell - 1) * (0.04 + depth * 0.11)
                    color = options.showWater ? sea + SIMD3(repeating: wave + glint * 0.39 + glitter * depth) : SIMD3(0.27, 0.39, 0.28)
                    if photo && options.showWater {
                        let fine = field(px * 193, y * 975, seed, balance, chop)
                        let swellFace = smooth(0.29, 0.77, swell + (fine - 0.5) * 0.56)
                        let whitecap = smooth(0.72, 0.92, chop * 0.45 + fine * 0.55) * swellFace
                        let spray = whitecap * 0.48 + (fine - 0.5) * 0.08
                        color = mix(color, skyBottom, 0.37 * exp(-(y - horizon) * 19))
                        color += SIMD3(repeating: (spray + 0.085 * (swellFace - 0.5)) * depth)
                    }
                }
                // A series of overlapping promontories recedes into marine haze.
                for i in 0..<4 {
                    let layer = Double(i)
                    let tip = 0.86 - layer * 0.16 + 0.065 * (hash(layer, seed) - 0.5)
                    let extent = tip + (0.06 - tip * 0.52) * balance
                    let d = options.scene == .bigSur ? extent * 0.34 - min(x, 1 - x + 0.19 * (1 - balance)) : max(extent - x, x - 1 + extent - (1 - balance))
                    let strata = simple ? 0.5 : field(px * 61, y * 19, seed + layer, balance, y * 18)
                    let gully = field(px * 13, layer, seed, balance, y * 4)
                    let height = 0.12 + layer * 0.074
                    let surfLine = 0.50 + layer * layer * 0.023 + d * layer * 0.29 + strata * 0.019 + height * (gully - 0.5) * 0.24
                    let rise = smooth(-0.02, 0.39, d + strata * 0.025)
                    let top = 0.49 + layer * layer * 0.020 - height * rise * (0.42 + gully * 0.52) - strata * 0.015
                    let boundary = min(d + strata * 0.017 + (y - top) * 0.17, surfLine - y)
                    if y > top && boundary > 0 {
                        let gravel = simple ? 0.5 : field(px * 247, y * 143, seed, balance, strata * 3)
                        let sunlit = smooth(0.15, 0.90, 0.43 * gully + 0.42 * strata + 0.28 * gravel)
                        let rock = mix(SIMD3(0.13, 0.16, 0.18), SIMD3(0.78, 0.65, 0.48), sunlit)
                        let scrub = mix(SIMD3(0.08, 0.19, 0.14), SIMD3(0.53, 0.54, 0.30), sunlit)
                        let turf = smooth(0.33, 0.54, (surfLine - y) / (surfLine - top) + 0.27 * (gravel - 0.5))
                        color = mix(mix(photo ? weathered(rock, abs(px), y, seed, sunlit) : rock, scrub, turf), skyBottom, 0.80 - layer * 0.25)
                    } else if options.showWater && y > horizon && y > top && boundary > -0.084 {
                        let distance = -boundary + (chop + swell - 1) * 0.018
                        let foam = exp(-abs(distance) * 109) * (0.43 + chop * 0.55)
                        color = mix(color, SIMD3(0.12, 0.63, 0.59), 0.55 * exp(-abs(distance) * 26))
                        color = mix(color, SIMD3(0.92, 0.96, 0.93), foam)
                    }
                }
            }
            if options.scene == .bigSur && y > 0.29 && y < 0.83 {
                let side = (px < 0 ? -1.0 : 1.0) * (1 - balance)
                let radius = 0.121 + side * 0.026 + 0.032 * hash(21, seed)
                let u = (abs(px) - 0.235 - side * 0.023) / radius
                let seam = simple ? 0.5 : field(px * 87, y * 32, seed, balance, y * 23)
                let base = 0.683 + side * 0.086 + (photo ? 0.012 : 0.028) * seam
                let spur = field(px * 31, y * 8, seed, balance, y * 3)
                var roof = base - 0.254 - side * 0.042 + (photo ? 0.084 : 0.114) * u * u * u * u + 0.038 * seam + 0.054 * spur + 0.044 * u
                var arch = base - 0.111 + 0.49 * u * u + 0.021 * seam
                if photo {
                    let fault = field(px * 14, 9, seed, balance, 0)
                    let tilt = (fault - 0.5) * 0.14
                    roof += tilt + 0.012 * u * spur + 0.013
                    arch += 0.025 * (spur - 0.5) + 0.06 * u * fault
                    roof = min(roof, arch - 0.045)
                }
                if y > roof && y < base && y < arch {
                    let light = smooth(-0.15, 0.94, 0.27 * seam + 0.58 * spur - u * 0.39)
                    let rock = mix(SIMD3(0.10, 0.14, 0.17), SIMD3(0.68, 0.56, 0.39), light)
                    color = photo ? weathered(rock, abs(px), y, seed, light) : rock
                }
                if photo && options.showWater && y >= base {
                    let wave = field(px * 114, y * 652, seed, balance, 0)
                    let spray = field(px * 334, y * 536, seed, balance, 0)
                    let width = abs(u) + (wave - 0.5) * 0.26
                    let mask = smooth(0.28, 0.52, width) * (1 - smooth(0.89, 1.32, width))
                    let distance = y - base
                    let foam = smooth(0.15, 0.68, wave + spray * 0.54 - distance * 19)
                    color *= 1 - 0.59 * mask * exp(-distance * 11)
                    color = mix(color, SIMD3(0.88, 0.95, 0.96), mask * foam)
                }
                if !photo && (options.showWater && abs(u) < 1.1 && abs(u) > 0.37 && y >= base) {
                    color = mix(color, SIMD3(0.83, 0.96, 0.94), exp(-(y - base) * 78))
                }
            }
            if options.showTrees && y > 0.53 {
                // Adjacent cells overlap: branches remain whole across cell boundaries.
                let groveX = 0.5 + abs(px)
                let cell = floor(groveX * 32)
                for offset in -1...1 {
                    let id = cell + Double(offset)
                    let pair = 31 - id
                    let weight = 0.5 + (px < 0 ? -0.5 : 0.5) * (1 - balance)
                    let jitter = hash(id, seed) * weight + (1 - hash(pair, seed)) * (1 - weight)
                    let center = (id + 0.09 + 0.82 * jitter) / 32
                    let opening = options.scene == .waterfall ? 0.22 : 0.33
                    let grove = smooth(0.055, opening, abs(center - 0.5)) * (0.5 + 0.5 * noise(center * 7, 4, seed))
                    let growth = hash(id + 17, seed) * weight + hash(pair + 17, seed) * (1 - weight)
                    var height = options.scene == .hills ? 0.016 + 0.095 * growth : 0.19 + (0.09 + 0.19 * growth) * grove
                    var base = options.scene == .hills ? 0.798 + 0.044 * jitter - 0.075 * grove : 1.01 + 0.02 * hash(id + 51, seed)
                    if photo {
                        let cluster = noise(center * 11, 7, seed)
                        if options.scene == .hills {
                            base += 0.15 * (cluster - 0.53) + (growth - 0.5) * 0.065
                            height *= 0.54 + cluster * 0.66
                        } else {
                            height = min(0.46, height * (0.42 + 0.65 * cluster + 0.44 * growth))
                        }
                    }
                    if options.scene == .hills && abs(y - base) < 0.015 {
                        let groundX = (groveX - center - height * 0.11) / height
                        let groundY = (y - base) / height
                        color *= 1 - 0.55 * exp(-groundX * groundX * 9 - groundY * groundY * 380)
                    }
                    let t = 1 + (y - base) / height
                    if t >= 0 && t <= 1 {
                        let dx = groveX - center + (hash(id + 12, seed) - 0.5) * 0.009 * (1 - t)
                        let tuft = simple ? 0.5 : noise(groveX * 178, y * 372 + abs(dx) * 148, seed + id)
                        let limb = simple ? 0.5 : noise(dx * 51, y * 115 - abs(dx) * 87, seed + id)
                        let species = hash(id + 93, seed) * weight + hash(pair + 93, seed) * (1 - weight)
                        let roundness = options.scene == .hills ? 1.0 : (photo ? smooth(0.60, 0.95, species) : 0.0)
                        let crown = sqrt(max(0.0, 7 * t * (0.70 - t)))
                        let profile = sqrt(t) * (1 - roundness) + crown * roundness
                        let needles = photo ? (noise(dx * 865, y * 957, seed) - 0.5) * 0.35 : 0.0
                        let spread = min(0.024 + roundness * 0.007, height * 0.56)
                        var width = min(0.031, spread * profile * (0.32 + 0.5 * limb + 0.34 * tuft + needles))
                        if photo {
                            let branch = noise(dx * 84, y * 71 - abs(dx) * 69, seed + id)
                            let twig = noise(dx * 422, y * 569, seed + id)
                            let radial = 0.19 + branch * 0.93 + (twig - 0.5) * 0.68
                            width = min(0.03, width * (radial + roundness * 0.17))
                        }
                        if abs(dx) < (photo ? min(0.0023, height * 0.024) * (0.36 + roundness) * t : 0.0023 * roundness) {
                            color = SIMD3(0.13, 0.085, 0.046)
                        }
                        if abs(dx) < width {
                            let side = dx / width * (originX < 0.5 ? -1.0 : 1.0)
                            let lit = smooth(0.46, 1.0, tuft * 0.57 + limb * 0.43 + side * 0.23)
                            color = SIMD3(0.032, 0.095, 0.083) + SIMD3(0.16, 0.22, 0.10) * lit
                            color += SIMD3(repeating: hash(id + 82, seed) * 0.052)
                            if photo || options.scene == .hills {
                                color += SIMD3(0.19, 0.13, -0.01) * species * (0.21 + lit) + SIMD3(repeating: needles * 0.24)
                                if photo {
                                    let shade = noise(groveX * 62, y * 80, seed + id)
                                    let edge = smooth(0.48, 0.92, lit + shade * 0.54)
                                    color *= 0.52 + shade * 0.56
                                    color += SIMD3(0.18, 0.15, 0.063) * edge
                                }
                            }
                        }
                    }
                }
            }
        }
        if photo {
            let contrast = time == .night ? 1.03 : 1.14
            color = color * contrast - SIMD3(repeating: 0.30 * (contrast - 1))
            if options.showSun && time != .night {
                let glow = exp(-sqrt(sunDistance * sunDistance * 2 + (y - sunY) * (y - sunY)) * 8)
                color += SIMD3(1.0, 0.77, 0.43) * (glow * (time == .day ? 0.18 : 0.45))
            }
        } else if !simple {
            // Narrow, overlapping pigment marks follow the canvas rather than screen pixels.
            let sweep = field(px * 17, y * 23, seed + 5, balance, 0) - 0.5
            let dab = field(px * 89, y * 260 + sweep * 5, seed + 21, balance, y * 34)
            let bristle = field(px * 164, y * 540 + sweep * 9, seed + 37, balance, -y * 31)
            let pigment = (smooth(0.26, 0.74, dab) - 0.5) * 0.55 + (bristle - 0.5) * 0.8
            color += color * (pigment * (0.061 + 0.085 * detail))
        }
        // The entire land and water surface receives the same ambient illumination.
        let ground = photo && time == .night ? smooth(0.09, 0.26, y) : smooth(0.30, 0.50, y)
        switch time {
        case .day: break
        case .sunrise: color = mix(color, color * SIMD3(1.12, 0.88, 0.76), ground * 0.55)
        case .sunset: color = mix(color, color * SIMD3(1.18, 0.76, 0.60), ground * 0.65)
        case .night: color = mix(color, color * SIMD3(0.20, 0.27, 0.43), ground * 0.90)
        }
        return PatternSample(value: input.value, color: color)
    }
}
