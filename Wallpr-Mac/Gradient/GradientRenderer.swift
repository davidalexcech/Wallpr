import CoreGraphics
import Foundation

enum GradientRenderer {
    enum RenderError: Error {
        case invalidSize
        case imageCreationFailed
    }

    /// Rasterizes the viewport's center crop at the requested pixel resolution.
    /// Keep the viewport fixed when rendering a smaller preview of the same output.
    static func image(for wallpaper: GradientWallpaper, width: Int, height: Int,
                      framing: ArtworkTransform = ArtworkTransform(),
                      adjustments: WallpaperAdjustments = WallpaperAdjustments(),
                      viewport: WallpaperSize? = nil) throws -> CGImage {
        let viewport = viewport ?? WallpaperSize(width: width, height: height)
        let (rowBytes, rowOverflow) = width.multipliedReportingOverflow(by: 4)
        let (byteCount, imageOverflow) = rowBytes.multipliedReportingOverflow(by: height)
        guard width > 0, height > 0, viewport.isValid, !rowOverflow, !imageOverflow else {
            throw RenderError.invalidSize
        }

        let exposure = pow(2, adjustments.brightness / 100)
        let saturation = 1 + adjustments.saturation / 100
        let grain = adjustments.grain * 0.28
        let gradient = GradientRamp(stops: wallpaper.stops)
        let ramp = (0...4096).map { sample in
            let color = gradient.color(at: Double(sample) / 4096)
            let luminance = color.red * 0.2126 + color.green * 0.7152 + color.blue * 0.0722
            let value = SIMD3(color.red, color.green, color.blue)
            return (SIMD3(repeating: luminance) + (value - luminance) * saturation) * exposure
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
        let position: (Double, Double) -> Double = framing == ArtworkTransform() ? project : { x, y in
            let point = mapping.artworkPoint(GradientPoint(x: x / canvasWidth, y: y / canvasHeight))
            return project(point.x * canvasWidth, point.y * canvasHeight)
        }
        var pixels = Data(count: byteCount)
        try pixels.withUnsafeMutableBytes { rawBuffer in
            let buffer = rawBuffer.bindMemory(to: UInt8.self)
            for y in 0..<height {
                try Task.checkCancellation()
                let centerY = top + (Double(y) + 0.5) * stepY
                let noiseRow = wallpaper.seed ^ (UInt64(y) &* 0xBF58476D1CE4E5B9)
                var offset = y * rowBytes

                for x in 0..<width {
                    let centerX = left + (Double(x) + 0.5) * stepX
                    let value = position(centerX, centerY)
                    let sample = min(max(value, 0), 1) * last
                    let index = Int(sample)
                    let fraction = sample - Double(index)
                    let color = ramp[index] + (ramp[min(index + 1, ramp.count - 1)] - ramp[index]) * fraction
                    let noise = noise(x: x, row: noiseRow)
                    let dither = noise + grain * (noise - 0.5)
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
        return image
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
            let focus = min(width, height) * 0.13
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
