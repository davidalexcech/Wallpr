import CoreGraphics
import Foundation

enum WallpaperEditing {
    static func run() async throws {
        let composition = try checkStopEdits()
        try checkRendering(composition)
        try checkGeneratorCatalog()
        try checkPlanetCreation(composition)
        try checkGenerationActions(composition)
        try await checkGeneratorGallery(composition)
        try await checkUndo(composition)
        try await checkLibrary(composition)
        try await checkDraft(composition)
        try await checkHistory(composition)
        try await checkBrushAndTone(composition)
        try checkAurora(composition)
        try checkPrism(composition)
        try await checkSpaceAndFilm(composition)
        try await checkObjects(composition)
        try await checkNewGeneratorFeatures(composition)
        print("Passed stop and palette editing, framing, adjustments, grouped undo, and library round trip")
    }

    private static func checkPlanetCreation(_ composition: WallpaperComposition) throws {
        func count(_ complexity: Double, seed: UInt64 = 0) -> Int {
            WallpaperObject.generated(for: WallpaperGeneration.planetsID, seed: seed, symmetry: 0,
                                      creationComplexity: complexity)?.count ?? 0
        }
        try check(count(42) == 1 && count(43) == 2 && count(78) == 2 && count(79) == 3 && count(79, seed: 1) == 2,
                  "Planet creation respects complexity thresholds and seed eligibility")
        try check(WallpaperObject.generated(for: WallpaperGeneration.planetsID, seed: 2, symmetry: 0)?.count == 3,
                  "Legacy objectless compositions retain their seed-based layout")
        var source = composition
        source.adjustments.complexity = 79
        var planets = try require(WallpaperGeneration.switching(source, to: WallpaperGeneration.planetsID, seed: 0))
        let objects = planets.objects
        planets.adjustments.complexity = 0
        try check(objects?.count == 3 && planets.objects == objects,
                  "Changing complexity after creation preserves planet objects and edits")
    }

    private static func checkGeneratorCatalog() throws {
        let definitions = WallpaperGeneration.definitions
        let ids = definitions.map(\.id)
        try check(Set(ids).count == ids.count, "Generator identifiers must be unique")
        for id in [WallpaperGeneration.glassArcsID, WallpaperGeneration.dichroicFilmID,
                   WallpaperGeneration.planetsID, WallpaperGeneration.starfieldID, WallpaperGeneration.earthID] {
            try check(WallpaperGeneration.definition(for: id)?.isBeta == false, "\(id) has completed Beta review")
        }
        try check(ids == WallpaperGeneration.generators.map(\.id), "Every catalog entry supports generation")
        try check(Set(definitions.map(\.category)) == Set(WallpaperGeneratorCategory.allCases),
                  "Every gallery category has generators")
        for definition in definitions {
            try check(!definition.name.isEmpty, "Generator presentation is complete")
            try check(WallpaperGeneration.name(for: definition.id) == definition.name, "Catalog names are consistent")
            try check((definition.sample == nil) == (definition.id == GradientGenerator.id),
                      "Every patterned generator supplies a sampler")
            try check((1...21).contains(definition.minimumArchiveVersion), "Generator archive version is supported")
        }
        try check(WallpaperGeneration.name(for: "unknown-generator") == "Gradient" &&
                  WallpaperGeneration.pattern(for: "unknown-generator") == nil,
                  "Unknown saved identifiers retain their fallback behavior")
    }

    @MainActor
    private static func checkGeneratorGallery(_ composition: WallpaperComposition) async throws {
        let editor = WallpaperEditor(composition: composition)
        let expectedIDs = Set(WallpaperGeneration.definitions.map(\.id))
        let firstRound = editor.gallery
        try check(Set(firstRound.keys) == expectedIDs && firstRound[composition.generatorID] == composition,
                  "A gallery round contains the current design and a candidate for every generator")
        try check(firstRound == WallpaperGeneration.gallery(from: composition), "Gallery candidates are deterministic")
        let selected = try require(firstRound[WallpaperGeneration.wavesID])
        let undo = UndoManager()
        undo.groupsByEvent = false
        undo.beginUndoGrouping()
        editor.selectGalleryGenerator(to: WallpaperGeneration.wavesID, undo: undo)
        undo.endUndoGrouping()
        try check(editor.composition == selected && editor.gallery == firstRound,
                  "Selecting a gallery preview opens its exact composition and keeps the round stable")
        let alternate = try require(firstRound[WallpaperGeneration.auroraID])
        undo.beginUndoGrouping()
        editor.selectGalleryGenerator(to: WallpaperGeneration.auroraID, undo: undo)
        undo.endUndoGrouping()
        try check(editor.composition == alternate && editor.gallery == firstRound,
                  "Other cards continue to open the designs originally shown")
        undo.undo()
        try check(editor.composition == selected && editor.gallery == firstRound, "Undo restores the gallery round")
        undo.redo()
        try check(editor.composition == alternate && editor.gallery == firstRound, "Redo restores the chosen preview")
        editor.generate(.newWallpaper, undo: nil, seed: 874)
        let refreshed = editor.gallery
        try check(refreshed == WallpaperGeneration.gallery(from: editor.composition) && refreshed != firstRound &&
                  refreshed[editor.composition.generatorID] == editor.composition,
                  "New Wallpaper creates a new gallery round")
        editor.beginInteraction("Adjust Detail")
        editor.change("Adjust Detail", undo: nil) { $0.adjustments.complexity = 47 }
        try check(editor.gallery == refreshed, "Interactive edits defer gallery updates")
        editor.endInteraction(undo: nil)
        try check(editor.gallery == WallpaperGeneration.gallery(from: editor.composition),
                  "Finishing an edit updates the gallery using the final design")

        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let drafts = WallpaperDrafts(library: WallpaperLibrary(directory: directory))
        let savedEditor = WallpaperEditor(composition: composition, drafts: drafts)
        await savedEditor.restoreDraft()
        let preview = try require(savedEditor.gallery[WallpaperGeneration.planetsID])
        savedEditor.selectGalleryGenerator(to: WallpaperGeneration.planetsID, undo: nil)
        await drafts.flush()
        let library = WallpaperLibrary(directory: directory)
        let restored = try await library.active()
        let history = try await library.history()
        try check(restored == preview && history.first?.composition == preview && history.first?.action == "Change Generator",
                  "Gallery selection saves and records the exact preview")
    }

