import CoreGraphics
import Foundation

enum WallpaperEditing {
    static func run() async throws {
        let composition = try checkStopEdits()
        try checkRendering(composition)
        try checkGenerationActions(composition)
        try await checkUndo(composition)
        try await checkLibrary(composition)
        try await checkDraft(composition)
        print("Passed stop and palette editing, framing, adjustments, grouped undo, and library round trip")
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
            try check(restored == source, "New Colors preserves the seed, geometry, look, and selection")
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
            looks.insert(fresh.adjustments.saturation)
            try check(fresh.adjustments.brightness == source.adjustments.brightness &&
                      fresh.adjustments.locks == source.adjustments.locks && fresh.exportSize == source.exportSize &&
                      fresh.exportFormat == source.exportFormat &&
                      (-10...14).contains(fresh.adjustments.saturation) && (0...8).contains(fresh.adjustments.grain),
                      "New Wallpaper rolls subtle values for unlocked adjustments")
        }
        try check(shapes == Set(GradientShape.allCases) && looks.count > 1, "Random variations explore shapes and new wallpapers vary the look")

        try check(!WallpaperGeneration.canChangeGenerator(from: source) &&
                  WallpaperGeneration.result(of: .differentGenerator, from: source, seed: 101) == nil,
                  "Changing generator is unavailable in the shipped catalog")
        let radialFixture = ColorCompatibleGenerator(id: "test-radial", accepts: { $0 == currentColors }, generate: { seed, stops in
            GradientGenerator.vary(stops: stops, seed: seed, selection: .radial)
        })
        let incompatible = ColorCompatibleGenerator(id: "test-incompatible", accepts: { _ in false }, generate: { seed, _ in
            GradientGenerator.generate(seed: seed)
        })
        let catalog = WallpaperGeneration.generators + [incompatible, radialFixture]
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
            changed.adjustments[adjustment] = adjustment == .grain ? 80 : -75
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
        try check(generated.adjustments.grain == 42 && (-10...10).contains(generated.adjustments.brightness) &&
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

        let file = directory.appending(path: "wallpaper-library.json")
        let futureArchive = Data(#"{"version":2}"#.utf8)
        try futureArchive.write(to: file)
        do {
            try await library.save(composition, named: "Future")
            throw Failure(description: "An unsupported library version was overwritten")
        } catch WallpaperLibrary.LibraryError.unsupportedVersion(2) {}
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
        let futureArchive = Data(#"{"version":2}"#.utf8)
        try futureArchive.write(to: file)
        do {
            try await library.saveActive(edited)
            throw Failure(description: "An unsupported active wallpaper was overwritten")
        } catch WallpaperLibrary.LibraryError.unsupportedVersion(2) {}
        try check(Data(contentsOf: file) == futureArchive, "A new draft leaves an unsupported saved draft intact")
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
