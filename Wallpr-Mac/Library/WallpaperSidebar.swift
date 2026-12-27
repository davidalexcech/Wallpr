import SwiftUI

struct WallpaperSidebar: View {
    enum Kind { case history, library }
    private enum SortOrder: String, CaseIterable {
        case newest = "Newest First"
        case oldest = "Oldest First"
        case name = "Name"
    }

    let kind: Kind
    let onOpen: (WallpaperComposition) -> Void
    @State private var history: [HistoryWallpaper] = []
    @State private var library: [SavedWallpaper] = []
    @State private var search = ""
    @State private var generator = ""
    @State private var shape = ""
    @State private var sort = SortOrder.newest
    @State private var error: String?
    @State private var isLoading = true
    @State private var revision = 0

    private struct Item: Identifiable {
        let id: UUID
        let name: String
        let detail: String
        let date: Date
        let composition: WallpaperComposition
    }

    private var hasFilters: Bool {
        !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !generator.isEmpty || !shape.isEmpty
    }

    private var items: [Item] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        let all: [Item] = kind == .history ? history.map {
            Item(id: $0.id, name: WallpaperGeneration.name(for: $0.composition.generatorID),
                 detail: $0.action, date: $0.generatedAt, composition: $0.composition)
        } : library.map {
            Item(id: $0.id, name: $0.name, detail: WallpaperGeneration.name(for: $0.composition.generatorID),
                 date: $0.savedAt, composition: $0.composition)
        }
        return all.filter {
            (query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) || $0.detail.localizedCaseInsensitiveContains(query)) &&
            (generator.isEmpty || $0.composition.generatorID == generator) &&
            (shape.isEmpty || ($0.composition.generatorID == GradientGenerator.id && $0.composition.gradient.geometry.shape.rawValue == shape))
        }.sorted { left, right in
            if sort == .name {
                let comparison = left.name.localizedStandardCompare(right.name)
                if comparison != .orderedSame { return comparison == .orderedAscending }
            }
            if left.date != right.date {
                return sort == .oldest ? left.date < right.date : left.date > right.date
            }
            return left.id.uuidString < right.id.uuidString
        }
    }

    var body: some View {
        let items = self.items
        VStack(spacing: 8) {
            HStack {
                TextField("Search", text: $search).textFieldStyle(.roundedBorder)
                    .accessibilityLabel(kind == .history ? "Search history" : "Search library")
                Menu {
                    Picker("Generator", selection: $generator) {
                        Text("All Generators").tag("")
                        ForEach(WallpaperGeneration.definitions, id: \.id) { Text($0.name).tag($0.id) }
                    }
                    Picker("Shape", selection: $shape) {
                        Text("All Shapes").tag("")
                        ForEach(GradientShape.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0.rawValue) }
                    }
                    Picker("Sort", selection: $sort) {
                        ForEach(SortOrder.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    if hasFilters {
                        Divider()
                        Button("Clear Filters") { clearFilters() }
                    }
                } label: { Image(systemName: hasFilters ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle") }
                .menuStyle(.borderlessButton).fixedSize()
                .help("Filter and sort")
                .accessibilityLabel("Filter and sort wallpapers")
            }.padding(.horizontal, 8)

            if let error {
                Text(error).font(.caption).foregroundStyle(.secondary).padding()
                Button("Try Again") { revision += 1 }
                Spacer()
            } else if isLoading {
                ProgressView().accessibilityLabel("Loading wallpapers")
                Spacer()
            } else if items.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: hasFilters ? "magnifyingglass" : kind == .history ? "clock" : "square.stack")
                        .font(.title).foregroundStyle(.secondary).accessibilityHidden(true)
                    Text(hasFilters ? "No matching wallpapers" : (kind == .history ? "No generation history yet" : "No saved wallpapers yet"))
                        .font(.caption).foregroundStyle(.secondary)
                    if hasFilters { Button("Clear Filters") { clearFilters() } }
                }.padding()
                Spacer()
            } else {
                List(items) { item in
                    Button { onOpen(item.composition) } label: {
                        HStack(spacing: 8) {
                            GradientPreview(composition: item.composition, isEditing: false, viewport: item.composition.exportSize, isThumbnail: true)
                                .aspectRatio(item.composition.exportSize.aspect, contentMode: .fit)
                                .frame(width: 46, height: 34)
                                .clipShape(RoundedRectangle(cornerRadius: 4)).accessibilityHidden(true)
                            VStack(alignment: .leading) {
                                Text(item.name).lineLimit(1)
                                Text("\(item.detail) · \(item.date.formatted(date: .abbreviated, time: .omitted))")
                                    .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                            }
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }.listStyle(.sidebar)
            }
        }
        .onChange(of: kind) { _, _ in
            isLoading = true
            revision += 1
        }
        .task(id: revision) { await reload() }
        .onReceive(NotificationCenter.default.publisher(for: .wallpaperLibraryChanged)) { _ in
            if kind == .library { revision += 1 }
        }
        .onReceive(NotificationCenter.default.publisher(for: .wallpaperHistoryChanged)) { _ in
            if kind == .history { revision += 1 }
        }
    }

    private func clearFilters() {
        search = ""
        generator = ""
        shape = ""
    }

    private func reload() async {
        if error != nil { isLoading = true }
        error = nil
        do {
            if kind == .history {
                let loaded = try await WallpaperLibrary.shared.history()
                try Task.checkCancellation()
                history = loaded
            } else {
                let loaded = try await WallpaperLibrary.shared.entries()
                try Task.checkCancellation()
                library = loaded
            }
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled else { return }
            self.error = error.localizedDescription
        }
        isLoading = false
    }
}
