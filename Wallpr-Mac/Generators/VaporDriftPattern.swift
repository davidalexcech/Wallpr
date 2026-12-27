import Foundation

/// Layered, vertically stretched pigment clouds in artwork coordinates.
enum VaporDriftPattern {
    @inline(__always) private static func hash(_ x: Int32, _ y: Int32, _ seed: UInt32) -> Double {
        var value = UInt32(bitPattern: x) &* 0x9E3779B9
        value ^= UInt32(bitPattern: y) &* 0x85EBCA6B
        value ^= seed &* 0xC2B2AE35
        value ^= value >> 16
        value = value &* 0x7FEB352D
        value ^= value >> 15
        value = value &* 0x846CA68B
        value ^= value >> 16
        return Double(value >> 8) / 16777216
    }

    @inline(__always) private static func noise(_ x: Double, _ y: Double, _ seed: UInt32) -> Double {
        let ix = floor(x), iy = floor(y)
        let fx = x - ix, fy = y - iy
        let u = fx * fx * (3 - 2 * fx), v = fy * fy * (3 - 2 * fy)
        let a = hash(Int32(ix), Int32(iy), seed), b = hash(Int32(ix) + 1, Int32(iy), seed)
        let c = hash(Int32(ix), Int32(iy) + 1, seed), d = hash(Int32(ix) + 1, Int32(iy) + 1, seed)
        return (a + (b - a) * u) * (1 - v) + (c + (d - c) * u) * v
    }

    @inline(__always) private static func field(_ x: Double, _ y: Double, _ seed: UInt32, _ detail: Double) -> Double {
        let driftX = noise(x * 2.4 + 8.1, y * 1.7 + 3.2, seed)
        let driftY = noise(x * 2.2 + 19.3, y * 1.9 + 12.4, seed &+ 13)
        let eddy = noise(x * 5.7 + 4.3, y * 3.1 + 6.7, seed &+ 23)
        let u = x + (driftX - 0.5) * 0.38 + (eddy - 0.5) * 0.13
        let v = y + (driftY - 0.5) * 0.20
        let broad = noise(u * 3.7 + 6.0, v * 2.1, seed &+ 37)
        let middle = noise(u * 7.4 + 12.0, v * 4.2, seed &+ 71)
        let fine = noise(u * 14.8 + 24.0, v * 8.4, seed &+ 103)
        let wisp = noise(u * 29.6 + 48.0, v * 16.8, seed &+ 137)
        let texture = broad * 0.46 + middle * 0.30 + fine * 0.17 + wisp * 0.07
        let plume = sin(u * 14 + broad * 4.5 + v * 1.5) * (0.035 + detail * 0.025)
        return (texture - 0.5) * (1.05 + detail * 0.25) + plume + (fine - 0.5) * detail * 0.18
    }

    static func sample(_ input: PatternInput, _ context: PatternContext) -> PatternSample {
        let x = input.point.x - 0.5, y = input.point.y
        let seed = UInt32(truncatingIfNeeded: context.wallpaper.seed)
        let natural = field(x * 1.7, y * 1.35, seed, context.complexity)
        let paired = context.symmetry > 0 ? field(-x * 1.7, y * 1.35, seed, context.complexity) : natural
        let texture = natural + (paired - natural) * context.symmetry * 0.35
        let background = (0...1).clamping(0.95 - y * 0.90)
        let fade = (0...1).clamping(background / 0.34)
        let smoothFade = fade * fade * (3 - 2 * fade)
        let raw = background + texture * (0.32 + 0.68 * smoothFade)
        let value: Double
        if raw < 0.1 { value = 0.1 * exp((raw - 0.1) / 0.1) }
        else if raw > 0.9 { value = 1 - 0.1 * exp((0.9 - raw) / 0.1) }
        else { value = raw }
        let light = max(0, value - 0.64) * 0.30
        let shade = max(0, 0.25 - value) * 0.38
        return PatternSample(value: value, highlight: light, shadow: shade)
    }
}