    private static func checkGenerationActions(_ composition: WallpaperComposition) throws {
        var source = composition
        source.adjustments = WallpaperAdjustments(brightness: 28, saturation: -35, grain: 47, locks: [.brightness])
        source.framing.rotation = 12.5
        source.exportSize = WallpaperDevice.iPhone.size
        source.exportFormat = .jpeg
        for _ in 0..<4 { _ = source.gradient.addStop() }
        source.gradient.moveStop(source.gradient.stops[1].id, to: source.gradient.stops[0].position)

        let currentColors = source.gradient.stops.map(\.color)
        let flipped = try require(WallpaperGeneration.result(of: .flipColors, from: source, seed: 1))
        try check(flipped.gradient.stops.map(\.color) == Array(currentColors.reversed()), "Flip Colors reverses the complete palette")
        var restoredFlip = flipped
        restoredFlip.gradient.stops = source.gradient.stops
        try check(restoredFlip == source &&
                  flipped.gradient.stops.map(\.id) == source.gradient.stops.map(\.id) &&
                  flipped.gradient.stops.map(\.position) == source.gradient.stops.map(\.position),
                  "Flip Colors only changes the colors")
        try check(WallpaperGeneration.result(of: .flipColors, from: flipped, seed: 2) == source,
                  "Flipping twice returns the exact original composition")
        var palettes: [[GradientColor]] = []
        for seed in UInt64(0)..<32 {
            let recolored = try require(WallpaperGeneration.result(of: .newColors, from: source, seed: seed))
            let colors = recolored.gradient.stops.map(\.color)
            try check(colors.count == currentColors.count && colors != currentColors, "New Colors samples a different palette")
            var restored = recolored
            restored.gradient.stops = source.gradient.stops
            restored.adjustments = source.adjustments
            try check(restored == source && recolored.adjustments.toneIsPaletteFilter, "New Colors preserves the seed, geometry, and selection and adopts palette filtering")
            try check(recolored.gradient.stops.map(\.position) == source.gradient.stops.map(\.position) &&
                      recolored.gradient.stops.map(\.id) == source.gradient.stops.map(\.id),
                      "New Colors preserves custom positions and stop identities")
            if !palettes.contains(colors) { palettes.append(colors) }
        }
        try check(palettes.count > 1, "New Colors offers varied palettes")

        let variation = try require(WallpaperGeneration.result(of: .newVariation, from: source, seed: 201))
        try check(variation.gradient.seed == 201 && variation.gradient.geometry != source.gradient.geometry &&
                  variation.gradient.stops.map(\.position) != source.gradient.stops.map(\.position),
                  "New Variation changes seed, geometry, and spacing")
        try check(variation.gradient.stops.map(\.color) == currentColors &&
                  variation.gradient.stops.map(\.id) == source.gradient.stops.map(\.id),
                  "New Variation preserves exact colors and their order")
        try check(variation.gradient.geometry.shape == .angular && variation.shapeSelection == source.shapeSelection &&
                  variation.adjustments == source.adjustments && variation.framing == source.framing,
                  "New Variation keeps the selected shape and look")

        source.shapeSelection = .random
        var shapes: Set<GradientShape> = []
        var looks: Set<Double> = []
        for seed in UInt64(1)..<32 {
            let varied = try require(WallpaperGeneration.result(of: .newVariation, from: source, seed: seed))
            shapes.insert(varied.gradient.geometry.shape)
            try check(varied.gradient.stops.map(\.color) == currentColors, "Random shapes keep exact colors")
            let fresh = try require(WallpaperGeneration.result(of: .newWallpaper, from: source, seed: seed))
            looks.insert(fresh.adjustments.complexity)
            try check(fresh.adjustments.brightness == source.adjustments.brightness &&
                      fresh.adjustments.locks == source.adjustments.locks && fresh.exportSize == source.exportSize &&
                      fresh.exportFormat == source.exportFormat &&
                      fresh.adjustments.saturation == source.adjustments.saturation && (0...15).contains(fresh.adjustments.grain) &&
                      (0...70).contains(fresh.adjustments.complexity) && (0...35).contains(fresh.adjustments.blur),
                      "New Wallpaper randomizes unlocked detail while retaining color and brightness")
        }
        try check(shapes == Set(GradientShape.allCases) && looks.count > 1, "Random variations explore shapes and new wallpapers vary the look")
        var locked = source
        locked.adjustments = WallpaperAdjustments(saturation: 17, grain: 31, locks: [.grain, .complexity, .blur, .symmetry],
                                                  complexity: 42, blur: 26, symmetry: 63, tone: .light)
        let lockedNext = try require(WallpaperGeneration.result(of: .newWallpaper, from: locked, seed: 891))
        var expectedLocked = locked.adjustments
        expectedLocked.toneIsPaletteFilter = true
        try check(lockedNext.adjustments == expectedLocked, "Generation preserves tone, color, and locked detail controls")
        var unlocked = locked
        unlocked.adjustments.locks = []
        let randomFirst = try require(WallpaperGeneration.result(of: .newWallpaper, from: unlocked, seed: 891))
        let randomAgain = try require(WallpaperGeneration.result(of: .newWallpaper, from: unlocked, seed: 891))
        try check(randomFirst == randomAgain && randomFirst.adjustments.tone == .light &&
                  randomFirst.adjustments.saturation == 17 && randomFirst.adjustments != unlocked.adjustments,
                  "Random detail is reproducible and leaves tone and color alone")

        for id in WallpaperGeneration.generators.map(\.id) where id != GradientGenerator.id {
            let design = try require(WallpaperGeneration.switching(source, to: id, seed: 201))
            for seed in UInt64(1)...8 {
                for action in [WallpaperGenerationAction.newWallpaper, .newVariation] {
                    let generated = try require(WallpaperGeneration.result(of: action, from: design, seed: seed))
                    try check(generated.shapeSelection == .random && generated.gradient.geometry.shape == .linear,
                              "\(id) does not regenerate random gradient shapes")
                }
            }
        }
        var reached: Set<String> = []
        for seed in UInt64(0)..<128 {
            let alternate = try require(WallpaperGeneration.result(of: .differentGenerator, from: source, seed: seed))
            reached.insert(alternate.generatorID)
            try check(alternate.gradient.geometry.shape == .linear && alternate.shapeSelection == .random,
                      "Cross-generator routing does not introduce gradient shapes")
        }
        try check(reached.count == WallpaperGeneration.generators.count - 1,
                  "Cross-generator routing exercises every non-gradient generator")
        var legacyNonGradient = source
        legacyNonGradient.generatorID = WallpaperGeneration.wavesID
        legacyNonGradient.gradient = GradientGenerator.generate(seed: 55, selection: .angular)
        legacyNonGradient.shapeSelection = .angular
        for action in [WallpaperGenerationAction.newWallpaper, .newVariation] {
            let refreshed = try require(WallpaperGeneration.result(of: action, from: legacyNonGradient, seed: 56))
            try check(refreshed.shapeSelection == .random && refreshed.gradient.geometry.shape == .linear,
                      "Regenerating an older non-gradient wallpaper clears its inherited shape")
        }
        let gradientOnly = [WallpaperGeneration.generators[0]]
        try check(!WallpaperGeneration.canChangeGenerator(from: source, using: gradientOnly) &&
                  WallpaperGeneration.result(of: .differentGenerator, from: source, seed: 101, using: gradientOnly) == nil,
                  "Changing generator is unavailable without an alternative")
        let waves = try require(WallpaperGeneration.switching(source, to: WallpaperGeneration.wavesID, seed: 201))
        try check(waves.gradient.stops.map(\.color) == currentColors && waves.adjustments == source.adjustments &&
                  waves.exportSize == source.exportSize && waves.generatorID == WallpaperGeneration.wavesID,
                  "Switching generators preserves colors, look, and output settings")
        let wavesNew = try require(WallpaperGeneration.result(of: .newWallpaper, from: waves, seed: 202))
        let wavesVariation = try require(WallpaperGeneration.result(of: .newVariation, from: waves, seed: 203))
        try check(wavesNew.generatorID == WallpaperGeneration.wavesID && wavesVariation.generatorID == WallpaperGeneration.wavesID,
                  "Generation actions keep the selected generator")
        let roundTrip = try JSONDecoder().decode(WallpaperComposition.self, from: JSONEncoder().encode(waves))
        try check(roundTrip == waves, "Waves compositions survive saving and reopening")
        let gradientImage = try GradientRenderer.image(for: waves.gradient, width: 120, height: 80)
        let wavesImage = try GradientRenderer.image(for: waves.gradient, width: 120, height: 80, generatorID: waves.generatorID)
        let wavesAgain = try GradientRenderer.image(for: waves.gradient, width: 120, height: 80, generatorID: waves.generatorID)
        try check(gradientImage.dataProvider?.data != wavesImage.dataProvider?.data &&
                  wavesImage.dataProvider?.data == wavesAgain.dataProvider?.data,
                  "Waves renders distinct, reproducible pixels")
        let contours = try require(WallpaperGeneration.switching(waves, to: WallpaperGeneration.contoursID, seed: 202))
        let contourImage = try GradientRenderer.image(for: contours.gradient, width: 120, height: 80,
                                                      generatorID: contours.generatorID)
        let contourAgain = try GradientRenderer.image(for: contours.gradient, width: 120, height: 80,
                                                      generatorID: contours.generatorID)
        let sameGradient = try GradientRenderer.image(for: contours.gradient, width: 120, height: 80)
        try check(contours.gradient.stops.map(\.color) == currentColors &&
                  contourImage.dataProvider?.data == contourAgain.dataProvider?.data &&
                  contourImage.dataProvider?.data != sameGradient.dataProvider?.data,
                  "Contours preserves the palette and produces reproducible distinct artwork")
        for id in WallpaperGeneration.version6IDs + WallpaperGeneration.version7IDs + WallpaperGeneration.version8IDs + WallpaperGeneration.version9IDs {
            let design = try require(WallpaperGeneration.switching(source, to: id, seed: 204))
            let image = try GradientRenderer.image(for: design.gradient, width: 120, height: 80, generatorID: id)
            let again = try GradientRenderer.image(for: design.gradient, width: 120, height: 80, generatorID: id)
            let gradient = try GradientRenderer.image(for: design.gradient, width: 120, height: 80)
            let detailed = try GradientRenderer.image(for: design.gradient, width: 120, height: 80,
                                                      adjustments: WallpaperAdjustments(complexity: 100), generatorID: id)
            try check(design.gradient.stops.map(\.color) == currentColors &&
                      image.dataProvider?.data == again.dataProvider?.data &&
                      image.dataProvider?.data != gradient.dataProvider?.data &&
                      image.dataProvider?.data != detailed.dataProvider?.data,
                      "\(id) preserves colors, renders reproducible distinct artwork, and responds to complexity")
        }
        let radialFixture = ColorCompatibleGenerator(id: "test-radial", accepts: { $0 == currentColors }, generate: { seed, stops in
            GradientGenerator.vary(stops: stops, seed: seed, selection: .radial)
        })
        let incompatible = ColorCompatibleGenerator(id: "test-incompatible", accepts: { _ in false }, generate: { seed, _ in
            GradientGenerator.generate(seed: seed)
        })
        let catalog = gradientOnly + [incompatible, radialFixture]
        try check(WallpaperGeneration.canChangeGenerator(from: source, using: catalog), "Compatible fixture enables generator change")
        let alternate = try require(WallpaperGeneration.result(of: .differentGenerator, from: source, seed: 101, using: catalog))
        try check(alternate.generatorID == radialFixture.id && alternate.gradient.geometry.shape == .radial &&
                  alternate.gradient.stops.map(\.color) == currentColors &&
                  alternate.adjustments.brightness == source.adjustments.brightness &&
                  alternate.exportSize == source.exportSize && alternate.exportFormat == source.exportFormat,
                  "Routing selects a different compatible generator and keeps the swatches and locked adjustments")

        let original = try JSONEncoder().encode(source)
        var previousFormat = try require(JSONSerialization.jsonObject(with: original) as? [String: Any])
        previousFormat.removeValue(forKey: "generatorID")
        previousFormat.removeValue(forKey: "exportSize")
        previousFormat.removeValue(forKey: "exportFormat")
        previousFormat.removeValue(forKey: "warp")
        previousFormat.removeValue(forKey: "extraWarps")
        var oldLook = try require(previousFormat["adjustments"] as? [String: Any])
        for key in ["complexity", "blur", "symmetry", "tone"] { oldLook.removeValue(forKey: key) }
        previousFormat["adjustments"] = oldLook
        let decoded = try JSONDecoder().decode(WallpaperComposition.self, from: JSONSerialization.data(withJSONObject: previousFormat))
        source.exportSize = WallpaperCanvas.size
        source.exportFormat = .png
        try check(decoded == source, "Earlier saved wallpapers open as Gradient with the default output size")
        print("Passed action scope, exact color preservation, generator routing, and saved wallpaper compatibility")
    }

