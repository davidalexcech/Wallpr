import Foundation

enum PrismStyle: String, CaseIterable, Codable, Sendable {
    case waves, hypernova, wavyLines
    var title: String { self == .wavyLines ? "Wavy Lines" : rawValue.capitalized }

    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        if raw == "crystals" || raw == "blobs" { self = .waves }
        else if let value = Self(rawValue: raw) { self = value }
        else { throw DecodingError.dataCorruptedError(in: try decoder.singleValueContainer(), debugDescription: "Unknown Prism style") }
    }
}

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

enum MagneticStyle: String, CaseIterable, Codable, Sendable {
    case filaments, ribbons, contours, glow
    var title: String { rawValue.capitalized }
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
    var prismStyle: PrismStyle = .waves
    var magneticStyle: MagneticStyle = .filaments
    var deviceFittings = DeviceFittings()
    var brushStrokes: [BrushStroke]
    var objects: [WallpaperObject]?

    init(gradient: GradientWallpaper, shapeSelection: GradientShapeSelection = .random,
         framing: ArtworkTransform = ArtworkTransform(), adjustments: WallpaperAdjustments = WallpaperAdjustments(),
         generatorID: String = GradientGenerator.id, exportSize: WallpaperSize = WallpaperCanvas.size,
         exportFormat: WallpaperFormat = .png, warp: ArtworkWarp = ArtworkWarp(), extraWarps: [ArtworkWarp] = [],
         waveStyle: WaveStyle = .flowing, contourStyle: ContourStyle = .flowing, brushStrokes: [BrushStroke] = [],
         objects: [WallpaperObject]? = nil) {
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
        self.brushStrokes = brushStrokes
        self.objects = objects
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
        prismStyle = try values.decodeIfPresent(PrismStyle.self, forKey: .prismStyle) ?? .waves
        magneticStyle = try values.decodeIfPresent(MagneticStyle.self, forKey: .magneticStyle) ?? .filaments
        deviceFittings = try values.decodeIfPresent(DeviceFittings.self, forKey: .deviceFittings) ?? DeviceFittings()
        brushStrokes = try values.decodeIfPresent([BrushStroke].self, forKey: .brushStrokes) ?? []
        let decodedObjects = try values.decodeIfPresent([WallpaperObject].self, forKey: .objects)
        objects = generatorID == WallpaperGeneration.prismsID ? nil : decodedObjects?.filter { $0.kind != .removedPrism }
    }

    static func fresh(selection: GradientShapeSelection = .random) -> Self {
        let seed = UInt64.random(in: .min ... .max)
        var defaults = WallpaperAdjustments()
        defaults.tone = .default
        defaults.toneIsPaletteFilter = true
        defaults.grainUsesExpandedRange = true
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
        extraWarps.count <= 7 && extraWarps.allSatisfy(\.isValid) && brushStrokes.count <= 24 &&
        brushStrokes.allSatisfy(\.isValid) && Set(brushStrokes.map(\.id)).count == brushStrokes.count &&
        (objects == nil || (objects!.count <= 24 && objects!.allSatisfy(\.isValid) &&
         Set(objects!.map(\.id)).count == objects!.count)) && WallpaperAdjustment.allCases.allSatisfy {
            ($0 == .complexity && WallpaperGeneration.isSpace(generatorID) ? 0...200 : $0.range).contains(adjustments[$0])
        } && deviceFittings.isValid && (0...80).contains(adjustments.glassPanes) && (shapeSelection.shape == nil || shapeSelection.shape == gradient.geometry.shape)
    }

