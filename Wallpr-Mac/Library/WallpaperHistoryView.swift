import SwiftUI

struct WallpaperHistoryView: View {
    let onOpen: (WallpaperComposition) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var entries: [HistoryWallpaper]?
    @State private var selected: HistoryWallpaper.ID?
    @State private var revision = 0
    @State private var loadError: String?
    @State private var search = ""
    @State private var generator = ""
    @State private var shape = ""
    @State private var sort = "Newest First"

    private var filtered: [HistoryWallpaper] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return (entries ?? []).filter {
            (query.isEmpty || WallpaperGeneration.name(for: $0.composition.generatorID).localizedCaseInsensitiveContains(query) || $0.action.localizedCaseInsensitiveContains(query)) &&
            (generator.isEmpty || $0.composition.generatorID == generator) &&
            (shape.isEmpty || ($0.composition.generatorID == GradientGenerator.id && $0.composition.gradient.geometry.shape.rawValue == shape))
        }.sorted {
            if sort == "Name" {
                let a = WallpaperGeneration.name(for: $0.composition.generatorID)
                let b = WallpaperGeneration.name(for: $1.composition.generatorID)
                if a != b { return a.localizedStandardCompare(b) == .orderedAscending }
            }
            return sort == "Oldest First" ? $0.generatedAt < $1.generatedAt : $0.generatedAt > $1.generatedAt
        }
    }

    var body: some View {
        let filtered = self.filtered
        let selectedEntry = filtered.first { $0.id == selected }
        VStack(spacing: 0) {
            Group {
                if let loadError {
                    ContentUnavailableView {
                        Label("Couldn’t Open History", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text(loadError)
                    } actions: {
                        Button("Try Again", systemImage: "arrow.clockwise") { revision += 1 }
                    }
                } else if let entries {
                    if entries.isEmpty {
                        ContentUnavailableView("No Generation History", systemImage: "clock.arrow.circlepath",
                                               description: Text("Generated wallpapers will appear here automatically."))
                    } else {
                        VStack {
                            HStack {
                                TextField("Search history", text: $search)
                                Picker("Generator", selection: $generator) {
                                    Text("All Generators").tag("")
                                    ForEach(WallpaperGeneration.generators, id: \.id) { Text(WallpaperGeneration.name(for: $0.id)).tag($0.id) }
                                }.labelsHidden().accessibilityLabel("Filter by generator")
                                Picker("Shape", selection: $shape) {
                                    Text("All Shapes").tag("")
                                    ForEach(GradientShape.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0.rawValue) }
                                }.labelsHidden().accessibilityLabel("Filter by shape")
                                Picker("Sort", selection: $sort) {
                                    Text("Newest First").tag("Newest First")
                                    Text("Oldest First").tag("Oldest First")
                                    Text("Name").tag("Name")
                                }.labelsHidden().accessibilityLabel("Sort history")
                            }.padding(12)
                        if filtered.isEmpty {
                            ContentUnavailableView("No Matching Wallpapers", systemImage: "magnifyingglass",
                                                   description: Text("Try a different search, generator, or shape."))
                        } else {
                        List(filtered, selection: $selected) { entry in
                            HStack(spacing: 12) {
                                GradientPreview(composition: entry.composition, isEditing: false,
                                                viewport: entry.composition.exportSize, isThumbnail: true)
                                    .aspectRatio(entry.composition.exportSize.aspect, contentMode: .fit)
                                    .clipShape(RoundedRectangle(cornerRadius: 4))
                                    .frame(width: 72, height: 45)
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading) {
                                    Text(WallpaperGeneration.name(for: entry.composition.generatorID))
                                    Text(entry.action).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(entry.generatedAt.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 3)
                            .tag(entry.id)
                        }
                        .listStyle(.inset)
                        .accessibilityLabel("Generated Wallpapers")
                        }
                        }
                    }
                } else {
                    ProgressView().accessibilityLabel("Loading history")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            HStack {
                Button("Close") { dismiss() }.keyboardShortcut(.cancelAction)
                Spacer()
                Button("Open") {
                    if let selectedEntry {
                        onOpen(selectedEntry.composition)
                        dismiss()
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(selectedEntry == nil)
            }
            .padding(14)
        }
        .frame(minWidth: 600, minHeight: 380)
        .task(id: revision) { await reload() }
        .onReceive(NotificationCenter.default.publisher(for: .wallpaperHistoryChanged)) { _ in
            revision += 1
        }
    }

    private func reload() async {
        loadError = nil
        do {
            let loaded = try await WallpaperLibrary.shared.history()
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
}
