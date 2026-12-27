import SwiftUI
import AppKit

struct WallpaperLibraryView: View {
    private enum SortOrder: String, CaseIterable {
        case newest = "Newest First"
        case oldest = "Oldest First"
        case name = "Name"
    }
    private enum ShapeFilter: String, CaseIterable {
        case all = "All Shapes"
        case linear = "Linear"
        case radial = "Radial"
        case angular = "Angular"
    }
    let onOpen: (WallpaperComposition) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var entries: [SavedWallpaper]?
    @State private var selected: SavedWallpaper.ID?
    @State private var revision = 0
    @State private var loadError: String?
    @State private var search = ""
    @State private var sortOrder: SortOrder = .newest
    @State private var shapeFilter: ShapeFilter = .all
    @State private var generatorFilter = ""
    @State private var renameTarget: SavedWallpaper?
    @State private var renameText = ""
    @State private var deleteTarget: SavedWallpaper?
    @State private var operationError: String?
    @State private var isWorking = false
    @State private var restoreURL: URL?

    private var filteredEntries: [SavedWallpaper] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = (entries ?? []).filter {
            (query.isEmpty || $0.name.localizedCaseInsensitiveContains(query)) &&
            (generatorFilter.isEmpty || $0.composition.generatorID == generatorFilter) &&
            (shapeFilter == .all || ($0.composition.generatorID == GradientGenerator.id &&
                                     $0.composition.gradient.geometry.shape.rawValue == shapeFilter.rawValue.lowercased()))
        }
        return matches.sorted { left, right in
            switch sortOrder {
            case .newest:
                if left.savedAt != right.savedAt { return left.savedAt > right.savedAt }
            case .oldest:
                if left.savedAt != right.savedAt { return left.savedAt < right.savedAt }
            case .name:
                let comparison = left.name.localizedStandardCompare(right.name)
                if comparison != .orderedSame { return comparison == .orderedAscending }
            }
            return left.id.uuidString < right.id.uuidString
        }
    }

    var body: some View {
        let filteredEntries = self.filteredEntries
        let selectedEntry = filteredEntries.first { $0.id == selected }
        VStack(spacing: 0) {
            Group {
                if let loadError {
                    ContentUnavailableView {
                        Label("Couldn’t Open Library", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text(loadError)
                    } actions: {
                        Button("Try Again", systemImage: "arrow.clockwise") { revision += 1 }
                    }
                } else if let entries {
                    if entries.isEmpty {
                        ContentUnavailableView("No Saved Wallpapers", systemImage: "square.stack",
                                               description: Text("Use Save to Library to keep an editable wallpaper."))
                    } else {
                        VStack(spacing: 0) {
                        HStack {
                            TextField("Search wallpapers", text: $search)
                                .textFieldStyle(.roundedBorder)
                            Picker("Generator", selection: $generatorFilter) {
                                Text("All Generators").tag("")
                                ForEach(WallpaperGeneration.generators, id: \.id) { generator in
                                    Text(WallpaperGeneration.name(for: generator.id)).tag(generator.id)
                                }
                            }
                            .labelsHidden()
                            .accessibilityLabel("Filter by generator")
                            .fixedSize()
                            Picker("Shape", selection: $shapeFilter) {
                                ForEach(ShapeFilter.allCases, id: \.self) { filter in
                                    Text(filter.rawValue).tag(filter)
                                }
                            }
                            .labelsHidden()
                            .accessibilityLabel("Filter by shape")
                            .fixedSize()
                            Picker("Sort", selection: $sortOrder) {
                                ForEach(SortOrder.allCases, id: \.self) { order in
                                    Text(order.rawValue).tag(order)
                                }
                            }
                            .fixedSize()
                        }
                        .padding(12)
                        if filteredEntries.isEmpty {
                            ContentUnavailableView("No Matching Wallpapers", systemImage: "magnifyingglass",
                                                   description: Text("Try a different search, generator, or shape."))
                        } else {
                        List(filteredEntries, selection: $selected) { entry in
                            HStack(spacing: 10) {
                                GradientPreview(composition: entry.composition, isEditing: false,
                                                viewport: entry.composition.exportSize, isThumbnail: true)
                                    .aspectRatio(entry.composition.exportSize.aspect, contentMode: .fit)
                                    .clipShape(RoundedRectangle(cornerRadius: 4))
                                    .frame(width: 56, height: 34)
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading) {
                                    Text(entry.name)
                                    Text(entry.composition.generatorID == GradientGenerator.id ?
                                         "Gradient · \(entry.composition.gradient.geometry.shape.rawValue.capitalized)" :
                                         WallpaperGeneration.name(for: entry.composition.generatorID))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(entry.savedAt.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 3)
                            .tag(entry.id)
                        }
                        .listStyle(.inset)
                        .accessibilityLabel("Saved Wallpapers")
                        }
                        }
                    }
                } else {
                    ProgressView().accessibilityLabel("Loading library")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            HStack {
                Menu("Library File") {
                    Button("Show in Finder") {
                        Task {
                            let url = await WallpaperLibrary.shared.location()
                            NSWorkspace.shared.activateFileViewerSelecting([url])
                        }
                    }
                    Button("Save Backup…") { backup() }
                    Button("Restore Backup…") { chooseBackup() }
                }
                Button("Close") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Rename…") {
                    if let selectedEntry {
                        renameText = selectedEntry.name
                        renameTarget = selectedEntry
                    }
                }
                .disabled(selectedEntry == nil || isWorking)
                Button("Duplicate") {
                    if let selectedEntry { duplicate(selectedEntry.id) }
                }
                .disabled(selectedEntry == nil || isWorking)
                Button("Delete…", role: .destructive) { deleteTarget = selectedEntry }
                    .disabled(selectedEntry == nil || isWorking)
                Spacer()
                Button("Open") {
                    if let selectedEntry {
                        onOpen(selectedEntry.composition)
                        dismiss()
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(selectedEntry == nil || isWorking)
            }
            .padding(14)
        }
        .frame(minWidth: 740, minHeight: 380)
        .task(id: revision) { await reload() }
        .onReceive(NotificationCenter.default.publisher(for: .wallpaperLibraryChanged)) { _ in
            revision += 1
        }
        .accessibilityLabel("Wallpaper Library")
        .alert("Rename Wallpaper", isPresented: Binding(
            get: { renameTarget != nil }, set: { if !$0 { renameTarget = nil } }
        ), presenting: renameTarget) { item in
            TextField("Wallpaper Name", text: $renameText)
            Button("Cancel", role: .cancel) { renameTarget = nil }
            Button("Rename") { rename(item.id, to: renameText) }
                .disabled(renameText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .alert("Delete Wallpaper?", isPresented: Binding(
            get: { deleteTarget != nil }, set: { if !$0 { deleteTarget = nil } }
        ), presenting: deleteTarget) { item in
            Button("Cancel", role: .cancel) { deleteTarget = nil }
            Button("Delete", role: .destructive) { delete(item.id) }
        } message: { item in
            Text("Delete “\(item.name)” from your library? This cannot be undone.")
        }
        .alert("Couldn’t Update Library", isPresented: Binding(
            get: { operationError != nil }, set: { if !$0 { operationError = nil } }
        )) {
            Button("OK") { operationError = nil }
        } message: { Text(operationError ?? "") }
        .alert("Replace Library?", isPresented: Binding(
            get: { restoreURL != nil }, set: { if !$0 { restoreURL = nil } }
        ), presenting: restoreURL) { url in
            Button("Cancel", role: .cancel) { restoreURL = nil }
            Button("Replace Library", role: .destructive) { restore(url) }
        } message: { _ in
            Text("The backup will replace all wallpapers in your current library. History and the current draft are not changed. Save a backup first if you want to keep your current library.")
        }
    }

    private func chooseBackup() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.begin { response in
            if response == .OK { restoreURL = panel.url }
        }
    }

    private func restore(_ url: URL) {
        restoreURL = nil
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                try await WallpaperLibrary.shared.restoreBackup(from: url)
                selected = nil
                NotificationCenter.default.post(name: .wallpaperLibraryChanged, object: nil)
            } catch { operationError = error.localizedDescription }
        }
    }

    private func backup() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "Wallpr Library Backup.json"
        panel.canCreateDirectories = true
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            Task {
                do { try await WallpaperLibrary.shared.backup(to: url) }
                catch { operationError = error.localizedDescription }
            }
        }
    }

    private func reload() async {
        loadError = nil
        do {
            let loaded = try await WallpaperLibrary.shared.entries()
            try Task.checkCancellation()
            entries = loaded
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled else { return }
            entries = nil
            loadError = error.localizedDescription
        }
    }

    private func rename(_ id: UUID, to name: String) {
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                entries = try await WallpaperLibrary.shared.rename(id, to: name)
                NotificationCenter.default.post(name: .wallpaperLibraryChanged, object: nil)
            }
            catch { operationError = error.localizedDescription }
        }
    }

    private func delete(_ id: UUID) {
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                entries = try await WallpaperLibrary.shared.delete(id)
                if selected == id { selected = nil }
                NotificationCenter.default.post(name: .wallpaperLibraryChanged, object: nil)
            } catch { operationError = error.localizedDescription }
        }
    }

    private func duplicate(_ id: UUID) {
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                let result = try await WallpaperLibrary.shared.duplicate(id)
                entries = result.entries
                selected = result.id
                NotificationCenter.default.post(name: .wallpaperLibraryChanged, object: nil)
            } catch { operationError = error.localizedDescription }
        }
    }
}
