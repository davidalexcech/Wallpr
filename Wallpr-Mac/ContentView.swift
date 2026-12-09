import AppKit
import SwiftUI

struct ContentView: View {
    @Environment(\.colorScheme) private var appearance
    @Environment(\.openWindow) private var openWindow
    @Environment(\.undoManager) private var undo
    @StateObject private var editor = WallpaperEditor(drafts: .shared)
    @StateObject private var export = WallpaperExportSession()
    @ObservedObject private var drafts = WallpaperDrafts.shared
    @State private var previewDevice: WallpaperDevice?
    @State private var showsLibrary = false
    @State private var showsSave = false
    @State private var isSaving = false
    @State private var savedName = ""
    @State private var saveError: String?

    var body: some View {
        NavigationSplitView {
            List {
                Section {
                    generatorRow(GradientGenerator.id, symbol: "circle.lefthalf.filled")
                    generatorRow(WallpaperGeneration.wavesID, symbol: "water.waves")
                    generatorRow(WallpaperGeneration.contoursID, symbol: "mountain.2")
                    generatorRow(WallpaperGeneration.auroraID, symbol: "sparkles")
                    generatorRow(WallpaperGeneration.orbitsID, symbol: "circle.dotted")
                    generatorRow(WallpaperGeneration.prismsID, symbol: "triangle")
                    generatorRow(WallpaperGeneration.liquidInkID, symbol: "drop")
                    generatorRow(WallpaperGeneration.causticsID, symbol: "sun.max")
                    generatorRow(WallpaperGeneration.liquidMetalID, symbol: "drop.fill")
                    generatorRow(WallpaperGeneration.dichroicFilmID, symbol: "sparkle")
                    generatorRow(WallpaperGeneration.layeredPaperID, symbol: "square.3.layers.3d")
                    generatorRow(WallpaperGeneration.magneticFieldsID, symbol: "lines.measurement.horizontal")
                    generatorRow(WallpaperGeneration.glassArcsID, symbol: "circle.lefthalf.striped.horizontal")
                    generatorRow(WallpaperGeneration.planetsID, symbol: "globe.americas")
                    generatorRow(WallpaperGeneration.starfieldID, symbol: "sparkles")
                    generatorRow(WallpaperGeneration.earthID, symbol: "globe.europe.africa")
                } header: {
                    Text("Generators")
                        .foregroundStyle(appearance == .dark ? Color(white: 0.82) : Color(white: 0.28))
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 158, ideal: 180, max: 226)
        } detail: {
            EditorCanvas(editor: editor, previewDevice: $previewDevice)
                .frame(minWidth: 780, minHeight: 405)
                .navigationTitle(WallpaperGeneration.name(for: editor.composition.generatorID))
        }
        .navigationSplitViewStyle(.balanced)
        .toolbar {
            ToolbarItem {
                Menu("Preview", systemImage: previewDevice?.symbol ?? "rectangle") {
                    Picker("Preview", selection: $previewDevice) {
                        Text("Canvas").tag(nil as WallpaperDevice?)
                        ForEach(WallpaperDevice.allCases) { device in
                            Label(device.name, systemImage: device.symbol).tag(Optional(device))
                        }
                    }
                    .pickerStyle(.inline)
                }
                .accessibilityValue(previewDevice?.name ?? "Canvas")
                .help("Preview the wallpaper on a device")
            }

            ToolbarItem {
                Button("Export…", systemImage: "square.and.arrow.up", action: requestExport)
                    .keyboardShortcut("s")
                    .disabled(export.isBusy)
                    .help("Export the wallpaper as an image")
            }

            ToolbarItem {
                Menu("Library", systemImage: "square.stack") {
                    Button("Open Library…") { showsLibrary = true }
                    Button("Save to Library…", action: requestSave)
                        .disabled(isSaving)
                    Divider()
                    Button("Legacy History…") { openWindow(id: "history") }
                        .keyboardShortcut("o")
                }
            }

            ToolbarItemGroup(placement: .primaryAction) {
                Button(WallpaperGenerationAction.newWallpaper.title, systemImage: "arrow.clockwise") {
                    editor.generate(.newWallpaper, undo: undo)
                }
                .keyboardShortcut("r")
                .labelStyle(.titleAndIcon)
                .help("Generate a new wallpaper")

                Menu {
                    generationAction(.newColors)
                    generationAction(.newVariation)
                    generationAction(.flipColors)
                    Divider()
                    let canChangeGenerator = WallpaperGeneration.canChangeGenerator(from: editor.composition)
                    generationAction(.differentGenerator).disabled(!canChangeGenerator)
                    if !canChangeGenerator { Text("Requires another generator") }
                } label: {
                    Label("More Wallpaper Actions", systemImage: "chevron.down")
                }
                .labelStyle(.iconOnly)
                .menuIndicator(.hidden)
                .help("More wallpaper actions")
            }
        }
        .task {
            await editor.restoreDraft()
            guard !Task.isCancelled else { return }
            if editor.composition.adjustments.tone == nil {
                editor.change("Set Tone", undo: nil) {
                    $0.adjustments.tone = $0.adjustments.brightness < 0 ? .dark : .light
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { WallpaperExportStatus(session: export) }
        .sheet(isPresented: $showsLibrary) {
            WallpaperLibraryView { composition in
                var selected = composition
                if selected.adjustments.tone == nil {
                    selected.adjustments.tone = selected.adjustments.brightness < 0 ? .dark : .light
                }
                editor.change("Open Wallpaper", undo: undo) { $0 = selected }
            }
        }
        .alert("Save to Library", isPresented: $showsSave) {
            TextField("Wallpaper Name", text: $savedName)
            Button("Cancel", role: .cancel) {}
            Button("Save", action: save)
                .disabled(savedName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        } message: {
            Text("Save an editable copy of this wallpaper.")
        }
        .alert("Couldn’t Save Wallpaper", isPresented: Binding(
            get: { saveError != nil }, set: { if !$0 { saveError = nil } }
        )) {
            Button("OK") { saveError = nil }
        } message: {
            Text(saveError ?? "")
        }
        .alert("Couldn’t Export Wallpaper", isPresented: Binding(
            get: { export.errorMessage != nil }, set: { if !$0 { export.errorMessage = nil } }
        )) {
            Button("OK") { export.errorMessage = nil }
        } message: {
            Text(export.errorMessage ?? "")
        }
        .alert("Wallpaper Autosave", isPresented: Binding(
            get: { drafts.errorMessage != nil }, set: { if !$0 { drafts.errorMessage = nil } }
        )) {
            Button("OK") { drafts.errorMessage = nil }
        } message: {
            Text(drafts.errorMessage ?? "")
        }
    }

    private func generatorRow(_ id: String, symbol: String) -> some View {
        let selected = editor.composition.generatorID == id
        return Button {
            guard let result = WallpaperGeneration.switching(editor.composition, to: id, seed: UInt64.random(in: .min ... .max)) else { return }
            editor.change("Change Generator", undo: undo) { $0 = result }
        } label: {
            HStack {
                Label(WallpaperGeneration.name(for: id), systemImage: symbol)
                if id != GradientGenerator.id && id != WallpaperGeneration.wavesID && id != WallpaperGeneration.contoursID {
                    Spacer(minLength: 4)
                    Text("Beta").font(.caption2.weight(.medium)).foregroundStyle(.secondary)
                        .accessibilityLabel("Beta")
                }
            }
                .foregroundStyle(appearance == .dark ? Color(white: 0.92) : Color(white: 0.15))
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .fontWeight(.medium)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .listRowBackground(
            RoundedRectangle(cornerRadius: 8)
                .fill(selected ? Color.accentColor.opacity(appearance == .dark ? 0.25 : 0.13) : Color.clear)
                .padding(.horizontal, 4)
        )
    }

    private func generationAction(_ action: WallpaperGenerationAction) -> some View {
        Button(action.title) { editor.generate(action, undo: undo) }
    }

    private func requestExport() {
        export.chooseFile(for: editor.composition, from: NSApp.keyWindow) { size, format in
            editor.change("Set Export Options", undo: undo) {
                $0.exportSize = size
                $0.exportFormat = format
            }
        }
    }

    private func requestSave() {
        let name = WallpaperGeneration.name(for: editor.composition.generatorID)
        savedName = editor.composition.generatorID == GradientGenerator.id ?
            "\(editor.composition.gradient.geometry.shape.rawValue.capitalized) \(name)" : name
        showsSave = true
    }

    private func save() {
        let composition = editor.composition
        let name = savedName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        isSaving = true
        Task {
            defer { isSaving = false }
            do {
                try await WallpaperLibrary.shared.save(composition, named: name)
            } catch {
                saveError = error.localizedDescription
            }
        }
    }
}
