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

enum WallpaperGeneration {
    static let wavesID = "waves"
    static let contoursID = "contours"
    static let auroraID = "aurora"
    static let orbitsID = "orbits"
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
    static let version9IDs = [glassArcsID, planetsID, starfieldID, earthID]
    static let version8IDs = [layeredPaperID, magneticFieldsID]
    static let version6IDs = [auroraID, orbitsID, prismsID, liquidInkID, causticsID]
    static let version7IDs = [liquidMetalID, dichroicFilmID]
    static let generators = ([GradientGenerator.id, wavesID, contoursID] + version6IDs + version7IDs + version8IDs + version9IDs).map { id in
        ColorCompatibleGenerator(id: id, accepts: { $0.count >= 2 }, generate: { seed, stops in
            GradientGenerator.vary(stops: stops, seed: seed, selection: id == GradientGenerator.id ? .random : .linear)
        })
    }

    static func name(for id: String) -> String {
        switch id {
        case wavesID: "Waves"
        case contoursID: "Contours"
        case auroraID: "Aurora"
        case orbitsID: "Orbits"
        case prismsID: "Prisms"
        case liquidInkID: "Liquid Ink"
        case causticsID: "Light Caustics"
        case liquidMetalID: "Liquid Metal"
        case dichroicFilmID: "Dichroic Film"
        case layeredPaperID: "Layered Paper"
        case magneticFieldsID: "Magnetic Fields"
        case glassArcsID: "Glass Arcs"
        case planetsID: "Planets & Stars"
        case starfieldID: "Starfield"
        case earthID: "Earth from Orbit"
        default: "Gradient"
        }
    }

    static func switching(_ composition: WallpaperComposition, to id: String, seed: UInt64) -> WallpaperComposition? {
        guard id != composition.generatorID, generators.contains(where: { $0.id == id }) else { return nil }
        var result = composition
        result.generatorID = id
        result.shapeSelection = .random
        result.gradient = GradientGenerator.vary(stops: composition.gradient.stops, seed: seed,
                                                 selection: id == GradientGenerator.id ? .random : .linear)
        return result.isValid ? result : nil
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
                                                      excluding: composition.gradient.stops.map(\.color))
            result = WallpaperComposition(gradient: gradient, shapeSelection: selection,
                                          adjustments: randomizedLook(seed: seed, preserving: composition.adjustments),
                                          generatorID: composition.generatorID,
                                          exportSize: composition.exportSize, exportFormat: composition.exportFormat,
                                          waveStyle: composition.waveStyle, contourStyle: composition.contourStyle)
        case .newColors:
            result.gradient = GradientGenerator.recolor(composition.gradient, seed: seed)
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
        adjustments.complexity = Double(random.index(count: 71))
        adjustments.blur = Double(random.index(count: 36))
        adjustments.symmetry = Double(random.index(count: 101))
        for adjustment in previous.locks {
            adjustments[adjustment] = previous[adjustment]
        }
        return adjustments
    }
}
