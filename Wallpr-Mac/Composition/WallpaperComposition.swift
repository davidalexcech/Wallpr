import Foundation

enum WaveStyle: String, CaseIterable, Codable, Sendable {
    case flowing, soft, layered
    var title: String {
        switch self {
        case .flowing: "Flowing"
        case .soft: "Soft"
        case .layered: "Layered"
        }
    }
}

enum ContourStyle: String, CaseIterable, Codable, Sendable {
    case flowing
    case layered = "bands"
    // Keep the original value so existing version 11 archives retain their style.
    case legacyLayered = "layered"

    var title: String {
        switch self {
        case .flowing: "Flowing"
        case .layered: "Layered"
        case .legacyLayered: "Layered (Legacy)"
        }
    }
}

struct WallpaperComposition: Codable, Equatable, Sendable {
    var generatorID: String
    var gradient: GradientWallpaper
    var shapeSelection: GradientShapeSelection
    // Keep layouts saved by earlier editors readable.
    var framing: ArtworkTransform
    var adjustments: WallpaperAdjustments
    var exportSize: WallpaperSize
    var exportFormat: WallpaperFormat
    var warp: ArtworkWarp
    var extraWarps: [ArtworkWarp]
    var waveStyle: WaveStyle
    var contourStyle: ContourStyle

    init(gradient: GradientWallpaper, shapeSelection: GradientShapeSelection = .random,
         framing: ArtworkTransform = ArtworkTransform(), adjustments: WallpaperAdjustments = WallpaperAdjustments(),
         generatorID: String = GradientGenerator.id, exportSize: WallpaperSize = WallpaperCanvas.size,
         exportFormat: WallpaperFormat = .png, warp: ArtworkWarp = ArtworkWarp(), extraWarps: [ArtworkWarp] = [],
         waveStyle: WaveStyle = .flowing, contourStyle: ContourStyle = .flowing) {
        self.generatorID = generatorID
        self.gradient = gradient
        self.shapeSelection = shapeSelection
        self.framing = framing
        self.adjustments = adjustments
        self.exportSize = exportSize
        self.exportFormat = exportFormat
        self.warp = warp
        self.extraWarps = extraWarps
        self.waveStyle = waveStyle
        self.contourStyle = contourStyle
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
        warp = try values.decodeIfPresent(ArtworkWarp.self, forKey: .warp) ?? ArtworkWarp()
        extraWarps = try values.decodeIfPresent([ArtworkWarp].self, forKey: .extraWarps) ?? []
        waveStyle = try values.decodeIfPresent(WaveStyle.self, forKey: .waveStyle) ?? .flowing
        contourStyle = try values.decodeIfPresent(ContourStyle.self, forKey: .contourStyle) ?? .flowing
    }

    static func fresh(selection: GradientShapeSelection = .random) -> Self {
        let seed = UInt64.random(in: .min ... .max)
        var defaults = WallpaperAdjustments()
        defaults.tone = .dark
        return Self(gradient: GradientGenerator.generate(seed: seed, selection: selection),
                    shapeSelection: selection, adjustments: WallpaperGeneration.randomizedLook(seed: seed, preserving: defaults))
    }

    mutating func selectShape(_ selection: GradientShapeSelection) {
        guard selection != shapeSelection else { return }
        shapeSelection = selection
        let generated = GradientGenerator.generate(seed: gradient.seed, selection: selection).geometry
        if gradient.geometry.shape != generated.shape { gradient.geometry = generated }
    }

    var isValid: Bool {
        !generatorID.isEmpty && exportSize.isValid && gradient.isValid && framing.isValid && warp.isValid &&
        extraWarps.count <= 7 && extraWarps.allSatisfy(\.isValid) && WallpaperAdjustment.allCases.allSatisfy {
            $0.range.contains(adjustments[$0])
        } && (shapeSelection.shape == nil || shapeSelection.shape == gradient.geometry.shape)
    }

    var bends: [ArtworkWarp] { [warp] + extraWarps }

    mutating func setBend(_ bend: ArtworkWarp, at index: Int) {
        if index == 0 { warp = bend }
        else if extraWarps.indices.contains(index - 1) { extraWarps[index - 1] = bend }
    }

    mutating func removeBend(at index: Int) {
        if index == 0 {
            warp = extraWarps.isEmpty ? ArtworkWarp() : extraWarps.removeFirst()
        } else if extraWarps.indices.contains(index - 1) {
            extraWarps.remove(at: index - 1)
        }
    }
}

struct ArtworkWarp: Codable, Equatable, Sendable {
    var center = GradientPoint(x: 0.5, y: 0.5)
    var dx = 0.0
    var dy = 0.0

    var isValid: Bool {
        (0...1).contains(center.x) && (0...1).contains(center.y) &&
        (-0.5...0.5).contains(dx) && (-0.5...0.5).contains(dy)
    }
}

enum WallpaperAdjustment: String, CaseIterable, Codable, Sendable {
    case brightness
    case saturation
    case grain
    case complexity
    case blur
    case symmetry

    var range: ClosedRange<Double> { self == .brightness || self == .saturation ? -100...100 : 0...100 }
}

enum WallpaperTone: String, CaseIterable, Codable, Sendable { case dark, light }

struct WallpaperAdjustments: Codable, Equatable, Sendable {
    var brightness = 0.0
    var saturation = 0.0
    var grain = 0.0
    var locks: Set<WallpaperAdjustment> = []
    var complexity = 0.0
    var blur = 0.0
    var symmetry = 0.0
    // nil retains the appearance of a previously saved brightness value.
    var tone: WallpaperTone? = nil

    init(brightness: Double = 0, saturation: Double = 0, grain: Double = 0,
         locks: Set<WallpaperAdjustment> = [], complexity: Double = 0, blur: Double = 0, symmetry: Double = 0, tone: WallpaperTone? = nil) {
        self.brightness = brightness
        self.saturation = saturation
        self.grain = grain
        self.locks = locks
        self.complexity = complexity
        self.blur = blur
        self.symmetry = symmetry
        self.tone = tone
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        brightness = try values.decodeIfPresent(Double.self, forKey: .brightness) ?? 0
        saturation = try values.decodeIfPresent(Double.self, forKey: .saturation) ?? 0
        grain = try values.decodeIfPresent(Double.self, forKey: .grain) ?? 0
        locks = try values.decodeIfPresent(Set<WallpaperAdjustment>.self, forKey: .locks) ?? []
        complexity = try values.decodeIfPresent(Double.self, forKey: .complexity) ?? 0
        blur = try values.decodeIfPresent(Double.self, forKey: .blur) ?? 0
        symmetry = try values.decodeIfPresent(Double.self, forKey: .symmetry) ?? 0
        tone = try values.decodeIfPresent(WallpaperTone.self, forKey: .tone)
    }

    mutating func resetValues() {
        let defaults = WallpaperAdjustments()
        // Legacy brightness is represented by the Original tone, not an editable slider.
        for adjustment in WallpaperAdjustment.allCases where adjustment != .brightness {
            self[adjustment] = defaults[adjustment]
        }
    }

    subscript(key: WallpaperAdjustment) -> Double {
        get {
            switch key {
            case .brightness: brightness
            case .saturation: saturation
            case .grain: grain
            case .complexity: complexity
            case .blur: blur
            case .symmetry: symmetry
            }
        }
        set {
            switch key {
            case .brightness: brightness = newValue
            case .saturation: saturation = newValue
            case .grain: grain = newValue
            case .complexity: complexity = newValue
            case .blur: blur = newValue
            case .symmetry: symmetry = newValue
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