    private static func checkStopEdits() throws -> WallpaperComposition {
        var composition = WallpaperComposition(gradient: GradientGenerator.generate(seed: 9))
        let preset = GradientPalette.starter.first { $0.id == 48 }!
        composition.gradient.stops = preset.stops()
        let newStop = composition.gradient.addStop()
        try check(composition.gradient.stops[1].position == 0.5, "New stop uses largest gap")
        composition.gradient.moveStop(newStop, to: 0.75)
        let first = composition.gradient.stops[0].id
        composition.gradient.moveStop(first, to: 0.98)
        try check(composition.gradient.stops.map(\.position) == [0.75, 0.98, 1], "Moving reorders stops")
        try check(composition.gradient.stops[1].id == first, "A stop keeps its identity while reordered")
        var distributed = composition.gradient
        let identities = distributed.stops.map(\.id)
        let colors = distributed.stops.map(\.color)
        distributed.moveStop(distributed.stops[1].id, to: distributed.stops[0].position)
        distributed.distributeStops()
        try check(distributed.stops.map(\.position) == [0, 0.5, 1] && distributed.stops.map(\.id) == identities &&
                  distributed.stops.map(\.color) == colors && distributed.geometry == composition.gradient.geometry,
                  "Even spacing preserves color order, identity, and geometry, including coincident stops")
        let custom = GradientColor(hex: 0x2ADABC)
        composition.gradient.recolorStop(first, with: custom)
        try check(preset.stops()[0].color == GradientColor(hex: 0x5A2287), "Editing a stop leaves the preset intact")
        let stops = composition.gradient.stops
        composition.selectShape(.angular)
        try check(composition.gradient.geometry.shape == .angular && composition.gradient.stops == stops,
                  "Shape changes preserve edited stops")

        var reduced = composition.gradient
        reduced.removeStop(newStop)
        reduced.removeStop(first)
        try check(reduced.stops.count == 2, "Two-stop minimum")
        reduced.moveStop(first, to: 1)
        _ = try GradientRenderer.image(for: reduced, width: 20, height: 20)
        return composition
    }

    private static func checkRendering(_ composition: WallpaperComposition) throws {
        func pixels(_ composition: WallpaperComposition) throws -> Data {
            let image = try GradientRenderer.image(for: composition.gradient, width: 101, height: 65,
                                                   framing: composition.framing, adjustments: composition.adjustments)
            guard let data = image.dataProvider?.data else { throw Failure(description: "Missing pixel data") }
            return data as Data
        }

        let neutral = try pixels(composition)
        for adjustment in WallpaperAdjustment.allCases {
            var changed = composition
            changed.adjustments[adjustment] = adjustment.range.lowerBound == 0 ? 80 : -75
            try check(pixels(changed) != neutral, "\(adjustment) changes pixels")
        }
        var framed = composition
        framed.framing = ArtworkTransform(x: 0.16, y: -0.23, scale: 1.77, rotation: 63.5)
        let point = GradientPoint(x: 0.29, y: 0.84)
        let mapping = framed.framing.mapping(aspect: 101.0 / 65.0)
        let roundTrip = mapping.artworkPoint(mapping.canvasPoint(point))
        try check(abs(roundTrip.x - point.x) < 1e-12 && abs(roundTrip.y - point.y) < 1e-12, "Canvas and artwork coordinates agree")
        try check(pixels(framed) != neutral, "Framing changes pixels")
    }

