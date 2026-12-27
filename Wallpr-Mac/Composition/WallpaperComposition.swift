import Foundation

enum PrismStyle: String, CaseIterable, Codable, Sendable {
    case waves, hypernova, wavyLines
    var title: String { self == .wavyLines ? "Wavy Lines" : rawValue.capitalized }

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
    case layered

    var title: String {
        switch self {
        case .flowing: "Flowing"
        case .layered: "Layered"
        }
    }
}

enum StarfieldStyle: String, CaseIterable, Codable, Sendable {
    case starfield, nebula
    var title: String { rawValue.capitalized }
}

struct WallpaperComposition: Codable, Equatable, Sendable {
    var generatorID: String
    var gradient: GradientWallpaper
    var shapeSelection: GradientShapeSelection
    var framing: ArtworkTransform
    var adjustments: WallpaperAdjustments
    var exportSize: WallpaperSize
    var exportFormat: WallpaperFormat
    var waveStyle: WaveStyle
    var contourStyle: ContourStyle
    var prismStyle: PrismStyle = .waves
    var magneticStyle: MagneticStyle = .filaments
    var natureOptions: NatureOptions?
    var starfieldStyle: StarfieldStyle?
    var deviceFittings = DeviceFittings()
    var deviceLooks: DeviceLooks?
    var brushStrokes: [BrushStroke]
    var objects: [WallpaperObject]?
    var radiantCenter: GradientPoint?

    init(gradient: GradientWallpaper, shapeSelection: GradientShapeSelection = .random,
         framing: ArtworkTransform = ArtworkTransform(), adjustments: WallpaperAdjustments = WallpaperAdjustments(),
         generatorID: String = GradientGenerator.id, exportSize: WallpaperSize = WallpaperCanvas.size,
         exportFormat: WallpaperFormat = .png,
         waveStyle: WaveStyle = .flowing, contourStyle: ContourStyle = .flowing, brushStrokes: [BrushStroke] = [],
         objects: [WallpaperObject]? = nil) {
        self.generatorID = generatorID
        self.gradient = gradient
        self.shapeSelection = shapeSelection
        self.framing = framing
        self.adjustments = adjustments
        self.exportSize = exportSize
        self.exportFormat = exportFormat
        self.waveStyle = waveStyle
        self.contourStyle = contourStyle
        self.brushStrokes = brushStrokes
        self.objects = objects
    }


    static func fresh(selection: GradientShapeSelection = .random) -> Self {
        let seed = UInt64.random(in: .min ... .max)
        var defaults = WallpaperAdjustments()
        defaults.tone = .default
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
        guard !generatorID.isEmpty, exportSize.isValid, gradient.isValid, framing.isValid,
              radiantCenter?.isValid != false, brushStrokes.count <= 24, brushStrokes.allSatisfy(\.isValid),
              Set(brushStrokes.map(\.id)).count == brushStrokes.count,
              deviceFittings.isValid, deviceLooks?.isValid != false,
              adjustments.isValid(for: generatorID),
              shapeSelection.shape == nil || shapeSelection.shape == gradient.geometry.shape else { return false }
        if let objects {
            guard objects.count <= 24 else { return false }
            var ids = Set<UUID>()
            var models = Set<PlanetModel>()
            for object in objects {
                guard object.isValid, ids.insert(object.id).inserted else { return false }
                if object.kind == .planet || object.kind == .earth {
                    guard models.insert(object.kind == .earth ? .earth : object.planetModel).inserted else { return false }
                }
            }
        }
        return true
    }

