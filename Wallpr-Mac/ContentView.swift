import AppKit
import SwiftUI

struct ContentView: View {
    @Environment(\.openWindow) private var openWindow
    @Environment(\.undoManager) private var undo
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var editor = WallpaperEditor(drafts: .shared)
    @StateObject private var export = WallpaperExportSession()
    @ObservedObject private var drafts = WallpaperDrafts.shared
    @State private var previewDevice: WallpaperDevice?
    @State private var showsCanvasPicker = false
    @State private var showsExport = false
    @State private var pendingExport: (@MainActor () -> Void)?
    @State private var showsSave = false
    @State private var showsSaved = false
    @State private var isSaving = false
    @State private var savedName = ""
    @State private var saveError: String?
    @State private var outdatedStores: [String] = []
    @State private var showsDataReset = false
    @State private var sidebarTab = SidebarTab.generators
    @State private var generatorSearch = ""
    @State private var collapsedSearchCategories: Set<WallpaperGeneratorCategory> = []
    @State private var expandedGeneratorCategories: Set<WallpaperGeneratorCategory> = [.colorAndForm]
    @State private var inspectorVisible = true
    private enum SidebarTab: String, CaseIterable { case generators, history, library }

    var body: some View {
        NavigationSplitView {
            VStack(spacing: 0) {
                StudioTabs(
                    selection: $sidebarTab,
                    options: [
                        (.generators, "Generators", "square.grid.2x2"),
                        (.history, "History", "clock.arrow.circlepath"),
                        (.library, "Library", "square.stack"),
                    ], showTitles: false
                )
                .padding(10)
                if sidebarTab == .generators {
                    GeneratorGallery(
                        editor: editor, gallery: editor.gallery, selectedID: editor.composition.generatorID,
                        isEditing: editor.isEditing, generatorSearch: $generatorSearch,
                        collapsedSearchCategories: $collapsedSearchCategories,
                        expandedGeneratorCategories: $expandedGeneratorCategories)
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
            .navigationSplitViewColumnWidth(min: 210, ideal: 270, max: 360)
        } detail: {
            EditorCanvas(
                editor: editor, previewDevice: $previewDevice,
                inspectorVisible: inspectorVisible, isSaving: isSaving, save: requestSave
            )
            .frame(minWidth: 780, minHeight: 405)
            .navigationTitle(WallpaperGeneration.name(for: editor.composition.generatorID))
        }
        .navigationSplitViewStyle(.balanced)
        .toolbar {
            ToolbarItem {
                Button("Toggle Inspector", systemImage: "sidebar.right") {
                    withAnimation(reduceMotion ? nil : .snappy(duration: 0.3)) { inspectorVisible.toggle() }
                }
                .keyboardShortcut("i", modifiers: [.command, .option])
                .help(inspectorVisible ? "Hide inspector" : "Show inspector")
            }
            ToolbarItem {
                Button {
                    showsCanvasPicker.toggle()
                } label: {
                    HStack(spacing: 5) {
                        Label(previewDevice?.name ?? "6K Canvas", systemImage: previewDevice?.symbol ?? "square")
                        Image(systemName: "chevron.down").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                    }
                }
                .help("Choose a canvas or device preview")
                .popover(isPresented: $showsCanvasPicker, arrowEdge: .bottom) { canvasPicker }
            }
            ToolbarItem {
                Button("Export…", systemImage: "square.and.arrow.up") { showsExport = true }
                    .keyboardShortcut("s")
                    .disabled(export.isBusy)
                    .help("Preview and export wallpapers")
            }

            ToolbarItemGroup(placement: .primaryAction) {
                Button(WallpaperGenerationAction.newWallpaper.title, systemImage: "sparkles") {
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
        .sheet(
            isPresented: $showsExport,
            onDismiss: {
                let action = pendingExport
                pendingExport = nil
                action?()
            }
        ) {
            DeviceWorkspace(
                editor: editor, composition: editor.composition, exportBusy: export.isBusy,
                exportDevice: { device in closeExportThen { requestDeviceExport(device) } },
                exportAll: { closeExportThen(requestAllDevices) },
                exportOriginal: { closeExportThen(requestExport) },
                editDevice: { device in
                    showsExport = false
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) { previewDevice = device }
                },
                editOriginal: {
                    showsExport = false
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) { previewDevice = nil }
                }, done: { showsExport = false }
            )
            .frame(minWidth: 940, minHeight: 440)
        }
        .task {
            do {
                outdatedStores = try await WallpaperLibrary.shared.outdatedStores()
                if outdatedStores.isEmpty { await editor.restoreDraft() } else { showsDataReset = true }
            } catch is CancellationError {
                return
            } catch {
                drafts.errorMessage = "Wallpr couldn’t check your saved data. \(error.localizedDescription)"
                await editor.restoreDraft()
            }
            guard !Task.isCancelled else { return }
            expandSelectedGeneratorCategory()
        }
        .alert("Wallpr Data Needs Attention", isPresented: $showsDataReset) {
            Button("Not Now", role: .cancel) {}
            Button("Create New Data") {
                Task {
                    do {
                        try await WallpaperLibrary.shared.resetOutdatedStores(outdatedStores)
                        NotificationCenter.default.post(name: .wallpaperLibraryChanged, object: nil)
                        NotificationCenter.default.post(name: .wallpaperHistoryChanged, object: nil)
                        await editor.restoreDraft()
                    } catch { drafts.errorMessage = error.localizedDescription }
                }
            }
        } message: {
            Text(
                "Some Wallpr data can’t be opened, for example because it uses a removed generator or an older format. Create new data for the affected files? Existing files will be kept as backups in Wallpr’s Application Support folder."
            )
        }
        .onChange(of: editor.composition.generatorID) { _, _ in expandSelectedGeneratorCategory() }
        .onChange(of: generatorSearch) { _, _ in collapsedSearchCategories.removeAll() }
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
        .alert(
            "Couldn’t Save Wallpaper",
            isPresented: Binding(
                get: { saveError != nil }, set: { if !$0 { saveError = nil } }
            )
        ) {
            Button("OK") { saveError = nil }
        } message: {
            Text(saveError ?? "")
        }
        .alert(
            "Couldn’t Export Wallpaper",
            isPresented: Binding(
                get: { export.errorMessage != nil }, set: { if !$0 { export.errorMessage = nil } }
            )
        ) {
            Button("OK") { export.errorMessage = nil }
        } message: {
            Text(export.errorMessage ?? "")
        }
        .alert(
            "Wallpaper Autosave",
            isPresented: Binding(
                get: { drafts.errorMessage != nil }, set: { if !$0 { drafts.errorMessage = nil } }
            )
        ) {
            Button("OK") { drafts.errorMessage = nil }
        } message: {
            Text(drafts.errorMessage ?? "")
        }
    }

    private var canvasPicker: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Choose Canvas", systemImage: "rectangle.on.rectangle").font(.headline)
            LazyVGrid(columns: [GridItem(.fixed(135)), GridItem(.fixed(135))], spacing: 10) {
                canvasChoice(nil)
                ForEach(WallpaperDevice.allCases) { canvasChoice($0) }
            }
        }
        .padding(14)
    }

    private func canvasChoice(_ device: WallpaperDevice?) -> some View {
        let selected = previewDevice == device
        return Button {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) { previewDevice = device }
            showsCanvasPicker = false
        } label: {
            VStack(spacing: 5) {
                Group {
                    if let device {
                        DeviceShowcase(
                            device: device, composition: editor.composition.fitted(for: device),
                            isEditing: editor.isEditing, isThumbnail: true)
                    } else {
                        GradientPreview(composition: editor.composition, isEditing: editor.isEditing, isThumbnail: true)
                            .aspectRatio(1, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 5))
                            .padding(8)
                    }
                }.frame(height: 76)
                Label(device?.name ?? "6K Square", systemImage: device?.symbol ?? "square")
                    .font(.caption).lineLimit(1)
            }
            .frame(maxWidth: .infinity).padding(7)
            .background(
                selected ? Color.accentColor.opacity(0.16) : Color.primary.opacity(0.04),
                in: RoundedRectangle(cornerRadius: 10)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10).strokeBorder(selected ? Color.accentColor : .clear, lineWidth: 1))
        }.buttonStyle(WallpaperCardButtonStyle())
            .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func expandSelectedGeneratorCategory() {
        if let category = WallpaperGeneration.definition(for: editor.composition.generatorID)?.category {
            expandedGeneratorCategories.insert(category)
        }
    }

    private func generationAction(_ action: WallpaperGenerationAction) -> some View {
        Button(action.title, systemImage: action.symbol) { editor.generate(action, undo: undo) }
    }

    private func requestExport() {
        export.chooseFile(for: editor.composition, from: NSApp.keyWindow) { size, format in
            editor.change("Set Export Options", undo: undo) {
                $0.exportSize = size
                $0.exportFormat = format
            }
        }
    }

    private func closeExportThen(_ action: @escaping @MainActor () -> Void) {
        pendingExport = action
        showsExport = false
    }

    private func requestDeviceExport(_ device: WallpaperDevice) {
        let composition = editor.composition.fitted(for: device)
        export.chooseFile(
            for: composition, from: NSApp.keyWindow, fixedSize: device.exportSize,
            shapeViewport: device.size, name: "Wallpr - \(device.exportName)"
        ) { _, format in
            editor.change("Set Export Format", undo: undo) { $0.exportFormat = format }
        }
    }

    private func requestAllDevices() {
        export.chooseDeviceFolder(for: editor.composition, from: NSApp.keyWindow)
    }

    private func requestSave() {
        let name = WallpaperGeneration.name(for: editor.composition.generatorID)
        savedName =
            editor.composition.generatorID == GradientGenerator.id
            ? "\(editor.composition.gradient.geometry.shape.rawValue.capitalized) \(name)" : name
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