    @MainActor
    private static func checkUndo(_ composition: WallpaperComposition) throws {
        let bendEditor = WallpaperEditor(composition: composition)
        let bendUndo = UndoManager()
        let secondBend = ArtworkWarp(center: GradientPoint(x: 0.3, y: 0.4), dx: 0.15, dy: -0.1)
        bendEditor.change("Add Bend", undo: bendUndo) { $0.extraWarps.append(secondBend) }
        try check(bendEditor.composition.bends.count == 2, "An additional bend can be added")
        bendUndo.undo()
        try check(bendEditor.composition == composition, "Undo removes the added bend")
        bendUndo.redo()
        try check(bendEditor.composition.extraWarps == [secondBend], "Redo restores the added bend")
        bendEditor.change("Remove Bend", undo: bendUndo) { $0.removeBend(at: 0) }
        try check(bendEditor.composition.warp == secondBend && bendEditor.composition.extraWarps.isEmpty,
                  "Removing the first bend retains the next bend")
        let spacingEditor = WallpaperEditor(composition: composition)
        let spacingUndo = UndoManager()
        spacingEditor.change("Distribute Colors", undo: spacingUndo) { $0.gradient.distributeStops() }
        let spaced = spacingEditor.composition
        try check(spaced.gradient.stops.map(\.position) == [0, 0.5, 1], "Colors are spaced across the full ramp")
        spacingUndo.undo()
        try check(spacingEditor.composition == composition, "Undo restores original stop positions")
        spacingUndo.redo()
        try check(spacingEditor.composition == spaced, "Redo restores even spacing")
        var customized = composition
        customized.adjustments = WallpaperAdjustments(brightness: 28, saturation: -35, grain: 47, locks: [.brightness, .grain])
        let resetEditor = WallpaperEditor(composition: customized)
        let resetUndo = UndoManager()
        resetEditor.change("Reset Look", undo: resetUndo) { $0.adjustments.resetValues() }
        try check(resetEditor.composition.adjustments == WallpaperAdjustments(brightness: 28, locks: [.brightness, .grain]),
                  "Reset Look preserves legacy brightness and locks")
        resetUndo.undo()
        try check(resetEditor.composition == customized, "Undo restores the complete look")
        resetUndo.redo()
        try check(resetEditor.composition.adjustments == WallpaperAdjustments(brightness: 28, locks: [.brightness, .grain]),
                  "Redo restores the reset look")
        let manager = UndoManager()
        manager.groupsByEvent = false
        let editor = WallpaperEditor(composition: composition)

        manager.beginUndoGrouping()
        let id = composition.gradient.stops[0].id
        editor.beginInteraction("Move Color")
        for position in [0.11, 0.13, 0.27] {
            editor.change("Move Color", undo: manager) { $0.gradient.moveStop(id, to: position) }
        }
        editor.endInteraction(undo: manager)
        manager.endUndoGrouping()

        let moved = editor.composition
        manager.undo()
        try check(editor.composition == composition && !manager.canUndo, "One undo restores an entire drag")
        manager.redo()
        try check(editor.composition == moved, "Redo restores the final drag position")

        manager.beginUndoGrouping()
        editor.change("Lock Grain", undo: manager) {
            $0.adjustments.grain = 42
            $0.adjustments.locks.insert(.grain)
            $0.adjustments.brightness = -17
        }
        manager.endUndoGrouping()
        let edited = editor.composition

        let actions: [WallpaperGenerationAction] = [.newColors, .flipColors, .newVariation, .newWallpaper]
        var states = [edited]
        for (index, action) in actions.enumerated() {
            manager.beginUndoGrouping()
            editor.generate(action, undo: manager, seed: UInt64(301 + index))
            manager.endUndoGrouping()
            try check(manager.undoActionName == action.title && editor.composition != states.last, "One undo action per generation")
            states.append(editor.composition)
        }
        let generated = editor.composition
        try check(generated.adjustments.grain == 42 && generated.adjustments.brightness == -17 &&
                  generated.adjustments.locks == [.grain] && generated.shapeSelection == .angular &&
                  generated.gradient.geometry.shape == .angular, "Regeneration preserves locked values and selected shape")
        for state in states.dropLast().reversed() {
            manager.undo()
            try check(editor.composition == state, "Undo restores each prior wallpaper")
        }
        for state in states.dropFirst() {
            manager.redo()
            try check(editor.composition == state, "Redo restores each generated seed and look")
        }

        manager.beginUndoGrouping()
        editor.change("Set Wallpaper Size", undo: manager) { $0.exportSize = WallpaperDevice.iPhone.size }
        manager.endUndoGrouping()
        var sized = generated
        sized.exportSize = WallpaperDevice.iPhone.size
        try check(editor.composition == sized, "Using a device size only changes the export size")
        manager.undo()
        try check(editor.composition == generated, "Selecting a size is undoable")
    }

    private static func checkLibrary(_ composition: WallpaperComposition) async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let library = WallpaperLibrary(directory: directory)
        let empty = try await library.entries()
        try check(empty.isEmpty, "A new library is empty")
        let edited: WallpaperComposition = {
            var value = composition
            value.adjustments.brightness = 28
            value.adjustments.locks = [.brightness]
            value.framing.rotation = 12.5
            value.exportSize = WallpaperDevice.iPadLandscape.size
            value.exportFormat = .jpeg
            return value
        }()

        async let draft: Void = library.save(composition, named: "Draft")
        async let final: Void = library.save(edited, named: "Edited")
        _ = try await (draft, final)
        let entries = try await WallpaperLibrary(directory: directory).entries()
        try check(entries.count == 2, "Concurrent saves retain both separate snapshots")
        try check(entries.first { $0.name == "Edited" }?.composition == edited, "Exact composition restored after reopening")

        let copied = try await library.duplicate(entries[0].id)
        let copy = try require(copied.entries.first { $0.id == copied.id })
        try check(copy.id != entries[0].id && copy.composition == entries[0].composition &&
                  copy.name == entries[0].name + " Copy", "Duplicate creates an independent editable snapshot")
        let copiedAgain = try await library.duplicate(entries[0].id)
        try check(copiedAgain.entries.first?.name == entries[0].name + " Copy 2", "Copies receive distinct names")
        _ = try await library.delete(copied.id)
        _ = try await library.delete(copiedAgain.id)

        let original = entries[0]
        let renamed = try await library.rename(original.id, to: "  Renamed  ")
        try check(renamed[0].name == "Renamed", "Names are trimmed")
        try check(renamed[0].id == original.id && renamed[0].savedAt == original.savedAt && renamed[0].composition == original.composition,
                  "Renaming preserves identity, date and composition")
        do {
            _ = try await library.rename(original.id, to: " \n ")
            throw Failure(description: "An empty name was accepted")
        } catch WallpaperLibrary.LibraryError.invalidName {}
        let remaining = try await library.delete(original.id)
        try check(remaining == Array(entries.dropFirst()), "Deleting removes only the selected wallpaper")
        do {
            _ = try await library.delete(original.id)
            throw Failure(description: "A missing wallpaper was deleted")
        } catch WallpaperLibrary.LibraryError.entryNotFound {}
        let reopened = try await WallpaperLibrary(directory: directory).entries()
        try check(reopened == remaining, "Library changes persist after reopening")

