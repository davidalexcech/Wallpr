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
                    Label {
                        Text("Gradient")
                            .foregroundStyle(appearance == .dark ? Color(white: 0.92) : Color(white: 0.15))
                    } icon: {
                        Image(systemName: "circle.lefthalf.filled").foregroundStyle(Color.accentColor)
                    }
                    .fontWeight(.medium)
                    .accessibilityAddTraits(.isSelected)
                    .listRowBackground(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.accentColor.opacity(appearance == .dark ? 0.25 : 0.13))
                            .padding(.horizontal, 4)
                    )
                } header: {
                    Text("Generators")
                        .foregroundStyle(appearance == .dark ? Color(white: 0.82) : Color(white: 0.28))
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 158, ideal: 180, max: 226)
        } detail: {
            EditorCanvas(editor: editor, previewDevice: $previewDevice)
                .frame(minWidth: 470, minHeight: 405)
                .navigationTitle("Gradient")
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
        .task { await editor.restoreDraft() }
        .safeAreaInset(edge: .bottom, spacing: 0) { WallpaperExportStatus(session: export) }
        .sheet(isPresented: $showsLibrary) {
            WallpaperLibraryView { composition in
                editor.change("Open Wallpaper", undo: undo) { $0 = composition }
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
        savedName = "\(editor.composition.gradient.geometry.shape.rawValue.capitalized) Gradient"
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
