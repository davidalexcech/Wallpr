enum WallpaperGenerationAction {
    case newWallpaper
    case newColors
    case newVariation
    case flipColors
    case differentGenerator

    var title: String {
        switch self {
        case .newWallpaper: "New Wallpaper"
        case .newColors: "New Colors"
        case .newVariation: "New Variation"
        case .flipColors: "Flip Colors"
        case .differentGenerator: "Same Colors, Different Generator"
        }
    }
}

struct ColorCompatibleGenerator: Sendable {
    let id: String
    let accepts: @Sendable ([GradientColor]) -> Bool
    let generate: @Sendable (UInt64, [GradientStop]) -> GradientWallpaper
}

enum WallpaperGeneratorCategory: String, CaseIterable, Identifiable {
    case colorAndForm = "Color & Form"
    case liquidAndLight = "Liquid & Light"
    case structure = "Structure"
    case space = "Space"

    var id: String { rawValue }
}

/// One built-in generator's presentation, archive requirement, and pixel sampler.
/// IDs are persisted in saved compositions and must never be repurposed.
struct WallpaperGeneratorDefinition {
    let id: String
    let name: String
    let category: WallpaperGeneratorCategory
    let isBeta: Bool
    let minimumArchiveVersion: Int
    let sample: PatternSampler?
}

enum WallpaperGeneration {
    static let orbID = "orb"
    static let wavesID = "waves"
    static let contoursID = "contours"
    static let auroraID = "aurora"
    static let prismsID = "prisms"
    static let liquidInkID = "liquid-ink"
    static let causticsID = "caustics"
    static let liquidMetalID = "liquid-metal"
    static let dichroicFilmID = "dichroic-film"
    static let layeredPaperID = "layered-paper"
    static let magneticFieldsID = "magnetic-fields"
    static let glassArcsID = "glass-arcs"
    static let planetsID = "planets-and-stars"
    static let starfieldID = "starfield"
    static let earthID = "earth-from-orbit"

    static func isSpace(_ id: String) -> Bool { [planetsID, starfieldID, earthID].contains(id) }

    static func patternVariation(seed: UInt64) -> SIMD4<Double> {
        var random = SeededRandom(state: seed ^ 0xA0761D6478BD642F)
        return SIMD4(random.value(in: 0...1), random.value(in: 0...1),
                     random.value(in: 0...1), random.value(in: 0...1))
    }

    static func supportsGlassPanes(_ id: String) -> Bool {
        [GradientGenerator.id, wavesID, contoursID, auroraID, prismsID, liquidInkID,
         causticsID, liquidMetalID, layeredPaperID].contains(id)
    }

    static func usesEditablePalette(_ id: String) -> Bool {
        ![prismsID, dichroicFilmID, orbID, planetsID, starfieldID, earthID].contains(id)
    }
    static let definitions: [WallpaperGeneratorDefinition] = [
        .init(id: GradientGenerator.id, name: "Gradient", category: .colorAndForm, isBeta: false,
              minimumArchiveVersion: 1, sample: nil),
        .init(id: orbID, name: "Orb", category: .colorAndForm, isBeta: false,
              minimumArchiveVersion: 21, sample: OrbPattern.sample),
        .init(id: wavesID, name: "Waves", category: .colorAndForm, isBeta: false,
              minimumArchiveVersion: 2, sample: WavesPattern.sample),
        .init(id: contoursID, name: "Contours", category: .colorAndForm, isBeta: false,
              minimumArchiveVersion: 3, sample: ContoursPattern.sample),
        .init(id: auroraID, name: "Aurora", category: .liquidAndLight, isBeta: false,
              minimumArchiveVersion: 6, sample: AuroraPattern.sample),
        .init(id: prismsID, name: "Prisms", category: .liquidAndLight, isBeta: false,
              minimumArchiveVersion: 6, sample: PrismsPattern.sample),
        .init(id: liquidInkID, name: "Liquid Ink", category: .liquidAndLight, isBeta: false,
              minimumArchiveVersion: 6, sample: LiquidInkPattern.sample),
        .init(id: causticsID, name: "Light Caustics", category: .liquidAndLight, isBeta: false,
              minimumArchiveVersion: 6, sample: CausticsPattern.sample),
        .init(id: liquidMetalID, name: "Liquid Metal", category: .liquidAndLight, isBeta: false,
              minimumArchiveVersion: 7, sample: LiquidMetalPattern.sample),
        .init(id: dichroicFilmID, name: "Dichroic Film", category: .liquidAndLight, isBeta: false,
              minimumArchiveVersion: 7, sample: DichroicFilmPattern.sample),
        .init(id: layeredPaperID, name: "Layered Paper", category: .structure, isBeta: false,
              minimumArchiveVersion: 8, sample: LayeredPaperPattern.sample),
        .init(id: magneticFieldsID, name: "Magnetic Fields", category: .structure, isBeta: false,
              minimumArchiveVersion: 8, sample: MagneticFieldsPattern.sample),
        .init(id: glassArcsID, name: "Glass Arcs", category: .liquidAndLight, isBeta: false,
              minimumArchiveVersion: 9, sample: GlassArcsPattern.sample),
        .init(id: planetsID, name: "Planets & Stars", category: .space, isBeta: false,
              minimumArchiveVersion: 9, sample: { SpacePattern.sample($0, $1, isPlanets: true, isEarth: false) }),
        .init(id: starfieldID, name: "Starfield", category: .space, isBeta: false,
              minimumArchiveVersion: 9, sample: { SpacePattern.sample($0, $1, isPlanets: false, isEarth: false) }),
        .init(id: earthID, name: "Earth from Orbit", category: .space, isBeta: false,
              minimumArchiveVersion: 9, sample: { SpacePattern.sample($0, $1, isPlanets: false, isEarth: true) }),
    ]