    mutating func setSymmetry(_ value: Double) {
        let delta = (value - adjustments.symmetry) / 100
        if delta != 0, let count = objects?.count {
            let phase = Double(gradient.seed % 10_000) / 10_000 * 2 * Double.pi
            for index in 0..<count {
                guard let object = objects?[index] else { continue }
                if object.kind == .planet {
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

}

enum WallpaperObjectKind: String, Codable, Sendable {
    case planet, earth, aurora, magneticPole, paperLayer

    var title: String {
        switch self {
        case .planet: "Planet"
        case .earth: "Earth"
        case .aurora: "Aurora Curtain"
        case .magneticPole: "Magnetic Pole"
        case .paperLayer: "Paper Layer"
        }
    }
}

enum PlanetModel: String, CaseIterable, Codable, Sendable {
    case mercury, venus, earth, mars, jupiter, saturn, uranus, neptune, moon
    var relativeDiameter: Double {
        switch self {
        case .mercury: 0.383; case .venus: 0.949; case .earth: 1; case .mars: 0.532
        case .jupiter: 11.21; case .saturn: 9.45; case .uranus: 4.01; case .neptune: 3.88; case .moon: 0.273
        }
    }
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
    var planetModel: PlanetModel = .jupiter
    var surfaceRotation = 0.0

    var isValid: Bool {
        (-2...3).contains(center.x) && (-2...3).contains(center.y) &&
        (0.02...1).contains(radius) && (-180...180).contains(rotation) && (0...23).contains(variant) &&
        (-180...180).contains(surfaceRotation)
    }

    static func generated(for generator: String, seed: UInt64, symmetry: Double, creationComplexity: Double = 0) -> [WallpaperObject]? {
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
            let count = 1 + (creationComplexity >= 43 ? 1 : 0) +
                    (creationComplexity >= 79 && seed % 3 == 0 ? 1 : 0)
            let models = (0..<count).map { index in
                let planets = PlanetModel.allCases.filter { $0 != .moon }
                return planets[(Int(seed % UInt64(planets.count)) + index * 3) % planets.count]
            }
            let largest = models.map(\.relativeDiameter).max() ?? 1
            return (0..<count).map { index in
                // Preserve ordering while keeping the smallest bodies legible.
                let ratio = models[index].relativeDiameter / largest
                var item = WallpaperObject(kind: .planet, center: WallpaperComposition.planetCenter(index: index, seed: seed, symmetry: symmetry),
                                           radius: 0.22 * (ratio < 0.18 ? 0.15 + ratio / 0.18 * 0.03 : ratio), variant: index)
                item.id = stableID(seed: seed, namespace: 2, index: index)
                item.planetModel = models[index]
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


/// Independent device adjustments are composed after the shared artwork transform.
struct DeviceFittings: Codable, Equatable, Sendable {
    var mac = ArtworkTransform()
    var iPhone = ArtworkTransform()
    var iPad = ArtworkTransform()
    var iPadLandscape: ArtworkTransform?

    subscript(device: WallpaperDevice) -> ArtworkTransform {
        get {
            switch device {
            case .mac: mac
            case .iPhone: iPhone
            case .iPadPortrait: iPad
            case .iPadLandscape: iPadLandscape ?? iPad
            }
        }
        set {
            switch device {
            case .mac: mac = newValue
            case .iPhone: iPhone = newValue
            case .iPadPortrait: iPad = newValue
            case .iPadLandscape: iPadLandscape = newValue
            }
        }
    }
    var isValid: Bool { mac.isValid && iPhone.isValid && iPad.isValid && (iPadLandscape?.isValid ?? true) }
}

/// Each value inherits the shared look until explicitly changed for a viewport.
struct DeviceLook: Codable, Equatable, Sendable {
    var saturation: Double?
    var grain: Double?
    var complexity: Double?
    var blur: Double?
    var symmetry: Double?

    subscript(_ adjustment: WallpaperAdjustment) -> Double? {
        get {
            switch adjustment {
            case .saturation: saturation
            case .grain: grain
            case .complexity: complexity
            case .blur: blur
            case .symmetry: symmetry
            }
        }
        set {
            switch adjustment {
            case .saturation: saturation = newValue
            case .grain: grain = newValue
            case .complexity: complexity = newValue
            case .blur: blur = newValue
            case .symmetry: symmetry = newValue
            }
        }
    }
    var isValid: Bool {
        WallpaperAdjustment.allCases.allSatisfy { key in
            guard let value = self[key] else { return true }
            return (key == .complexity ? 0...200 : key.range).contains(value)
        }
    }
    var isEmpty: Bool { WallpaperAdjustment.allCases.allSatisfy { self[$0] == nil } }
}

struct DeviceLooks: Codable, Equatable, Sendable {
    var mac: DeviceLook?
    var iPhone: DeviceLook?
    var iPadPortrait: DeviceLook?
    var iPadLandscape: DeviceLook?

    subscript(_ device: WallpaperDevice) -> DeviceLook? {
        get {
            switch device {
            case .mac: mac
            case .iPhone: iPhone
            case .iPadPortrait: iPadPortrait
            case .iPadLandscape: iPadLandscape
            }
        }
        set {
            switch device {
            case .mac: mac = newValue
            case .iPhone: iPhone = newValue
            case .iPadPortrait: iPadPortrait = newValue
            case .iPadLandscape: iPadLandscape = newValue
            }
        }
    }
    var isValid: Bool { [mac, iPhone, iPadPortrait, iPadLandscape].allSatisfy { $0?.isValid ?? true } }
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
        if let look = deviceLooks?[device] {
            for key in WallpaperAdjustment.allCases {
                guard let value = look[key] else { continue }
                let effective = key == .complexity && !WallpaperGeneration.isSpace(generatorID) ? min(value, 100) : value
                if key == .symmetry { result.setSymmetry(effective) }
                else { result.adjustments[key] = effective }
            }
        }
        return result
    }
}

enum WallpaperAdjustment: String, CaseIterable, Codable, Sendable {
    case saturation
    case grain
    case complexity
    case blur
    case symmetry

    var range: ClosedRange<Double> { self == .saturation ? -100...100 : 0...100 }
}

enum WallpaperTone: String, CaseIterable, Codable, Sendable {
    case `default`
    case dark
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

enum WallpaperOverlay: String, CaseIterable, Codable, Sendable {
    case off, glassPanes, pixel

    var title: String {
        switch self {
        case .off: "Off"
        case .glassPanes: "Glass Panes"
        case .pixel: "Pixel"
        }
    }
}

struct WallpaperAdjustments: Codable, Equatable, Sendable {
    var saturation = 0.0
    var grain = 0.0
    var grainAmount: Double { grain * (0.28 + 0.012 * grain) }
    var locks: Set<WallpaperAdjustment> = []
    var complexity = 0.0
    var blur = 0.0
    var symmetry = 0.0
    var tone: WallpaperTone = .default
    var glassPanes: Double = 0
    // Optional keys preserve compatibility with previously saved compositions.
    var overlaySelection: WallpaperOverlay?
    var pixelIntensity: Double?

    var overlay: WallpaperOverlay {
        overlaySelection ?? (glassPanes >= 1 ? .glassPanes : .off)
    }

    mutating func selectOverlay(_ selection: WallpaperOverlay) {
        overlaySelection = selection
        if selection == .glassPanes && glassPanes < 1 { glassPanes = 20 }
        if selection == .pixel && pixelIntensity == nil { pixelIntensity = 45 }
    }

    init(saturation: Double = 0, grain: Double = 0,
         locks: Set<WallpaperAdjustment> = [], complexity: Double = 0, blur: Double = 0, symmetry: Double = 0, tone: WallpaperTone = .default) {
        self.saturation = saturation
        self.grain = grain
        self.locks = locks
        self.complexity = complexity
        self.blur = blur
        self.symmetry = symmetry
        self.tone = tone
    }


    func isValid(for generatorID: String) -> Bool {
        guard (0...80).contains(glassPanes), (0...100).contains(pixelIntensity ?? 0) else { return false }
        return WallpaperAdjustment.allCases.allSatisfy { key in
            let range = key == .complexity && WallpaperGeneration.isSpace(generatorID) ? 0...200 : key.range
            return range.contains(self[key])
        }
    }

    mutating func resetValues() {
        let defaults = WallpaperAdjustments()
        for adjustment in WallpaperAdjustment.allCases {
            self[adjustment] = defaults[adjustment]
        }
    }

    subscript(key: WallpaperAdjustment) -> Double {
        get {
            switch key {
            case .saturation: saturation
            case .grain: grain
            case .complexity: complexity
            case .blur: blur
            case .symmetry: symmetry
            }
        }
        set {
            switch key {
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
