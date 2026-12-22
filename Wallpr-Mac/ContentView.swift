import AppKit
import SwiftUI

struct ContentView: View {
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
    @State private var outdatedStores: [String] = []
    @State private var showsDataReset = false
    @State private var sidebarTab = SidebarTab.generators
    @State private var generatorSearch = ""
    @State private var collapsedSearchCategories: Set<WallpaperGeneratorCategory> = []
    @State private var expandedGeneratorCategories: Set<WallpaperGeneratorCategory> = [.colorAndForm]
    @FocusState private var focusedGenerator: String?
    private enum SidebarTab: String, CaseIterable { case generators, history, library }

    var body: some View {
        NavigationSplitView {
            VStack(spacing: 0) {
                HStack(spacing: 6) {
                    sidebarButton(.generators, label: "Generators", symbol: "square.grid.2x2")
                    sidebarButton(.history, label: "History", symbol: "clock.arrow.circlepath")
                    sidebarButton(.library, label: "Library", symbol: "square.stack")
                }.padding(8)
                if sidebarTab == .generators {
                    generatorGallery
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
            do {
                outdatedStores = try await WallpaperLibrary.shared.outdatedStores()
                if outdatedStores.isEmpty { await editor.restoreDraft() }
                else { showsDataReset = true }
            } catch {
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
            Text("Some Wallpr data can’t be opened, for example because it uses a removed generator or an older format. Create new data for the affected files? Existing files will be kept as backups in Wallpr’s Application Support folder.")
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

    private func sidebarButton(_ tab: SidebarTab, label: String, symbol: String) -> some View {
        Button { withAnimation(.easeInOut(duration: 0.18)) { sidebarTab = tab } } label: {
            Image(systemName: symbol).font(.system(size: 14, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 36)
                .foregroundStyle(sidebarTab == tab ? Color.accentColor : Color.primary)
                .background(sidebarTab == tab ? Color.accentColor.opacity(0.16) : .clear, in: Capsule())
                .contentShape(Capsule())
        }.buttonStyle(.plain).wallprGlass().help(label).accessibilityLabel(label)
         .accessibilityAddTraits(sidebarTab == tab ? .isSelected : [])
    }

    private var generatorGallery: some View {
        let query = generatorSearch.trimmingCharacters(in: .whitespacesAndNewlines)
        let matching = WallpaperGeneration.definitions.filter {
            query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) ||
            $0.category.rawValue.localizedCaseInsensitiveContains(query)
        }
        return VStack(spacing: 0) {
        TextField("Search generators", text: $generatorSearch)
            .textFieldStyle(.roundedBorder)
            .accessibilityLabel("Search generators")
            .padding(.horizontal, 10).padding(.top, 8)
        if matching.isEmpty {
            ContentUnavailableView.search(text: generatorSearch)
        } else {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Generators").font(.headline)
                    Text("New Wallpaper refreshes the gallery")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .padding(.horizontal, 2).padding(.bottom, 2)

                ForEach(WallpaperGeneratorCategory.allCases) { category in
                    let items = matching.filter { $0.category == category }
                    if !items.isEmpty {
                    let expanded = query.isEmpty ? expandedGeneratorCategories.contains(category) : !collapsedSearchCategories.contains(category)
                    VStack(alignment: .leading, spacing: 0) {
                        Button {
                            if query.isEmpty {
                                if expanded { expandedGeneratorCategories.remove(category) }
                                else { expandedGeneratorCategories.insert(category) }
                            } else {
                                if expanded { collapsedSearchCategories.insert(category) }
                                else { collapsedSearchCategories.remove(category) }
                            }
                        } label: {
                            HStack {
                                Image(systemName: expanded ? "chevron.down" : "chevron.right")
                                    .font(.caption.weight(.semibold))
                                Text(category.rawValue).font(.subheadline.weight(.semibold))
                                Spacer(minLength: 4)
                                Text("\(items.count)").font(.caption).foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityValue(expanded ? "Expanded" : "Collapsed")
                        if expanded {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 10) {
                            ForEach(items, id: \.id) { generator in generatorCard(generator) }
                        }
                        .padding(.top, 8)
                        }
                    }
                    }
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 12)
        }
        .accessibilityLabel("Generator gallery")
        }
        }
    }

    private func generatorCard(_ generator: WallpaperGeneratorDefinition) -> some View {
        let selected = editor.composition.generatorID == generator.id
        return Button {
            editor.selectGalleryGenerator(to: generator.id, undo: undo)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                if let candidate = editor.gallery[generator.id] {
                    GradientPreview(composition: candidate, isEditing: false, isThumbnail: true)
                        .aspectRatio(1, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                        .accessibilityHidden(true)
                } else {
                    RoundedRectangle(cornerRadius: 7).fill(.quaternary).aspectRatio(1, contentMode: .fit)
                }
                HStack(spacing: 3) {
                    Text(generator.name).lineLimit(1).minimumScaleFactor(0.82)
                    if generator.isBeta { Text("Beta").font(.caption2).foregroundStyle(.secondary) }
                }
                .font(.caption.weight(.medium))
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(5)
            .background(selected ? Color.accentColor.opacity(0.15) : Color.primary.opacity(0.035),
                        in: RoundedRectangle(cornerRadius: 10))
            .overlay {
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(selected || focusedGenerator == generator.id ? Color.accentColor : Color.clear,
                                  lineWidth: selected ? 2 : 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .focused($focusedGenerator, equals: generator.id)
        .disabled(editor.gallery[generator.id] == nil || editor.isEditing)
        .help(selected ? "Current generator: \(generator.name)" : "Open \(generator.name)")
        .accessibilityLabel(generator.name)
        .accessibilityValue(selected ? "Selected" : "")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func expandSelectedGeneratorCategory() {
        if let category = WallpaperGeneration.definition(for: editor.composition.generatorID)?.category {
            expandedGeneratorCategories.insert(category)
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