    static let version6IDs = definitions.filter { $0.minimumArchiveVersion == 6 }.map(\.id)
    static let version7IDs = definitions.filter { $0.minimumArchiveVersion == 7 }.map(\.id)
    static let version8IDs = definitions.filter { $0.minimumArchiveVersion == 8 }.map(\.id)
    static let version9IDs = definitions.filter { $0.minimumArchiveVersion == 9 }.map(\.id)

    static let generators = definitions.map { definition in
        ColorCompatibleGenerator(id: definition.id, accepts: { $0.count >= 2 }, generate: { seed, stops in
            GradientGenerator.vary(stops: stops, seed: seed,
                                   selection: definition.id == GradientGenerator.id ? .random : .linear)
        })
    }

    static func definition(for id: String) -> WallpaperGeneratorDefinition? {
        definitions.first { $0.id == id }
    }

    static func name(for id: String) -> String { definition(for: id)?.name ?? "Gradient" }
    static func pattern(for id: String) -> PatternSampler? { definition(for: id)?.sample }

    static func switching(_ composition: WallpaperComposition, to id: String, seed: UInt64) -> WallpaperComposition? {
        guard id != composition.generatorID, let generator = generators.first(where: { $0.id == id }),
              generator.accepts(composition.gradient.stops.map(\.color)) else { return nil }
        var result = composition
        result.generatorID = id
        if !isSpace(id) { result.adjustments.complexity = min(result.adjustments.complexity, 100) }
        result.shapeSelection = .random
        result.gradient = generator.generate(seed, composition.gradient.stops)
        result.objects = WallpaperObject.generated(for: id, seed: seed, symmetry: result.adjustments.symmetry,
                                                   creationComplexity: result.adjustments.complexity)
        return result.isValid ? result : nil
    }

    /// Build inexpensive, deterministic candidates once per gallery round. Rendering
    /// is deferred until a card is visible; selecting a card uses this exact value.
    static func gallery(from composition: WallpaperComposition) -> [String: WallpaperComposition] {
        var result: [String: WallpaperComposition] = [composition.generatorID: composition]
        for definition in definitions where definition.id != composition.generatorID {
            var seed = composition.gradient.seed ^ 0xCBF29CE484222325
            for byte in definition.id.utf8 { seed = (seed ^ UInt64(byte)) &* 0x100000001B3 }
            if let candidate = switching(composition, to: definition.id, seed: seed) {
                result[definition.id] = candidate
            }
        }
        return result
    }

    static func canChangeGenerator(from composition: WallpaperComposition,
                                   using generators: [ColorCompatibleGenerator] = WallpaperGeneration.generators) -> Bool {
        !alternatives(to: composition, in: generators).isEmpty
    }