        let file = directory.appending(path: "wallpaper-library.json")
        var waves = composition
        waves.generatorID = WallpaperGeneration.wavesID
        waves.exportFormat = .heif
        try await library.save(waves, named: "Waves")
        let versioned = try require(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        try check(versioned["version"] as? Int == 2, "New features use an archive version older apps reject")
        let restoredWaves = try await WallpaperLibrary(directory: directory).entries()
        try check(restoredWaves.first?.composition == waves, "Waves and HEIF settings survive the library round trip")
        try await library.saveActive(waves)
        let draftFile = directory.appending(path: "active-wallpaper.json")
        let versionedDraft = try require(JSONSerialization.jsonObject(with: Data(contentsOf: draftFile)) as? [String: Any])
        try check(versionedDraft["version"] as? Int == 2, "New draft features use version 2")
        let restoredDraft = try await library.active()
        try check(restoredDraft == waves, "Waves and HEIF settings survive draft restoration")

        var contours = waves
        contours.generatorID = WallpaperGeneration.contoursID
        contours.adjustments = WallpaperAdjustments(saturation: 12, locks: [.complexity], complexity: 65, blur: 40, tone: .default)
        try await library.saveActive(contours)
        let newDraft = try require(JSONSerialization.jsonObject(with: Data(contentsOf: draftFile)) as? [String: Any])
        try check(newDraft["version"] as? Int == 3, "New look settings and Contours use version 3")
        let restoredContours = try await WallpaperLibrary(directory: directory).active()
        try check(restoredContours == contours, "Contours and new Look controls survive draft restoration")
        contours.warp = ArtworkWarp(center: GradientPoint(x: 0.4, y: 0.6), dx: 0.2, dy: -0.1)
        try await library.saveActive(contours)
        let warpDraft = try require(JSONSerialization.jsonObject(with: Data(contentsOf: draftFile)) as? [String: Any])
        try check(warpDraft["version"] as? Int == 4, "Bend settings use a protected archive version")
        let restoredBend = try await library.active()
        try check(restoredBend == contours, "Bend survives draft restoration")
        let bent = try GradientRenderer.image(for: contours.gradient, width: 100, height: 70, warp: contours.warp)
        let plain = try GradientRenderer.image(for: contours.gradient, width: 100, height: 70)
        try check(bent.dataProvider?.data != plain.dataProvider?.data, "Bending changes the artwork")
        contours.extraWarps = [ArtworkWarp(center: GradientPoint(x: 0.7, y: 0.3), dx: -0.15, dy: 0.2)]
        try await library.saveActive(contours)
        let multiDraft = try require(JSONSerialization.jsonObject(with: Data(contentsOf: draftFile)) as? [String: Any])
        try check(multiDraft["version"] as? Int == 5, "Multiple bends use a protected archive version")
        let restoredMultiple = try await library.active()
        try check(restoredMultiple == contours, "Multiple bends survive draft restoration")
        let multiple = try GradientRenderer.image(for: contours.gradient, width: 100, height: 70,
                                                  warp: contours.warp, extraWarps: contours.extraWarps)
        try check(multiple.dataProvider?.data != bent.dataProvider?.data, "A second bend changes the artwork")

        for id in WallpaperGeneration.version6IDs {
            var design = contours
            design.generatorID = id
            try await library.saveActive(design)
            let archive = try require(JSONSerialization.jsonObject(with: Data(contentsOf: draftFile)) as? [String: Any])
            let restored = try await library.active()
            try check(archive["version"] as? Int == 6 && restored == design,
                      "\(id) uses version 6 and survives draft restoration")
        }
        for id in WallpaperGeneration.version7IDs {
            var design = contours
            design.generatorID = id
            try await library.saveActive(design)
            let archive = try require(JSONSerialization.jsonObject(with: Data(contentsOf: draftFile)) as? [String: Any])
            let restored = try await library.active()
            try check(archive["version"] as? Int == 7 && restored == design,
                      "\(id) uses version 7 and survives draft restoration")
        }

        for id in WallpaperGeneration.version8IDs {
            var design = contours
            design.generatorID = id
            try await library.saveActive(design)
            let archive = try require(JSONSerialization.jsonObject(with: Data(contentsOf: draftFile)) as? [String: Any])
            let restored = try await library.active()
            try check(archive["version"] as? Int == 8 && restored == design,
                      "\(id) uses version 8 and survives draft restoration")
        }

        for id in WallpaperGeneration.version9IDs {
            var design = contours
            design.generatorID = id
            try await library.saveActive(design)
            let archive = try require(JSONSerialization.jsonObject(with: Data(contentsOf: draftFile)) as? [String: Any])
            let restored = try await library.active()
            try check(archive["version"] as? Int == 9 && restored == design,
                      "\(id) uses version 9 and survives draft restoration")
        }

        var styledWaves = contours
        styledWaves.generatorID = WallpaperGeneration.wavesID
        styledWaves.waveStyle = .layered
        try await library.saveActive(styledWaves)
        let waveArchive = try require(JSONSerialization.jsonObject(with: Data(contentsOf: draftFile)) as? [String: Any])
        let restoredWaveStyle = try await library.active()
        try check(waveArchive["version"] as? Int == 10 && restoredWaveStyle == styledWaves,
                  "Wave styles use version 10 and survive draft restoration")
        let regeneratedWaves = try require(WallpaperGeneration.result(of: .newWallpaper, from: styledWaves, seed: 33))
        try check(regeneratedWaves.waveStyle == .layered, "New Wallpaper preserves the selected wave style")
        var styledCaustics = styledWaves
        styledCaustics.generatorID = WallpaperGeneration.causticsID
        try await library.saveActive(styledCaustics)
        let causticsArchive = try require(JSONSerialization.jsonObject(with: Data(contentsOf: draftFile)) as? [String: Any])
        let restoredCaustics = try await library.active()
        let regeneratedCaustics = try require(WallpaperGeneration.result(of: .newWallpaper, from: styledCaustics, seed: 33))
        try check(causticsArchive["version"] as? Int == 15 && restoredCaustics == styledCaustics && regeneratedCaustics.waveStyle == .layered,
                  "Caustics styles survive saving and regeneration with a protected archive version")
        var oldWaveJSON = try require(JSONSerialization.jsonObject(with: JSONEncoder().encode(styledWaves)) as? [String: Any])
        oldWaveJSON.removeValue(forKey: "waveStyle")
        let oldWave = try JSONDecoder().decode(WallpaperComposition.self, from: JSONSerialization.data(withJSONObject: oldWaveJSON))
        try check(oldWave.waveStyle == .flowing, "Older compositions default to flowing waves")

        var styledContours = contours
        styledContours.contourStyle = .layered
        try await library.saveActive(styledContours)
        let contourArchive = try require(JSONSerialization.jsonObject(with: Data(contentsOf: draftFile)) as? [String: Any])
        let restoredContourStyle = try await library.active()
        try check(contourArchive["version"] as? Int == 12 && restoredContourStyle == styledContours,
                  "Layered contours use version 12 and survive draft restoration")
        let regeneratedContours = try require(WallpaperGeneration.result(of: .newWallpaper, from: styledContours, seed: 33))
        try check(regeneratedContours.contourStyle == .layered, "New Wallpaper preserves contour style")
        var oldContourJSON = try require(JSONSerialization.jsonObject(with: JSONEncoder().encode(styledContours)) as? [String: Any])
        oldContourJSON.removeValue(forKey: "contourStyle")
        let oldContour = try JSONDecoder().decode(WallpaperComposition.self, from: JSONSerialization.data(withJSONObject: oldContourJSON))
        try check(oldContour.contourStyle == .flowing, "Older compositions default to flowing contours")

        var legacyContours = styledContours
        legacyContours.contourStyle = .legacyLayered
        try await library.saveActive(legacyContours)
        let legacyArchive = try require(JSONSerialization.jsonObject(with: Data(contentsOf: draftFile)) as? [String: Any])
        let restoredLegacyContours = try await library.active()
        try check(legacyArchive["version"] as? Int == 11 && restoredLegacyContours == legacyContours,
                  "Original layered contour style retains version 11 compatibility")
        let legacyEncoded = try require(JSONSerialization.jsonObject(with: JSONEncoder().encode(legacyContours)) as? [String: Any])
        try check(legacyEncoded["contourStyle"] as? String == "layered", "Original layered style retains its saved identifier")
        let restoredOldLayer = try JSONDecoder().decode(WallpaperComposition.self, from: JSONSerialization.data(withJSONObject: legacyEncoded))
        try check(restoredOldLayer.contourStyle == .legacyLayered, "Previously saved layered contours open as legacy")

        let futureArchive = Data(#"{"version":22}"#.utf8)
        try futureArchive.write(to: file)
        do {
            try await library.save(composition, named: "Future")
            throw Failure(description: "An unsupported library version was overwritten")
        } catch WallpaperLibrary.LibraryError.unsupportedVersion(22) {}
        do {
            _ = try await library.duplicate(original.id)
            throw Failure(description: "An unsupported library version was duplicated")
        } catch WallpaperLibrary.LibraryError.unsupportedVersion(22) {}
        do {
            _ = try await library.delete(UUID())
            throw Failure(description: "An unsupported library version was modified")
        } catch WallpaperLibrary.LibraryError.unsupportedVersion(22) {}
        try check(Data(contentsOf: file) == futureArchive, "A rejected save leaves the library file intact")
    }

    @MainActor
    private static func checkDraft(_ composition: WallpaperComposition) async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let library = WallpaperLibrary(directory: directory)
        let drafts = WallpaperDrafts(library: library)
        let editor = WallpaperEditor(composition: composition, drafts: drafts)
        await editor.restoreDraft()
        editor.generate(.flipColors, undo: nil, seed: 12)
        editor.change("Set Export Options", undo: nil) {
            $0.exportSize = WallpaperSize(width: 741, height: 1535)
            $0.exportFormat = .jpeg
            $0.adjustments.grain = 42
            $0.adjustments.locks = [.grain]
        }
        let edited = editor.composition
        await drafts.flush()
        let reopenedDrafts = WallpaperDrafts(library: WallpaperLibrary(directory: directory))
        let reopened = WallpaperEditor(drafts: reopenedDrafts)
        await reopened.restoreDraft()
        try check(reopened.composition == edited, "Relaunch restores the exact active composition and export settings")
        let id = edited.gradient.stops[0].id
        reopened.change("Move Color", undo: nil) { $0.gradient.moveStop(id, to: 0.37) }
        try check(reopened.composition != edited, "A resumed wallpaper remains editable")

        await reopenedDrafts.flush()
        let file = directory.appending(path: "active-wallpaper.json")
        let futureArchive = Data(#"{"version":22}"#.utf8)
        try futureArchive.write(to: file)
        do {
            try await library.saveActive(edited)
            throw Failure(description: "An unsupported active wallpaper was overwritten")
        } catch WallpaperLibrary.LibraryError.unsupportedVersion(22) {}
        try check(Data(contentsOf: file) == futureArchive, "A new draft leaves an unsupported saved draft intact")
    }

    @MainActor
    private static func checkHistory(_ composition: WallpaperComposition) async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let library = WallpaperLibrary(directory: directory)
        let drafts = WallpaperDrafts(library: library)
        let editor = WallpaperEditor(composition: composition, drafts: drafts)
        await editor.restoreDraft()
        editor.generate(.newVariation, undo: nil, seed: 201)
        let variation = editor.composition
        editor.generate(.newColors, undo: nil, seed: 202)
        let colors = editor.composition
        editor.switchGenerator(to: WallpaperGeneration.wavesID, undo: nil, seed: 203)
        let switched = editor.composition
        await drafts.flush()
        let history = try await WallpaperLibrary(directory: directory).history()
        try check(history.count == 4, "Initial and generated wallpapers are recorded")
        try check(history.map(\.composition) == [switched, colors, variation, composition],
                  "History preserves exact compositions in newest-first order")
        try check(history.map(\.action) == ["Change Generator", "New Colors", "New Variation", "New Wallpaper"],
                  "History identifies each generation action")
        try check(Set(history.map(\.id)).count == history.count, "History entries have unique identities")
        try await library.recordGenerations([(variation, "First"), (colors, "Second"), (switched, "Third")])
        let batched = try await library.history()
        try check(Array(batched.prefix(3)).map(\.action) == ["Third", "Second", "First"],
                  "A batch preserves generation order with the newest entry first")
        try check(Array(batched.dropFirst(3)) == history, "A batch preserves existing history")
        let file = directory.appending(path: "generation-history.json")
        let futureArchive = Data(#"{"version":22}"#.utf8)
        try futureArchive.write(to: file)
        do {
            try await library.recordGeneration(composition, action: "New Wallpaper")
            throw Failure(description: "An unsupported history was overwritten")
        } catch WallpaperLibrary.LibraryError.unsupportedVersion(22) {}
        try check(Data(contentsOf: file) == futureArchive, "A rejected generation leaves newer history intact")
    }

    private static func checkBrushAndTone(_ composition: WallpaperComposition) async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let library = WallpaperLibrary(directory: directory)
        var edited = composition
        edited.adjustments.tone = .dark
        edited.brushStrokes = [BrushStroke(radius: 0.12, strength: 1.4,
            dabs: [BrushDab(center: GradientPoint(x: 0.5, y: 0.5), dx: 0.12, dy: 0.04)])]
        try check(edited.isValid, "An editable brush stroke is valid")
        try await library.save(edited, named: "Brush")
        let restored = try await WallpaperLibrary(directory: directory).entries()
        try check(restored.first?.composition == edited, "Brush stroke and tone survive reopening")
        let archive = try require(JSONSerialization.jsonObject(with: Data(contentsOf: directory.appending(path: "wallpaper-library.json"))) as? [String: Any])
        try check(archive["version"] as? Int == 13, "New tone and brush settings use a protected archive version")
        let plain = try GradientRenderer.image(for: edited.gradient, width: 100, height: 100,
                                               adjustments: edited.adjustments)
        let bent = try GradientRenderer.image(for: edited.gradient, width: 100, height: 100,
                                              adjustments: edited.adjustments, brushStrokes: edited.brushStrokes)
        try check(plain.dataProvider?.data != bent.dataProvider?.data, "Brush stroke affects rendered artwork")
        var invisible = edited.brushStrokes
        invisible[0].strength = 0
        let neutral = try GradientRenderer.image(for: edited.gradient, width: 100, height: 100,
                                                 adjustments: edited.adjustments, brushStrokes: invisible)
        try check(plain.dataProvider?.data == neutral.dataProvider?.data, "Zero brush strength restores the underlying artwork")
        var older = try require(JSONSerialization.jsonObject(with: JSONEncoder().encode(composition)) as? [String: Any])
        older.removeValue(forKey: "brushStrokes")
        let decoded = try JSONDecoder().decode(WallpaperComposition.self, from: JSONSerialization.data(withJSONObject: older))
        try check(decoded.brushStrokes.isEmpty, "Older compositions open without brush strokes")
        var filtered = composition
        filtered.adjustments.tone = .oled
        filtered.adjustments.toneIsPaletteFilter = true
        try await library.saveActive(filtered)
        let restoredFilter = try await library.active()
        let filterArchive = try require(JSONSerialization.jsonObject(with: Data(contentsOf: directory.appendingPathComponent("active-wallpaper.json"))) as? [String: Any])
        try check(restoredFilter == filtered && filterArchive["version"] as? Int == 20,
                  "Palette filters survive reopening in a protected archive version")
        var legacyJSON = try require(JSONSerialization.jsonObject(with: JSONEncoder().encode(filtered)) as? [String: Any])
        var oldLook = try require(legacyJSON["adjustments"] as? [String: Any])
        oldLook.removeValue(forKey: "toneIsPaletteFilter")
        oldLook.removeValue(forKey: "grainUsesExpandedRange")
        legacyJSON["adjustments"] = oldLook
        let oldComposition = try JSONDecoder().decode(WallpaperComposition.self, from: JSONSerialization.data(withJSONObject: legacyJSON))
        try check(!oldComposition.adjustments.toneIsPaletteFilter, "Old archives retain their tone rendering")
        let cleanOLED = WallpaperGeneration.randomizedLook(seed: 812, preserving: filtered.adjustments)
        try check(cleanOLED.grain == 0, "OLED generation starts without grain that brightens black pixels")
        var orb = filtered
        orb.generatorID = WallpaperGeneration.orbID
        orb.adjustments.grain = 100
        orb.adjustments.grainUsesExpandedRange = true
        try await library.saveActive(orb)
        let restoredOrb = try await library.active()
        let orbArchive = try require(JSONSerialization.jsonObject(with: Data(contentsOf: directory.appendingPathComponent("active-wallpaper.json"))) as? [String: Any])
        try check(restoredOrb == orb && orbArchive["version"] as? Int == 21,
                  "Orb and expanded grain survive reopening in a protected archive version")
        try check(!oldComposition.adjustments.grainUsesExpandedRange, "Old archives retain the original grain response")
        let legacyTone = try JSONDecoder().decode(WallpaperTone.self, from: Data(#""dark""#.utf8))
        try check(legacyTone == .default, "Previously saved Dark tone retains its rendering")
        let color = GradientColor(red: 0.2, green: 0.3, blue: 0.4)
        try check(GradientRenderer.tonalColor(color, tone: .default, shift: 0) == color,
                  "Default tone preserves the selected color")
        let brighter = GradientRenderer.tonalColor(color, tone: .light, shift: 0.2)
        let darker = GradientRenderer.tonalColor(color, tone: .dark, shift: -0.1)
        func luma(_ c: GradientColor) -> Double { c.red * 0.2126 + c.green * 0.7152 + c.blue * 0.0722 }
        let black = GradientRenderer.tonalColor(GradientColor(red: 0.1, green: 0.1, blue: 0.1), tone: .oled, shift: 0)
        try check(luma(brighter) > luma(color) + 0.07 && luma(darker) < luma(color) - 0.03 && luma(black) == 0,
                  "Tone creates light, dark and true-black palette variants")
        var glass = composition
        glass.adjustments.glassPanes = 24
        glass.adjustments.tone = .oled
        try await library.saveActive(glass)
        let restoredGlass = try await library.active()
        let glassArchive = try require(JSONSerialization.jsonObject(with: Data(contentsOf: directory.appendingPathComponent("active-wallpaper.json"))) as? [String: Any])
        try check(restoredGlass == glass && glassArchive["version"] as? Int == 18, "Glass panes and OLED tone survive reopening")
        var deviceDesign = composition
        deviceDesign.deviceFittings.iPhone.x = 0.2
        deviceDesign.prismStyle = .wavyLines
        try await library.saveActive(deviceDesign)
        let restoredDevice = try await library.active()
        let deviceArchive = try require(JSONSerialization.jsonObject(with: Data(contentsOf: directory.appendingPathComponent("active-wallpaper.json"))) as? [String: Any])
        try check(restoredDevice == deviceDesign && deviceArchive["version"] as? Int == 19,
                  "Device framing and Wavy Lines survive reopening in the protected archive version")
        let withGlass = try GradientRenderer.image(for: glass.gradient, width: 100, height: 100, adjustments: glass.adjustments)
        glass.adjustments.glassPanes = 0
        let withoutGlass = try GradientRenderer.image(for: glass.gradient, width: 100, height: 100, adjustments: glass.adjustments)
        try check(withGlass.dataProvider?.data != withoutGlass.dataProvider?.data, "Glass panes affect the rendered artwork")
    }

    private static func checkAurora(_ composition: WallpaperComposition) throws {
        var gradient = composition.gradient
        gradient.stops = GradientPalette.starter.first { $0.name == "Deep Ocean" }!.stops()
        let low = try GradientRenderer.image(for: gradient, width: 120, height: 120,
                                             adjustments: WallpaperAdjustments(complexity: 0, tone: .default),
                                             generatorID: WallpaperGeneration.auroraID)
        let high = try GradientRenderer.image(for: gradient, width: 120, height: 120,
                                              adjustments: WallpaperAdjustments(complexity: 100, tone: .default),
                                              generatorID: WallpaperGeneration.auroraID)
        let lowPixels = try require(low.dataProvider?.data) as Data
        let highPixels = try require(high.dataProvider?.data) as Data
        try check(lowPixels != highPixels, "Aurora complexity changes the curtain")
        var luminousColor = false
        for offset in stride(from: 0, to: highPixels.count, by: 4) {
            let red = Int(highPixels[offset]), green = Int(highPixels[offset + 1]), blue = Int(highPixels[offset + 2])
            if max(red, green, blue) > 160 && max(red, green, blue) - min(red, green, blue) > 15 {
                luminousColor = true
                break
            }
        }
        try check(luminousColor, "Aurora includes bright, palette-colored light")
    }

    private static func checkObjects(_ composition: WallpaperComposition) async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let library = WallpaperLibrary(directory: directory)
        for (number, generator) in [WallpaperGeneration.glassArcsID, WallpaperGeneration.planetsID,
                                    WallpaperGeneration.earthID, WallpaperGeneration.auroraID, WallpaperGeneration.magneticFieldsID].enumerated() {
            let seed = UInt64(320 + number)
            let generated = try require(WallpaperGeneration.switching(composition, to: generator, seed: seed))
            let again = try require(WallpaperGeneration.switching(composition, to: generator, seed: seed))
            try check(generated == again, "Generated object identities are deterministic")
            let objects = try require(generated.objects)
            try check(!objects.isEmpty && objects.allSatisfy(\.isValid), "Generator creates valid editable objects")
            let legacy = try GradientRenderer.image(for: generated.gradient, width: 120, height: 120,
                                                     adjustments: generated.adjustments, generatorID: generator)
            let layered = try GradientRenderer.image(for: generated.gradient, width: 120, height: 120,
                                                      adjustments: generated.adjustments, generatorID: generator, objects: objects)
            let legacyBytes = try require(legacy.dataProvider?.data) as Data
            let layerBytes = try require(layered.dataProvider?.data) as Data
            let difference = zip(legacyBytes, layerBytes).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }
            try check(Double(difference) / Double(legacyBytes.count) < 0.2,
                      "Extracted objects preserve the legacy appearance")
            if generator == WallpaperGeneration.glassArcsID || generator == WallpaperGeneration.magneticFieldsID {
                var symmetric = generated
                symmetric.setSymmetry(85)
                let expected = try GradientRenderer.image(for: symmetric.gradient, width: 120, height: 120,
                    adjustments: symmetric.adjustments, generatorID: generator)
                let actual = try GradientRenderer.image(for: symmetric.gradient, width: 120, height: 120,
                    adjustments: symmetric.adjustments, generatorID: generator, objects: symmetric.objects)
                let expectedBytes = try require(expected.dataProvider?.data) as Data
                let actualBytes = try require(actual.dataProvider?.data) as Data
                let error = zip(expectedBytes, actualBytes).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }
                try check(Double(error) / Double(expectedBytes.count) < 0.2,
                          "Symmetry moves generated objects consistently")
            }
            var edited = generated
            edited.objects?[0].center.x += 0.15
            edited.objects?[0].rotation = 30
            let moved = try GradientRenderer.image(for: edited.gradient, width: 120, height: 120,
                                                    adjustments: edited.adjustments, generatorID: generator, objects: edited.objects)
            try check(moved.dataProvider?.data != layered.dataProvider?.data, "Moving an object changes the rendering")
            edited.objects?[0].isVisible = false
            try await library.save(edited, named: generator)
            let restored = try await library.entries()
            try check(restored.first?.composition == edited, "Object position and visibility survive reopening")
        }
        let archive = try require(JSONSerialization.jsonObject(with: Data(contentsOf: directory.appending(path: "wallpaper-library.json"))) as? [String: Any])
        try check(archive["version"] as? Int == 17, "Planet models use a protected archive version")
    }

    private static func checkNewGeneratorFeatures(_ composition: WallpaperComposition) async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let library = WallpaperLibrary(directory: directory)
        let paper = try require(WallpaperGeneration.switching(composition, to: WallpaperGeneration.layeredPaperID, seed: 319))
        let sheets = try require(paper.objects)
        try check(sheets.count == 14 && sheets.allSatisfy { $0.kind == .paperLayer }, "Paper generates editable sheets")
        func render(_ design: WallpaperComposition) throws -> Data {
            let image = try GradientRenderer.image(for: design.gradient, width: 160, height: 160,
                adjustments: design.adjustments, generatorID: design.generatorID, objects: design.objects,
                magneticStyle: design.magneticStyle)
            return try require(image.dataProvider?.data) as Data
        }
        let original = try render(paper)
        var detailedPaper = paper
        detailedPaper.adjustments.complexity = 100
        detailedPaper.adjustments.symmetry = 100
        var simplePaper = detailedPaper
        simplePaper.adjustments.complexity = 0
        try check(try render(simplePaper) != render(detailedPaper), "Paper complexity remains effective at maximum symmetry")
        var movedPaper = paper
        movedPaper.objects?[6].center.y += 0.06
        movedPaper.objects?[6].rotation = 12
        try check(try render(movedPaper) != original, "Moving a paper sheet changes its cut edge")
        movedPaper.objects?[6].isVisible = false
        try check(try render(movedPaper) != original, "Paper sheet visibility affects the artwork")
        try await library.saveActive(movedPaper)
        let paperArchive = try require(JSONSerialization.jsonObject(with: Data(contentsOf: directory.appending(path: "active-wallpaper.json"))) as? [String: Any])
        let restoredPaper = try await library.active()
        try check(paperArchive["version"] as? Int == 16 && restoredPaper == movedPaper, "Paper layers persist in a protected archive")

        var fields = try require(WallpaperGeneration.switching(composition, to: WallpaperGeneration.magneticFieldsID, seed: 321))
        fields.objects?.append(WallpaperObject(kind: .magneticPole, center: GradientPoint(x: 0.48, y: 0.2), radius: 0.1, variant: 0))
        fields.objects?.append(WallpaperObject(kind: .magneticPole, center: GradientPoint(x: 0.62, y: 0.8), radius: 0.1, variant: 1))
        let allPoles = try render(fields)
        for index in 0..<4 {
            var hidden = fields
            hidden.objects?[index].isVisible = false
            try check(try render(hidden) != allPoles, "Each magnetic pole contributes to the field")
        }
        var renderedStyles: [Data] = []
        for style in MagneticStyle.allCases {
            fields.magneticStyle = style
            let bytes = try render(fields)
            try check(!renderedStyles.contains(bytes), "Magnetic styles render distinctly")
            renderedStyles.append(bytes)
        }
        try await library.saveActive(fields)
        let fieldArchive = try require(JSONSerialization.jsonObject(with: Data(contentsOf: directory.appending(path: "active-wallpaper.json"))) as? [String: Any])
        let restoredFields = try await library.active()
        let regenerated = try require(WallpaperGeneration.result(of: .newWallpaper, from: fields, seed: 322))
        try check(fieldArchive["version"] as? Int == 16 && restoredFields == fields && regenerated.magneticStyle == fields.magneticStyle,
                  "Magnetic styles survive saving and regeneration")
        var oldFields = try require(JSONSerialization.jsonObject(with: JSONEncoder().encode(fields)) as? [String: Any])
        oldFields.removeValue(forKey: "magneticStyle")
        let decodedFields = try JSONDecoder().decode(WallpaperComposition.self, from: JSONSerialization.data(withJSONObject: oldFields))
        try check(decodedFields.magneticStyle == .filaments, "Older compositions default to filament fields")
        let palettes = GradientPalette.starter
        try check(Set(palettes.map(\.id)).count == palettes.count && palettes.contains { $0.name == "Rainbow" && $0.colors.count >= 7 },
                  "Palette catalog has unique identifiers and a multi-color rainbow")
    }

    private static func checkSpaceAndFilm(_ composition: WallpaperComposition) async throws {
        func render(_ design: WallpaperComposition) throws -> Data {
            let image = try GradientRenderer.image(for: design.gradient, width: 128, height: 128,
                adjustments: design.adjustments, generatorID: design.generatorID, objects: design.objects)
            return try require(image.dataProvider?.data) as Data
        }
        for id in [WallpaperGeneration.dichroicFilmID, WallpaperGeneration.planetsID,
                   WallpaperGeneration.starfieldID, WallpaperGeneration.earthID] {
            var design = try require(WallpaperGeneration.switching(composition, to: id, seed: 500))
            design.adjustments = WallpaperAdjustments(complexity: 40, tone: .default)
            let original = try render(design)
            design.gradient.flipColors()
            try check(try render(design) == original && !WallpaperGeneration.usesEditablePalette(id),
                      "\(id) ignores editable palette colors")
            design.adjustments.complexity = WallpaperGeneration.isSpace(id) ? 200 : 100
            try check(design.isValid && (try render(design)) != original, "\(id) responds to detail")
        }
        var earth = try require(WallpaperGeneration.switching(composition, to: WallpaperGeneration.earthID, seed: 10))
        earth.adjustments = WallpaperAdjustments(tone: .default)
        earth.objects?[0].surfaceRotation = 0
        let first = try render(earth)
        earth.objects?[0].surfaceRotation = 90
        try check(try render(earth) != first, "Earth texture rotates with its surface")

        var planets = try require(WallpaperGeneration.switching(composition, to: WallpaperGeneration.planetsID, seed: 501))
        planets.adjustments = WallpaperAdjustments(tone: .default)
        planets.objects = [WallpaperObject(kind: .planet, center: GradientPoint(x: 0.5, y: 0.5), radius: 0.3)]
        planets.objects?[0].surfaceRotation = 0
        var appearances = Set<Data>()
        for model in PlanetModel.allCases {
            planets.objects?[0].planetModel = model
            appearances.insert(try render(planets))
        }
        try check(appearances.count == 8, "All eight selectable planet models render differently")
        let before = planets.objects![0].center
        planets.setSymmetry(80)
        try check(planets.objects![0].center != before, "Symmetry moves planets")
        planets.adjustments.complexity = 200
        let switched = try require(WallpaperGeneration.switching(planets, to: GradientGenerator.id, seed: 9))
        try check(switched.isValid && switched.adjustments.complexity == 100,
                  "Switching from extended space detail clamps unsupported values")

        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let library = WallpaperLibrary(directory: directory)
        try await library.saveActive(planets)
        let archive = try require(JSONSerialization.jsonObject(with: Data(contentsOf: directory.appending(path: "active-wallpaper.json"))) as? [String: Any])
        let restoredPlanet = try await library.active()
        try check(archive["version"] as? Int == 17 && restoredPlanet == planets,
                  "Planet model, rotation, and extended detail survive reopening")

        var glass = try require(WallpaperGeneration.switching(composition, to: WallpaperGeneration.glassArcsID, seed: 8))
        glass.adjustments = WallpaperAdjustments(complexity: 100, tone: .default)
        let arc = try require(glass.objects?.first)
        glass.objects = [arc]
        let one = try render(glass)
        var duplicate = arc
        duplicate.id = UUID()
        glass.objects?.append(duplicate)
        try check(try render(glass) == one, "Overlapping identical glass arcs do not compound their colors")
    }

    private static func checkPrism(_ composition: WallpaperComposition) throws {
        var altered = composition.gradient
        altered.flipColors()
        let first = try GradientRenderer.image(for: composition.gradient, width: 100, height: 100,
                                                generatorID: WallpaperGeneration.prismsID, prismStyle: .waves)
        let recolored = try GradientRenderer.image(for: altered, width: 100, height: 100,
                                                    generatorID: WallpaperGeneration.prismsID, prismStyle: .waves)
        let hypernova = try GradientRenderer.image(for: altered, width: 100, height: 100,
                                                    generatorID: WallpaperGeneration.prismsID, prismStyle: .hypernova)
        try check(first.dataProvider?.data != hypernova.dataProvider?.data, "Hypernova is distinct")
        var saved = composition
        saved.prismStyle = .hypernova
        let reopened = try JSONDecoder().decode(WallpaperComposition.self, from: JSONEncoder().encode(saved))
        try check(reopened.prismStyle == .hypernova, "Hypernova style survives saving")
        try check(first.dataProvider?.data == recolored.dataProvider?.data, "Prism ignores the chosen palette")
        var old = try require(JSONSerialization.jsonObject(with: JSONEncoder().encode(saved)) as? [String: Any])
        old["generatorID"] = WallpaperGeneration.prismsID
        for style in ["crystals", "blobs"] {
            old["prismStyle"] = style
            let object = WallpaperObject(kind: .aurora, center: GradientPoint(x: 0.5, y: 0.5), radius: 0.3)
            var objectJSON = try require(JSONSerialization.jsonObject(with: JSONEncoder().encode(object)) as? [String: Any])
            objectJSON["kind"] = style == "crystals" ? "prismCrystal" : "prismBlob"
            old["objects"] = [objectJSON]
            let migrated = try JSONDecoder().decode(WallpaperComposition.self, from: JSONSerialization.data(withJSONObject: old))
            try check(migrated.prismStyle == .waves && migrated.objects == nil, "Removed Prism styles reopen as Waves")
        }
    }

    private static func check(_ condition: @autoclosure () throws -> Bool, _ message: String) throws {
        guard try condition() else { throw Failure(description: message) }
    }

    private static func require<Value>(_ value: Value?) throws -> Value {
        guard let value else { throw Failure(description: "Expected a generated value") }
        return value
    }

    private struct Failure: Error, CustomStringConvertible {
        let description: String
    }
}