    mutating func setSymmetry(_ value: Double) {
        let delta = (value - adjustments.symmetry) / 100
        if delta != 0, let count = objects?.count {
            let phase = Double(gradient.seed % 10_000) / 10_000 * 2 * Double.pi
            for index in 0..<count {
                guard let object = objects?[index] else { continue }
                if object.kind == .glassArc {
                    let before = Self.glassCenter(index: object.variant, seed: gradient.seed, symmetry: adjustments.symmetry)
                    let after = Self.glassCenter(index: object.variant, seed: gradient.seed, symmetry: value)
                    objects?[index].center.x = (-2...3).clamping(object.center.x + after.x - before.x)
                    objects?[index].center.y = (-2...3).clamping(object.center.y + after.y - before.y)
                } else if object.kind == .planet && object.planetModel != nil {
                    let before = Self.planetCenter(index: index, seed: gradient.seed, symmetry: adjustments.symmetry)
                    let after = Self.planetCenter(index: index, seed: gradient.seed, symmetry: value)
                    objects?[index].center.x = (-2...3).clamping(object.center.x + after.x - before.x)
                    objects?[index].center.y = (-2...3).clamping(object.center.y + after.y - before.y)
                } else if object.kind == .magneticPole {
                    let sign = object.variant % 2 == 0 ? 1.0 : -1.0
                    objects?[index].center.y = (-2...3).clamping(object.center.y - sign * delta * 0.18 * sin(phase))
                }
            }
        }
        adjustments.symmetry = value
    }

    static func glassCenter(index: Int, seed: UInt64, symmetry: Double) -> GradientPoint {
        let i = Double(index), spread = 1 - symmetry / 100
        let phase = Double(seed % 10_000) / 10_000 * 2 * Double.pi
        let x = (i - 7.5) * 0.09 + spread * 0.23 * sin(phase * 1.3 + i * 2.4)
        let y = (i - 7.5) * 0.055 + spread * 0.20 * cos(phase * 0.8 + i * 1.7)
        return GradientPoint(x: 0.5 + x / WallpaperCanvas.aspect, y: 0.5 + y)
    }

    static func planetCenter(index: Int, seed: UInt64, symmetry: Double) -> GradientPoint {
        let phase = Double(seed % 10_000) / 10_000 * 2 * Double.pi
        let offset = index == 0 ? 0.0 : (index % 2 == 1 ? -1.0 : 1.0)
        let spread = 1 - symmetry / 100
        return GradientPoint(x: 0.5 + offset * 0.28 + spread * 0.08 * sin(phase + Double(index) * 2),
                             y: 0.5 + spread * 0.22 * sin(phase * 0.7 + Double(index) * 2.3))
    }

