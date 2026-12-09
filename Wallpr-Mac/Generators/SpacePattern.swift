import Foundation

enum SpacePattern {
    static func sample(_ input: PatternInput, _ context: PatternContext, isPlanets: Bool, isEarth: Bool) -> PatternSample {
        let point = input.point
        let wallpaper = context.wallpaper
        let phase = context.phase
        let complexity = context.complexity
        let symmetry = context.symmetry
        var value = input.value
        let highlight = 0.0
        var shadow = 0.0
        var spaceLight = 0.0
        let x = (point.x - 0.5) * WallpaperCanvas.aspect
        let y = point.y - 0.5
        let band = y + (1 - symmetry) * (0.22 * x + 0.08 * sin(x * 4 + phase))
        let nebula = exp(-band * band * 18) * (0.12 + 0.10 * complexity)
        value = 0.2 + 0.35 * value + nebula
        shadow = 0.76 - nebula
        spaceLight = starLight(x: x, y: y, seed: wallpaper.seed, complexity: complexity)
        if let objects = context.objects {
            for layer in objects where layer.object.kind == .planet || layer.object.kind == .earth {
                let (localX, localY) = layer.local(point)
                let dx = localX / layer.object.radius
                let dy = localY / layer.object.radius
                let distance = hypot(dx, dy)
                if distance < 1 {
                    let z = sqrt(max(0, 1 - distance * distance))
                    if layer.object.kind == .earth {
                        let illumination = max(0.12, min(1, 0.35 + 0.65 * (z * 0.8 - dx * 0.5 - dy * 0.3)))
                        let longitude = atan2(dx, max(0.001, z)) + phase
                        let latitude = asin((-1...1).clamping(dy))
                        let terrain = sin(longitude * 3 + sin(latitude * 5)) +
                            0.55 * sin(longitude * 7 - latitude * 8) + 0.3 * cos(longitude * 13 + latitude * 11)
                        let land = terrain > 0.42 ? 1.0 : 0.0
                        let clouds = max(0, sin(longitude * 12 + sin(latitude * 9) * 2 + phase) - 0.72)
                        value = 0.18 + 0.48 * land + 0.18 * abs(latitude) / (.pi / 2)
                        shadow = 1 - illumination * (0.68 + 0.22 * z)
                        spaceLight = clouds * illumination * 0.5
                    } else if layer.object.variant == 0 {
                        let illumination = max(0.12, min(1, 0.35 + 0.65 * (z * 0.8 - dx * 0.5 - dy * 0.3)))
                        let bands = sin(dy * (15 + 10 * complexity) + 2 * sin(dx * 5 + phase))
                        value = 0.35 + 0.24 * bands + 0.18 * value
                        shadow = 1 - illumination * 0.85
                        spaceLight = 0
                    } else {
                        value = 0.35 + 0.18 * sin(dy * 12 + phase + Double(layer.object.variant)) + 0.12 * value
                        shadow = 1 - max(0.1, min(0.9, 0.25 + 0.6 * z - 0.3 * dx))
                        spaceLight = 0
                    }
                } else if layer.object.kind == .earth {
                    spaceLight += exp(-abs(distance - 1) * 28) * 0.22
                } else if layer.object.variant == 0 {
                    let ring = abs(dy + 0.18 * dx)
                    if abs(dx) < 1.65 && ring < 0.10 {
                        spaceLight += (1 - ring / 0.10) * 0.25
                    }
                }
            }
            return PatternSample(value: value, highlight: highlight, shadow: shadow, spaceLight: spaceLight)
        }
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
        return PatternSample(value: value, highlight: highlight, shadow: shadow, spaceLight: spaceLight)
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

}