    static func result(of action: WallpaperGenerationAction, from composition: WallpaperComposition, seed: UInt64,
                       using generators: [ColorCompatibleGenerator] = WallpaperGeneration.generators) -> WallpaperComposition? {
        var result = composition
        switch action {
        case .newWallpaper:
            let isGradient = composition.generatorID == GradientGenerator.id
            let selection: GradientShapeSelection = isGradient ? composition.shapeSelection : .random
            let gradient = GradientGenerator.generate(seed: seed, selection: isGradient ? selection : .linear,
                                                      excluding: composition.gradient.stops.map(\.color),
                                                      tone: composition.adjustments.tone ?? .default)
            result = WallpaperComposition(gradient: gradient, shapeSelection: selection,
                                          adjustments: randomizedLook(seed: seed, preserving: composition.adjustments),
                                          generatorID: composition.generatorID,
                                          exportSize: composition.exportSize, exportFormat: composition.exportFormat,
                                          waveStyle: composition.waveStyle, contourStyle: composition.contourStyle)
        case .newColors:
            result.gradient = GradientGenerator.recolor(composition.gradient, seed: seed,
                                                          tone: composition.adjustments.tone ?? .default)
        case .newVariation:
            let isGradient = composition.generatorID == GradientGenerator.id
            if !isGradient { result.shapeSelection = .random }
            result.gradient = GradientGenerator.vary(stops: composition.gradient.stops, seed: seed,
                                                     selection: isGradient ? composition.shapeSelection : .linear)
        case .flipColors:
            result.gradient.flipColors()
        case .differentGenerator:
            let candidates = alternatives(to: composition, in: generators)
            guard !candidates.isEmpty else { return nil }
            var random = SeededRandom(state: seed)
            let target = candidates[random.index(count: candidates.count)]
            let gradient = target.generate(seed, composition.gradient.stops)
            guard gradient.stops.map(\.color) == composition.gradient.stops.map(\.color) else { return nil }
            result = WallpaperComposition(gradient: gradient,
                                          adjustments: randomizedLook(seed: seed, preserving: composition.adjustments),
                                          generatorID: target.id, exportSize: composition.exportSize,
                                          exportFormat: composition.exportFormat)
        }
        // A newly chosen palette already has its intended tone; never transform it again.
        if usesEditablePalette(result.generatorID) {
            switch action {
            case .newWallpaper, .newColors:
                result.adjustments.toneIsPaletteFilter = true
                if result.adjustments.tone == nil { result.adjustments.tone = .default }
            default: break
            }
        }
        if !isSpace(result.generatorID) { result.adjustments.complexity = min(result.adjustments.complexity, 100) }
        if case .newWallpaper = action {
            result.prismStyle = composition.prismStyle
            result.magneticStyle = composition.magneticStyle
            result.deviceFittings = composition.deviceFittings
        }
        switch action {
        case .newWallpaper, .newVariation, .differentGenerator:
            result.objects = WallpaperObject.generated(for: result.generatorID, seed: seed, symmetry: result.adjustments.symmetry,
                                                       creationComplexity: result.adjustments.complexity)
        case .newColors, .flipColors:
            break
        }
        return result.isValid ? result : nil
    }

    private static func alternatives(to composition: WallpaperComposition,
                                     in generators: [ColorCompatibleGenerator]) -> [ColorCompatibleGenerator] {
        let colors = composition.gradient.stops.map(\.color)
        return generators.filter { $0.id != composition.generatorID && $0.accepts(colors) }
    }

    static func randomizedLook(seed: UInt64, preserving previous: WallpaperAdjustments) -> WallpaperAdjustments {
        var random = SeededRandom(state: seed ^ 0xD1B54A32D192ED03)
        var adjustments = previous
        adjustments.grain = Double(random.index(count: 16))
        // Grain can brighten black pixels, so OLED starts clean unless locked.
        if previous.tone == .oled && !previous.locks.contains(.grain) { adjustments.grain = 0 }
        adjustments.complexity = Double(random.index(count: 71))
        adjustments.blur = Double(random.index(count: 36))
        adjustments.symmetry = Double(random.index(count: 101))
        for adjustment in previous.locks {
            adjustments[adjustment] = previous[adjustment]
        }
        return adjustments
    }
}
