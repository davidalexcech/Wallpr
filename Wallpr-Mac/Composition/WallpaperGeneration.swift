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
    case nature = "Nature"
    case inDevelopment = "In Development"

    var id: String { rawValue }
}

/// One built-in generator's presentation, archive requirement, and pixel sampler.
/// IDs are persisted in saved compositions and must never be repurposed.
struct WallpaperGeneratorDefinition: Sendable {
    let id: String
    let name: String
    let category: WallpaperGeneratorCategory
    let isBeta: Bool
    let sample: PatternSampler?
}

enum WallpaperGeneration {
    static let cosmicVeilID = "cosmic-veil"
    static let silkenCurrentID = "silken-current"
    static let chromaticWhirlID = "chromatic-whirl"
    static let luminousMistID = "luminous-mist"
    static let radiantCoreID = "radiant-core"
    static let vaporDriftID = "vapor-drift"
    static let spectralFlowID = "spectral-flow"
    static let opticalOrbitsID = "optical-orbits"
    static let fluidChromeID = "fluid-chrome"
    static let softHorizonID = "soft-horizon"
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
    static let planetsID = "planets-and-stars"
    static let starfieldID = "starfield"
    static let earthID = "earth-from-orbit"
    static let natureID = "nature-scenery"

    static func usesColorOnlyControls(_ id: String) -> Bool { [luminousMistID, opticalOrbitsID].contains(id) }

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

    static func supportsPixelOverlay(_ id: String) -> Bool { definition(for: id) != nil }

    static func supportsOverlay(_ overlay: WallpaperOverlay, generatorID: String) -> Bool {
        switch overlay {
        case .off: true
        case .glassPanes: supportsGlassPanes(generatorID)
        case .pixel: supportsPixelOverlay(generatorID)
        }
    }

    static func visibleOverlay(for composition: WallpaperComposition) -> WallpaperOverlay {
        let selection = composition.adjustments.overlay
        return supportsOverlay(selection, generatorID: composition.generatorID) ? selection : .off
    }

    /// These shaded materials provide their own dark areas independently of the ramp.
    static func usesShadedMaterial(_ id: String) -> Bool {
        [cosmicVeilID, silkenCurrentID, chromaticWhirlID, "molten-reflections", "crystal-planes",
         luminousMistID, vaporDriftID, spectralFlowID, fluidChromeID, softHorizonID, "pigment-burst", "radiant-core", opticalOrbitsID].contains(id)
    }

    static func usesEditablePalette(_ id: String) -> Bool {
        ![prismsID, dichroicFilmID, planetsID, starfieldID, earthID, natureID].contains(id)
    }
    static let definitions: [WallpaperGeneratorDefinition] = [
        .init(id: GradientGenerator.id, name: "Gradient", category: .colorAndForm, isBeta: false,
              sample: nil),
        .init(id: cosmicVeilID, name: "Cosmic Veil", category: .space, isBeta: false,
              sample: MarbleFlowPattern.sample),
        .init(id: silkenCurrentID, name: "Silken Current", category: .liquidAndLight, isBeta: false,
              sample: SilkenCurrentPattern.sample),
        .init(id: chromaticWhirlID, name: "Chromatic Whirl", category: .liquidAndLight, isBeta: false,
              sample: ChromaticWhirlPattern.sample),
        .init(id: luminousMistID, name: "Luminous Mist", category: .liquidAndLight, isBeta: false,
              sample: AdaptiveGlowPattern.sample),
        .init(id: radiantCoreID, name: "Radiant Core", category: .liquidAndLight, isBeta: false,
              sample: PrismaticFlarePattern.sample),
        .init(id: vaporDriftID, name: "Vapor Drift", category: .liquidAndLight, isBeta: false,
              sample: VaporDriftPattern.sample),
        .init(id: spectralFlowID, name: "Spectral Flow", category: .liquidAndLight, isBeta: false,
              sample: SpectralFlowPattern.sample),
        .init(id: opticalOrbitsID, name: "Optical Orbits", category: .colorAndForm, isBeta: false,
              sample: GlassDiscsPattern.sample),
        .init(id: fluidChromeID, name: "Fluid Chrome", category: .liquidAndLight, isBeta: false,
              sample: FluidChromePattern.sample),
        .init(id: softHorizonID, name: "Soft Horizon", category: .liquidAndLight, isBeta: false,
              sample: SoftHorizonPattern.sample),
        .init(id: wavesID, name: "Waves", category: .structure, isBeta: false,
              sample: WavesPattern.sample),
        .init(id: contoursID, name: "Contours", category: .structure, isBeta: false,
              sample: ContoursPattern.sample),
        .init(id: auroraID, name: "Aurora", category: .liquidAndLight, isBeta: false,
              sample: AuroraPattern.sample),
        .init(id: prismsID, name: "Prisms", category: .colorAndForm, isBeta: false,
              sample: PrismsPattern.sample),
        .init(id: liquidInkID, name: "Liquid Ink", category: .liquidAndLight, isBeta: false,
              sample: LiquidInkPattern.sample),
        .init(id: causticsID, name: "Light Caustics", category: .liquidAndLight, isBeta: false,
              sample: CausticsPattern.sample),
        .init(id: liquidMetalID, name: "Liquid Metal", category: .liquidAndLight, isBeta: false,
              sample: LiquidMetalPattern.sample),
        .init(id: dichroicFilmID, name: "Dichroic Film", category: .colorAndForm, isBeta: false,
              sample: DichroicFilmPattern.sample),
        .init(id: layeredPaperID, name: "Layered Paper", category: .structure, isBeta: false,
              sample: LayeredPaperPattern.sample),
        .init(id: magneticFieldsID, name: "Magnetic Fields", category: .structure, isBeta: false,
              sample: MagneticFieldsPattern.sample),
        .init(id: planetsID, name: "Planets & Stars", category: .space, isBeta: false,
              sample: { SpacePattern.sample($0, $1, isPlanets: true, isEarth: false) }),
        .init(id: starfieldID, name: "Starfield", category: .space, isBeta: false,
              sample: { SpacePattern.sample($0, $1, isPlanets: false, isEarth: false) }),
        .init(id: earthID, name: "Earth from Orbit", category: .space, isBeta: false,
              sample: { SpacePattern.sample($0, $1, isPlanets: false, isEarth: true) }),
        .init(id: natureID, name: "Natural Scenery", category: .inDevelopment, isBeta: true,
              sample: NaturePattern.sample),
    ]

