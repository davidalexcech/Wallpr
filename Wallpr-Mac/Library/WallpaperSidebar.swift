import SwiftUI

struct WallpaperSidebar: View {
    enum Kind { case history, library }
    let kind: Kind
    let onOpen: (WallpaperComposition) -> Void
    @State private var history: [HistoryWallpaper] = []
    @State private var library: [SavedWallpaper] = []
    @State private var search = ""
    @State private var generator = ""
    @State private var shape = ""
    @State private var sort = "Newest First"
    @State private var error: String?

    private struct Item: Identifiable {
        let id: UUID
        let name: String
        let date: Date
        let composition: WallpaperComposition
    }

    private var items: [Item] {
        let all: [Item] = kind == .history ? history.map {
            Item(id: $0.id, name: WallpaperGeneration.name(for: $0.composition.generatorID), date: $0.generatedAt, composition: $0.composition)
        } : library.map { Item(id: $0.id, name: $0.name, date: $0.savedAt, composition: $0.composition) }
        return all.filter {
            (search.isEmpty || $0.name.localizedCaseInsensitiveContains(search)) &&
            (generator.isEmpty || $0.composition.generatorID == generator) &&
            (shape.isEmpty || ($0.composition.generatorID == GradientGenerator.id && $0.composition.gradient.geometry.shape.rawValue == shape))
        }.sorted {
            if sort == "Name" && $0.name != $1.name { return $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            return sort == "Oldest First" ? $0.date < $1.date : $0.date > $1.date
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                TextField("Search", text: $search).textFieldStyle(.roundedBorder)
                Menu {
                    Picker("Generator", selection: $generator) {
                        Text("All Generators").tag("")
                        ForEach(WallpaperGeneration.generators, id: \.id) { Text(WallpaperGeneration.name(for: $0.id)).tag($0.id) }
                    }
                    Picker("Shape", selection: $shape) {
                        Text("All Shapes").tag("")
                        ForEach(GradientShape.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0.rawValue) }
                    }
                    Picker("Sort", selection: $sort) {
                        Text("Newest First").tag("Newest First")
                        Text("Oldest First").tag("Oldest First")
                        Text("Name").tag("Name")
                    }
                } label: { Image(systemName: "line.3.horizontal.decrease.circle") }
                .menuStyle(.borderlessButton).fixedSize().help("Filter and sort")
            }.padding(.horizontal, 8)
            if let error {
                Text(error).font(.caption).foregroundStyle(.secondary).padding()
            } else if items.isEmpty {
                Text(search.isEmpty ? "No wallpapers" : "No matches").font(.caption).foregroundStyle(.secondary).padding()
                Spacer()
            } else {
                List(items) { item in
                    Button { onOpen(item.composition) } label: {
                        HStack(spacing: 8) {
                            GradientPreview(composition: item.composition, isEditing: false, viewport: item.composition.exportSize, isThumbnail: true)
                                .frame(width: 46, height: 34).clipShape(RoundedRectangle(cornerRadius: 4)).accessibilityHidden(true)
                            VStack(alignment: .leading) {
                                Text(item.name).lineLimit(1)
                                Text(item.date.formatted(date: .abbreviated, time: .omitted)).font(.caption2).foregroundStyle(.secondary)
                            }
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }.listStyle(.sidebar)
            }
        }
        .task(id: kind == .history) { await reload() }
        .onReceive(NotificationCenter.default.publisher(for: .wallpaperLibraryChanged)) { _ in Task { await reload() } }
        .onReceive(NotificationCenter.default.publisher(for: .wallpaperHistoryChanged)) { _ in Task { await reload() } }
    }

    private func reload() async {
        do {
            if kind == .history { history = try await WallpaperLibrary.shared.history() }
            else { library = try await WallpaperLibrary.shared.entries() }
            error = nil
        } catch { self.error = error.localizedDescription }
    }
}
