import Foundation

struct WallpaperComposition: Codable, Equatable, Sendable {
    var generatorID: String
    var gradient: GradientWallpaper
    var shapeSelection: GradientShapeSelection
    // Keep layouts saved by earlier editors readable.
    var framing: ArtworkTransform
    var adjustments: WallpaperAdjustments
    var exportSize: WallpaperSize
    var exportFormat: WallpaperFormat

    init(gradient: GradientWallpaper, shapeSelection: GradientShapeSelection = .random,
         framing: ArtworkTransform = ArtworkTransform(), adjustments: WallpaperAdjustments = WallpaperAdjustments(),
         generatorID: String = GradientGenerator.id, exportSize: WallpaperSize = WallpaperCanvas.size,
         exportFormat: WallpaperFormat = .png) {
        self.generatorID = generatorID
        self.gradient = gradient
        self.shapeSelection = shapeSelection
        self.framing = framing
        self.adjustments = adjustments
        self.exportSize = exportSize
        self.exportFormat = exportFormat
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        generatorID = try values.decodeIfPresent(String.self, forKey: .generatorID) ?? GradientGenerator.id
        gradient = try values.decode(GradientWallpaper.self, forKey: .gradient)
        shapeSelection = try values.decode(GradientShapeSelection.self, forKey: .shapeSelection)
        framing = try values.decode(ArtworkTransform.self, forKey: .framing)
        adjustments = try values.decode(WallpaperAdjustments.self, forKey: .adjustments)
        exportSize = try values.decodeIfPresent(WallpaperSize.self, forKey: .exportSize) ?? WallpaperCanvas.size
        exportFormat = try values.decodeIfPresent(WallpaperFormat.self, forKey: .exportFormat) ?? .png
    }

    static func fresh(selection: GradientShapeSelection = .random) -> Self {
        Self(gradient: GradientGenerator.generate(seed: UInt64.random(in: .min ... .max), selection: selection),
             shapeSelection: selection)
    }

    mutating func selectShape(_ selection: GradientShapeSelection) {
        guard selection != shapeSelection else { return }
        shapeSelection = selection
        let generated = GradientGenerator.generate(seed: gradient.seed, selection: selection).geometry
        if gradient.geometry.shape != generated.shape { gradient.geometry = generated }
    }

    var isValid: Bool {
        !generatorID.isEmpty && exportSize.isValid && gradient.isValid && framing.isValid && WallpaperAdjustment.allCases.allSatisfy {
            $0.range.contains(adjustments[$0])
        } && (shapeSelection.shape == nil || shapeSelection.shape == gradient.geometry.shape)
    }
}

enum WallpaperAdjustment: String, CaseIterable, Codable, Sendable {
    case brightness
    case saturation
    case grain

    var range: ClosedRange<Double> { self == .grain ? 0...100 : -100...100 }
}

struct WallpaperAdjustments: Codable, Equatable, Sendable {
    var brightness = 0.0
    var saturation = 0.0
    var grain = 0.0
    var locks: Set<WallpaperAdjustment> = []

    subscript(key: WallpaperAdjustment) -> Double {
        get {
            switch key {
            case .brightness: brightness
            case .saturation: saturation
            case .grain: grain
            }
        }
        set {
            switch key {
            case .brightness: brightness = newValue
            case .saturation: saturation = newValue
            case .grain: grain = newValue
            }
        }
    }
}

struct ArtworkTransform: Codable, Equatable, Sendable {
    static let offsetRange = -2.0...2.0
    static let scaleRange = 0.25...4.0
    static let rotationRange = -180.0...180.0

    var x = 0.0
    var y = 0.0
    var scale = 1.0
    var rotation = 0.0

    var isValid: Bool {
        Self.offsetRange.contains(x) && Self.offsetRange.contains(y) &&
        Self.scaleRange.contains(scale) && Self.rotationRange.contains(rotation)
    }

    func mapping(aspect: Double) -> ArtworkMapping {
        ArtworkMapping(transform: self, aspect: aspect)
    }
}

// Rotations use the physical canvas aspect so circles stay round.
struct ArtworkMapping {
    private let transform: ArtworkTransform
    private let aspect: Double
    private let cosine: Double
    private let sine: Double

    init(transform: ArtworkTransform, aspect: Double) {
        self.transform = transform
        self.aspect = aspect
        let radians = transform.rotation * .pi / 180
        cosine = cos(radians)
        sine = sin(radians)
    }

    func canvasPoint(_ artwork: GradientPoint) -> GradientPoint {
        let x = (artwork.x - 0.5) * aspect * transform.scale
        let y = (artwork.y - 0.5) * transform.scale
        return GradientPoint(x: (x * cosine - y * sine) / aspect + 0.5 + transform.x,
                             y: x * sine + y * cosine + 0.5 + transform.y)
    }

    func artworkPoint(_ canvas: GradientPoint) -> GradientPoint {
        let x = (canvas.x - 0.5 - transform.x) * aspect
        let y = canvas.y - 0.5 - transform.y
        return GradientPoint(x: (x * cosine + y * sine) / (aspect * transform.scale) + 0.5,
                             y: (y * cosine - x * sine) / transform.scale + 0.5)
    }
}

extension ClosedRange where Bound == Double {
    func clamping(_ value: Double) -> Double { Swift.min(Swift.max(value, lowerBound), upperBound) }
}
