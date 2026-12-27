import Foundation

/// Inputs shared by the built-in pattern samplers. Coordinates are normalized artwork space.
struct PatternInput {
    let point: GradientPoint
    let value: Double
}

/// Values fixed for one render, prepared once rather than once per pixel.
struct PatternContext {
    let wallpaper: GradientWallpaper
    let phase: Double
    let variation: SIMD4<Double>
    let marbleVortices: [SIMD4<Double>]
    let shapeCrop: SIMD4<Double>
    let glowParameters: AdaptiveGlowPattern.Parameters
    let spectralParameters: SpectralFlowPattern.Parameters
    let flareRotation: SIMD2<Double>
    let radiantCenter: GradientPoint
    let complexity: Double
    let symmetry: Double
    let stepX: Double
    let stepY: Double
    let canvasWidth: Double
    let canvasHeight: Double
    let waveStyle: WaveStyle
    let contourStyle: ContourStyle
    let prismStyle: PrismStyle
    let magneticStyle: MagneticStyle
    let natureOptions: NatureOptions
    let starfieldStyle: StarfieldStyle
    let prismOffset: Double
    let causticsFrequency: Double
    let causticsDistortion: Double
    let objects: [PatternObject]?
    let pairedAurora: Bool
}

struct PatternObject {
    let object: WallpaperObject
    let cosine: Double
    let sine: Double

    init(_ object: WallpaperObject) {
        self.object = object
        let angle = object.rotation * .pi / 180
        cosine = cos(angle)
        sine = sin(angle)
    }

    func local(_ point: GradientPoint) -> (Double, Double) {
        let x = (point.x - object.center.x) * WallpaperCanvas.aspect
        let y = point.y - object.center.y
        return (x * cosine + y * sine, y * cosine - x * sine)
    }
}

/// A palette position plus lighting contributions, composed by the shared renderer.
struct PatternSample {
    var value: Double
    var highlight: Double = 0
    var shadow: Double = 0
    var spaceLight: Double = 0
    var auroraGlow: Double = 0
    // Some effects have intrinsic colors rather than an editable palette.
    var color: SIMD3<Double>? = nil
}

typealias PatternSampler = @Sendable (PatternInput, PatternContext) -> PatternSample
