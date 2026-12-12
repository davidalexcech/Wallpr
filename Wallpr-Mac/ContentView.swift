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
    @State private var showsSave = false
    @State private var showsSaved = false
    @State private var isSaving = false
    @State private var savedName = ""
    @State private var saveError: String?
    @State private var sidebarTab = SidebarTab.generators
    private enum SidebarTab: String, CaseIterable { case generators, history, library }

    var body: some View {
        NavigationSplitView {
            VStack(spacing: 0) {
                HStack(spacing: 6) {
                    sidebarButton(.generators, symbol: "square.grid.2x2", label: "Generators")
                    sidebarButton(.history, symbol: "clock.arrow.circlepath", label: "History")
                    sidebarButton(.library, symbol: "square.stack", label: "Library")
                }.padding(8)
                if sidebarTab == .generators {
                    List {
                        Section("Generators") {
                            ForEach(WallpaperGeneration.definitions, id: \.id) { generator in generatorRow(generator) }
                        }
                    }.listStyle(.sidebar)
                } else {
                    HStack {
                        Button(sidebarTab == .history ? "Open History…" : "Open Library…") {
                            WallpaperWindowCoordinator.shared.target(editor, undo: undo)
                            openWindow(id: sidebarTab == .history ? "history" : "library")
                        }
                        .buttonStyle(.borderless)
                        Spacer()
                        if sidebarTab == .library {
                            Button("Save to Library…", systemImage: "plus", action: requestSave)
                                .labelStyle(.iconOnly).buttonStyle(.borderless).disabled(isSaving)
                                .help("Save to Library")
                        }
                    }.padding(.horizontal, 10).padding(.bottom, 8)
                    WallpaperSidebar(kind: sidebarTab == .history ? .history : .library) { composition in
                        editor.change("Open Wallpaper", undo: undo) { $0 = composition }
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 158, ideal: 180, max: 226)
        } detail: {
            EditorCanvas(editor: editor, previewDevice: $previewDevice,
                         exportBusy: export.isBusy, exportDevice: requestDeviceExport,
                         exportAll: requestAllDevices, exportOriginal: requestExport)
                .frame(minWidth: 780, minHeight: 405)
                .navigationTitle(WallpaperGeneration.name(for: editor.composition.generatorID))
        }
        .navigationSplitViewStyle(.balanced)
        .toolbar {
            ToolbarItem {
                Button(previewDevice == nil ? "Device Previews" : "Canvas", systemImage: previewDevice == nil ? "rectangle.on.rectangle" : "square") {
                    previewDevice = previewDevice == nil ? .mac : nil
                }
                .help(previewDevice == nil ? "Preview on your devices" : "Return to the canvas")
            }
            ToolbarItem {
                Button("Export…", systemImage: "square.and.arrow.up") { previewDevice = .mac }
                    .keyboardShortcut("s")
                    .disabled(export.isBusy)
                    .help("Preview and export wallpapers")
            }

            ToolbarItemGroup(placement: .primaryAction) {
                Button(WallpaperGenerationAction.newWallpaper.title, systemImage: "arrow.clockwise") {
                    editor.generate(.newWallpaper, undo: undo)
                }
                .keyboardShortcut("r")
                .labelStyle(.titleAndIcon)
                .help("Generate a new wallpaper")

                Menu {
                    if WallpaperGeneration.usesEditablePalette(editor.composition.generatorID) {
                        generationAction(.newColors)
                        generationAction(.flipColors)
                    }
                    generationAction(.newVariation)
                    if WallpaperGeneration.usesEditablePalette(editor.composition.generatorID) {
                        Divider()
                        let canChangeGenerator = WallpaperGeneration.canChangeGenerator(from: editor.composition)
                        generationAction(.differentGenerator).disabled(!canChangeGenerator)
                        if !canChangeGenerator { Text("Requires another generator") }
                    }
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
                    $0.adjustments.tone = $0.adjustments.brightness < 0 ? .default : .light
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { WallpaperExportStatus(session: export) }
        .alert("Save to Library", isPresented: $showsSave) {
            TextField("Wallpaper Name", text: $savedName)
            Button("Cancel", role: .cancel) {}
            Button("Save", action: save)
                .disabled(savedName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        } message: {
            Text("Save an editable copy of this wallpaper.")
        }
        .alert("Saved to Library", isPresented: $showsSaved) {
            Button("Open Library") {
                WallpaperWindowCoordinator.shared.target(editor, undo: undo)
                openWindow(id: "library")
            }
            Button("Done", role: .cancel) {}
        } message: {
            Text("Your wallpaper is saved in Wallpr’s library on this Mac.")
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

    private func sidebarButton(_ tab: SidebarTab, symbol: String, label: String) -> some View {
        Button { withAnimation(.easeInOut(duration: 0.18)) { sidebarTab = tab } } label: {
            Image(systemName: symbol).font(.system(size: 16, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 40)
                .foregroundStyle(sidebarTab == tab ? Color.accentColor : Color.primary)
                .background(sidebarTab == tab ? Color.accentColor.opacity(0.16) : .clear, in: Capsule())
                .contentShape(Capsule())
        }.buttonStyle(.plain).wallprGlass().help(label).accessibilityLabel(label)
         .accessibilityAddTraits(sidebarTab == tab ? .isSelected : [])
    }

    private func generatorRow(_ generator: WallpaperGeneratorDefinition) -> some View {
        let id = generator.id
        let selected = editor.composition.generatorID == id
        return Button {
            editor.switchGenerator(to: id, undo: undo)
        } label: {
            HStack {
                Label(generator.name, systemImage: generator.symbol)
                if generator.isBeta {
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

    private func requestDeviceExport(_ device: WallpaperDevice) {
        let composition = editor.composition.fitted(for: device)
        export.chooseFile(for: composition, from: NSApp.keyWindow, fixedSize: device.exportSize,
                          name: "Wallpr - \(device.exportName)") { _, format in
            editor.change("Set Export Format", undo: undo) { $0.exportFormat = format }
        }
    }

    private func requestAllDevices() {
        export.chooseDeviceFolder(for: editor.composition, from: NSApp.keyWindow)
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
                NotificationCenter.default.post(name: .wallpaperLibraryChanged, object: nil)
                showsSaved = true
            } catch {
                saveError = error.localizedDescription
            }
        }
    }
}

extension View {
    @ViewBuilder func wallprGlass() -> some View {
        if #available(macOS 26.0, *) {
            self.glassEffect(.regular.interactive(), in: .capsule)
        } else {
            self.background(.regularMaterial, in: RoundedRectangle(cornerRadius: 9))
        }
    }
}