    mutating func setPrismStyle(_ style: PrismStyle) {
        guard prismStyle != style else { return }
        prismStyle = style
        objects = nil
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

enum WallpaperObjectKind: String, Codable, Sendable {
    case glassArc, planet, earth, aurora, magneticPole, paperLayer, removedPrism

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        if raw == "prismCrystal" || raw == "prismBlob" { self = .removedPrism }
        else if let value = Self(rawValue: raw) { self = value }
        else { throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown object kind") }
    }
    var title: String {
        switch self {
        case .glassArc: "Glass Arc"
        case .planet: "Planet"
        case .earth: "Earth"
        case .aurora: "Aurora Curtain"
        case .magneticPole: "Magnetic Pole"
        case .paperLayer: "Paper Layer"
        case .removedPrism: "Removed Prism Object"
        }
    }
}

enum PlanetModel: String, CaseIterable, Codable, Sendable {
    case mercury, venus, earth, mars, jupiter, saturn, uranus, neptune
    var title: String { rawValue.capitalized }
}

struct WallpaperObject: Identifiable, Codable, Equatable, Sendable {
    var id = UUID()
    var kind: WallpaperObjectKind
    var center: GradientPoint
    var radius: Double
    var rotation = 0.0
    var variant = 0
    var isVisible = true
    // Optional fields keep pre-1.4 objects decodable without changing their identities.
    var planetModel: PlanetModel? = nil
    var surfaceRotation: Double? = nil

    var isValid: Bool {
        (-2...3).contains(center.x) && (-2...3).contains(center.y) &&
        (0.02...1).contains(radius) && (-180...180).contains(rotation) && (0...23).contains(variant) &&
        (surfaceRotation == nil || (-180...180).contains(surfaceRotation!))
    }

    static func generated(for generator: String, seed: UInt64, symmetry: Double, creationComplexity: Double? = nil) -> [WallpaperObject]? {
        let phase = Double(seed % 10_000) / 10_000 * 2 * Double.pi
        if generator == WallpaperGeneration.magneticFieldsID {
            let skew = (1 - symmetry / 100) * 0.18 * sin(phase)
            return (0..<2).map { index in
                let x = index == 0 ? -0.3 : 0.3
                let y = index == 0 ? skew : -skew
                var item = WallpaperObject(kind: .magneticPole,
                    center: GradientPoint(x: 0.5 + x / WallpaperCanvas.aspect, y: 0.5 + y),
                    radius: 0.1, variant: index)
                item.id = stableID(seed: seed, namespace: 5, index: index)
                return item
            }
        }
        if generator == WallpaperGeneration.auroraID {
            return (0..<2).map { index in
                var item = WallpaperObject(kind: .aurora, center: GradientPoint(x: 0.5, y: 0.5),
                                           radius: 0.5, variant: index)
                item.id = stableID(seed: seed, namespace: 4, index: index)
                return item
            }
        }
        if generator == WallpaperGeneration.glassArcsID {
            return (0..<16).map { index in
                let i = Double(index)
                let center = WallpaperComposition.glassCenter(index: index, seed: seed, symmetry: symmetry)
                var item = WallpaperObject(kind: .glassArc, center: center,
                                           radius: 0.20 + i * 0.042, variant: index)
                item.id = stableID(seed: seed, namespace: 1, index: index)
                item.rotation = 35 * sin(phase + i * 1.9)
                return item
            }
        }
        if generator == WallpaperGeneration.layeredPaperID {
            return (0..<14).map { index in
                let angle = phase - .pi
                let offset = 0.035 + Double(index) * 0.0715 - 0.5
                var item = WallpaperObject(kind: .paperLayer,
                    center: GradientPoint(x: 0.5 - sin(angle) * offset / WallpaperCanvas.aspect,
                                          y: 0.5 + cos(angle) * offset), radius: 0.32, variant: index)
                item.rotation = angle * 180 / .pi
                item.id = stableID(seed: seed, namespace: 6, index: index)
                return item
            }
        }
        if generator == WallpaperGeneration.planetsID {
            // Legacy compositions without stored objects keep their original seed-based layout.
            let count: Int
            if let creationComplexity {
                count = 1 + (creationComplexity >= 43 ? 1 : 0) +
                    (creationComplexity >= 79 && seed % 3 == 0 ? 1 : 0)
            } else {
                count = 1 + Int(seed % 3)
            }
            return (0..<count).map { index in
                var item = WallpaperObject(kind: .planet, center: WallpaperComposition.planetCenter(index: index, seed: seed, symmetry: symmetry),
                                           radius: index == 1 || count == 1 ? 0.22 : 0.14, variant: index)
                item.id = stableID(seed: seed, namespace: 2, index: index)
                item.planetModel = PlanetModel.allCases[Int((seed &+ (UInt64(index) &* 3)) % UInt64(PlanetModel.allCases.count))]
                item.surfaceRotation = Double((seed >> (index * 8)) % 360) - 180
                return item
            }
        }
        if generator == WallpaperGeneration.earthID {
            var item = WallpaperObject(kind: .earth, center: GradientPoint(x: 0.5, y: 0.5), radius: 0.32)
            item.id = stableID(seed: seed, namespace: 3, index: 0)
            item.surfaceRotation = Double(seed % 10_000) / 10_000 * 360 - 180
            return [item]
        }
        return nil
    }

    private static func stableID(seed: UInt64, namespace: UInt8, index: Int) -> UUID {
        UUID(uuid: (UInt8(truncatingIfNeeded: seed >> 56), UInt8(truncatingIfNeeded: seed >> 48),
                    UInt8(truncatingIfNeeded: seed >> 40), UInt8(truncatingIfNeeded: seed >> 32),
                    UInt8(truncatingIfNeeded: seed >> 24), UInt8(truncatingIfNeeded: seed >> 16),
                    UInt8(truncatingIfNeeded: seed >> 8), UInt8(truncatingIfNeeded: seed),
                    0x80, namespace, UInt8(index), 0x57, 0x41, 0x4c, 0x4c, 0x50))
    }
}

struct BrushDab: Codable, Equatable, Sendable {
    var center: GradientPoint
    var dx: Double
    var dy: Double

    var isValid: Bool {
        (0...1).contains(center.x) && (0...1).contains(center.y) &&
        (-1...1).contains(dx) && (-1...1).contains(dy)
    }
}

struct BrushStroke: Identifiable, Codable, Equatable, Sendable {
    var id = UUID()
    var radius = 0.10
    var strength = 1.0
    var dabs: [BrushDab] = []

    var isValid: Bool {
        (0.02...0.25).contains(radius) && (0...2).contains(strength) &&
        dabs.count <= 128 && dabs.allSatisfy(\.isValid)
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

/// Independent device adjustments are composed after the shared artwork transform.
struct DeviceFittings: Codable, Equatable, Sendable {
    var mac = ArtworkTransform()
    var iPhone = ArtworkTransform()
    var iPad = ArtworkTransform()

    subscript(device: WallpaperDevice) -> ArtworkTransform {
        get {
            switch device {
            case .mac: mac
            case .iPhone: iPhone
            case .iPadPortrait, .iPadLandscape: iPad
            }
        }
        set {
            switch device {
            case .mac: mac = newValue
            case .iPhone: iPhone = newValue
            case .iPadPortrait, .iPadLandscape: iPad = newValue
            }
        }
    }
    var isValid: Bool { mac.isValid && iPhone.isValid && iPad.isValid }
}

extension WallpaperComposition {
    func fitted(for device: WallpaperDevice) -> WallpaperComposition {
        var result = self
        let fit = deviceFittings[device]
        let angle = fit.rotation * .pi / 180
        let cosine = cos(angle), sine = sin(angle)
        result.framing.x = ArtworkTransform.offsetRange.clamping(fit.x + fit.scale * (framing.x * cosine - framing.y * sine))
        result.framing.y = ArtworkTransform.offsetRange.clamping(fit.y + fit.scale * (framing.x * sine + framing.y * cosine))
        result.framing.scale = ArtworkTransform.scaleRange.clamping(fit.scale * framing.scale)
        var rotation = (framing.rotation + fit.rotation).truncatingRemainder(dividingBy: 360)
        if rotation > 180 { rotation -= 360 }
        if rotation < -180 { rotation += 360 }
        result.framing.rotation = rotation
        return result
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

enum WallpaperTone: String, CaseIterable, Codable, Sendable {
    // The original Dark spelling stays associated with the previous rendering.
    case `default` = "dark"
    case dark = "darkened"
    case light
    case oled

    var title: String {
        switch self {
        case .default: "Default"
        case .dark: "Dark"
        case .light: "Light"
        case .oled: "OLED"
        }
    }
}

struct WallpaperAdjustments: Codable, Equatable, Sendable {
    var brightness = 0.0
    var saturation = 0.0
    var grain = 0.0
    // Older archives keep their original grain response until the slider is edited.
    var grainUsesExpandedRange = false
    var grainAmount: Double { grain * (grainUsesExpandedRange ? 0.28 + 0.012 * grain : 0.28) }
    var locks: Set<WallpaperAdjustment> = []
    var complexity = 0.0
    var blur = 0.0
    var symmetry = 0.0
    // nil retains the appearance of a previously saved brightness value.
    var tone: WallpaperTone? = nil
    // Missing in older archives, where tone was a rendering effect.
    var toneIsPaletteFilter = false
    var glassPanes: Double = 0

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
        grainUsesExpandedRange = try values.decodeIfPresent(Bool.self, forKey: .grainUsesExpandedRange) ?? false
        locks = try values.decodeIfPresent(Set<WallpaperAdjustment>.self, forKey: .locks) ?? []
        complexity = try values.decodeIfPresent(Double.self, forKey: .complexity) ?? 0
        blur = try values.decodeIfPresent(Double.self, forKey: .blur) ?? 0
        symmetry = try values.decodeIfPresent(Double.self, forKey: .symmetry) ?? 0
        tone = try values.decodeIfPresent(WallpaperTone.self, forKey: .tone)
        toneIsPaletteFilter = try values.decodeIfPresent(Bool.self, forKey: .toneIsPaletteFilter) ?? false
        glassPanes = try values.decodeIfPresent(Double.self, forKey: .glassPanes) ?? 0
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