    static let generators = definitions.map { definition in
        ColorCompatibleGenerator(id: definition.id, accepts: { $0.count >= 2 }, generate: { seed, stops in
            GradientGenerator.vary(stops: stops, seed: seed,
                                   selection: definition.id == GradientGenerator.id ? .random : .linear)
        })
    }

    // Retired generators are hidden from the catalog, but existing documents retain their pixels.
    private static let retired: [WallpaperGeneratorDefinition] = [
        .init(id: "molten-reflections", name: "Molten Reflections", category: .inDevelopment, isBeta: true,
              sample: { LuminousFormsPattern.sample($0, $1, form: .molten) }),
        .init(id: "crystal-planes", name: "Crystal Planes", category: .inDevelopment, isBeta: true,
              sample: { LuminousFormsPattern.sample($0, $1, form: .facets) }),
        .init(id: "pigment-burst", name: "Pigment Burst", category: .inDevelopment, isBeta: true,
              sample: { LuminousFormsPattern.sample($0, $1, form: .pigment) }),
    ]

    static func definition(for id: String) -> WallpaperGeneratorDefinition? {
        definitions.first { $0.id == id } ?? retired.first { $0.id == id }
    }

    static func name(for id: String) -> String { definition(for: id)?.name ?? "Gradient" }
    static func pattern(for id: String) -> PatternSampler? { definition(for: id)?.sample }

    static func switching(_ composition: WallpaperComposition, to id: String, seed: UInt64) -> WallpaperComposition? {
        guard id != composition.generatorID, let generator = generators.first(where: { $0.id == id }),
              generator.accepts(composition.gradient.stops.map(\.color)) else { return nil }
        var result = composition
        result.generatorID = id
        result.radiantCenter = nil
        if !supportsOverlay(result.adjustments.overlay, generatorID: id) {
            result.adjustments.overlaySelection = .off
        }
        if !isSpace(id) { result.adjustments.complexity = min(result.adjustments.complexity, 100) }
        result.shapeSelection = .random
        result.gradient = generator.generate(seed, composition.gradient.stops)
        if id == natureID { result.natureOptions = NatureOptions.randomized(seed: seed) }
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
                                                      tone: composition.adjustments.tone)
            result = WallpaperComposition(gradient: gradient, shapeSelection: selection,
                                          adjustments: randomizedLook(seed: seed, preserving: composition.adjustments),
                                          generatorID: composition.generatorID,
                                          exportSize: composition.exportSize, exportFormat: composition.exportFormat,
                                          waveStyle: composition.waveStyle, contourStyle: composition.contourStyle)
        case .newColors:
            result.gradient = GradientGenerator.recolor(composition.gradient, seed: seed,
                                                          tone: composition.adjustments.tone)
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
        if !isSpace(result.generatorID) { result.adjustments.complexity = min(result.adjustments.complexity, 100) }
        if !supportsOverlay(result.adjustments.overlay, generatorID: result.generatorID) {
            result.adjustments.overlaySelection = .off
        }
        if case .newWallpaper = action {
            result.prismStyle = composition.prismStyle
            result.magneticStyle = composition.magneticStyle
            result.deviceFittings = composition.deviceFittings
            result.deviceLooks = composition.deviceLooks
            result.natureOptions = composition.natureOptions
            result.starfieldStyle = composition.starfieldStyle
        }
        if result.generatorID == natureID {
            let current = result.natureOptions ?? NatureOptions()
            switch action {
            case .newWallpaper, .newVariation, .differentGenerator:
                if current.randomScene {
                    var next = NatureOptions.randomized(seed: seed)
                    next.timeOfDay = current.timeOfDay
                    next.style = current.style
                    result.natureOptions = next
                } else { result.natureOptions = current }
            default: break
            }
        }
        switch action {
        case .newWallpaper, .newVariation, .differentGenerator:
            result.radiantCenter = nil
            result.objects = WallpaperObject.generated(for: result.generatorID, seed: seed, symmetry: result.adjustments.symmetry,
                                                       creationComplexity: result.adjustments.complexity)
            if result.generatorID == earthID, composition.generatorID == earthID,
               (composition.objects ?? []).contains(where: { $0.kind == .planet && $0.planetModel == .moon }) {
                var moon = WallpaperObject(kind: .planet, center: GradientPoint(x: 0.78, y: 0.30), radius: 0.32 * 0.273)
                moon.planetModel = .moon
                result.objects?.append(moon)
            }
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
