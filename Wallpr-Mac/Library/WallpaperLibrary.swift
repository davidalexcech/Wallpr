import Foundation

struct SavedWallpaper: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let name: String
    let savedAt: Date
    let composition: WallpaperComposition
}

struct HistoryWallpaper: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let action: String
    let generatedAt: Date
    let composition: WallpaperComposition
}

extension Notification.Name {
    static let wallpaperLibraryChanged = Notification.Name("wallpaperLibraryChanged")
    static let wallpaperHistoryChanged = Notification.Name("wallpaperHistoryChanged")
}

actor WallpaperLibrary {
    static let shared = WallpaperLibrary(directory: URL.applicationSupportDirectory.appending(path: "Wallpr"))

    enum LibraryError: LocalizedError {
        case unsupportedVersion(Int)
        case invalidComposition
        case invalidName
        case entryNotFound

        var errorDescription: String? {
            switch self {
            case let .unsupportedVersion(version): "Wallpr can’t open library version \(version)."
            case .invalidComposition: "The library contains invalid wallpaper settings."
            case .invalidName: "Enter a name for the wallpaper."
            case .entryNotFound: "This wallpaper is no longer in the library."
            }
        }
    }

    private struct Version: Decodable { let version: Int }

    private struct Archive: Codable {
        var version = 1
        var entries: [SavedWallpaper] = []

        init(entries: [SavedWallpaper]) {
            self.entries = entries
            version = entries.map { WallpaperLibrary.archiveVersion(for: $0.composition) }.max() ?? 1
        }
    }

    private struct HistoryArchive: Codable {
        let version: Int
        let entries: [HistoryWallpaper]

        init(entries: [HistoryWallpaper]) {
            self.entries = entries
            version = entries.map { WallpaperLibrary.archiveVersion(for: $0.composition) }.max() ?? 1
        }
    }

    private struct Draft: Codable {
        var version = 1
        let composition: WallpaperComposition

        init(composition: WallpaperComposition) {
            self.composition = composition
            version = WallpaperLibrary.archiveVersion(for: composition)
        }
    }

    private let directory: URL
    private var file: URL { directory.appending(path: "wallpaper-library.json") }
    private var historyFile: URL { directory.appending(path: "generation-history.json") }
    private var draftFile: URL { directory.appending(path: "active-wallpaper.json") }

    init(directory: URL) {
        self.directory = directory
    }

    func location() -> URL { file }

    func backup(to destination: URL) throws {
        let data = try Data(contentsOf: file)
        try data.write(to: destination, options: .atomic)
    }

    func entries() throws -> [SavedWallpaper] {
        guard let archive = try read(Archive.self, from: file) else { return [] }
        guard archive.entries.allSatisfy({ $0.composition.isValid }),
              Set(archive.entries.map(\.id)).count == archive.entries.count else {
            throw LibraryError.invalidComposition
        }
        return archive.entries
    }

    func save(_ composition: WallpaperComposition, named name: String) throws {
        guard composition.isValid else { throw LibraryError.invalidComposition }
        let name = try validatedName(name)
        var entries = try entries()
        entries.insert(SavedWallpaper(id: UUID(), name: name, savedAt: .now, composition: composition), at: 0)
        try write(Archive(entries: entries), to: file)
    }

    func rename(_ id: UUID, to name: String) throws -> [SavedWallpaper] {
        let name = try validatedName(name)
        var items = try entries()
        guard let index = items.firstIndex(where: { $0.id == id }) else { throw LibraryError.entryNotFound }
        let item = items[index]
        items[index] = SavedWallpaper(id: item.id, name: name, savedAt: item.savedAt, composition: item.composition)
        try write(Archive(entries: items), to: file)
        return items
    }

    func delete(_ id: UUID) throws -> [SavedWallpaper] {
        var items = try entries()
        guard let index = items.firstIndex(where: { $0.id == id }) else { throw LibraryError.entryNotFound }
        items.remove(at: index)
        try write(Archive(entries: items), to: file)
        return items
    }

    func duplicate(_ id: UUID) throws -> (entries: [SavedWallpaper], id: UUID) {
        var items = try entries()
        guard let original = items.first(where: { $0.id == id }) else { throw LibraryError.entryNotFound }
        let base = "\(original.name) Copy"
        var name = base
        var suffix = 2
        while items.contains(where: { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }) {
            name = "\(base) \(suffix)"
            suffix += 1
        }
        let copy = SavedWallpaper(id: UUID(), name: name, savedAt: .now, composition: original.composition)
        items.insert(copy, at: 0)
        try write(Archive(entries: items), to: file)
        return (items, copy.id)
    }

    func history() throws -> [HistoryWallpaper] {
        guard let archive = try read(HistoryArchive.self, from: historyFile) else { return [] }
        guard archive.entries.allSatisfy({ $0.composition.isValid }),
              Set(archive.entries.map(\.id)).count == archive.entries.count else {
            throw LibraryError.invalidComposition
        }
        return archive.entries
    }

    func recordGeneration(_ composition: WallpaperComposition, action: String) throws {
        try recordGenerations([(composition, action)])
    }

    func recordGenerations(_ generations: [(WallpaperComposition, String)]) throws {
        guard !generations.isEmpty else { return }
        guard generations.allSatisfy({ $0.0.isValid }) else { throw LibraryError.invalidComposition }
        var items = try history()
        let additions = generations.map { composition, action in
            HistoryWallpaper(id: UUID(), action: action, generatedAt: .now, composition: composition)
        }
        items.insert(contentsOf: additions.reversed(), at: 0)
        try write(HistoryArchive(entries: items), to: historyFile)
    }

    private func validatedName(_ name: String) throws -> String {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw LibraryError.invalidName }
        return name
    }

    func active() throws -> WallpaperComposition? {
        guard let draft = try read(Draft.self, from: draftFile) else { return nil }
        guard draft.composition.isValid else { throw LibraryError.invalidComposition }
        return draft.composition
    }

    func saveActive(_ composition: WallpaperComposition) throws {
        guard composition.isValid else { throw LibraryError.invalidComposition }
        // An older app must leave a draft it cannot read intact.
        _ = try active()
        try write(Draft(composition: composition), to: draftFile)
    }

    private func read<Value: Decodable>(_ type: Value.Type, from file: URL) throws -> Value? {
        let data: Data
        do {
            data = try Data(contentsOf: file)
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        }
        let decoder = JSONDecoder()
        let version = try decoder.decode(Version.self, from: data).version
        guard (1...21).contains(version) else { throw LibraryError.unsupportedVersion(version) }
        return try decoder.decode(type, from: data)
    }

    private func write(_ value: some Encodable, to file: URL) throws {
        let data = try JSONEncoder().encode(value)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
    }

    private static func archiveVersion(for composition: WallpaperComposition) -> Int {
        let look = composition.adjustments
        if look.grainUsesExpandedRange || composition.generatorID == WallpaperGeneration.orbID { return 21 }
        if look.toneIsPaletteFilter { return 20 }
        if composition.deviceFittings != DeviceFittings() || composition.prismStyle == .wavyLines { return 19 }
        if look.glassPanes > 0 || look.tone == .oled || (composition.generatorID == WallpaperGeneration.layeredPaperID && composition.waveStyle != .flowing) { return 18 }
        if (WallpaperGeneration.isSpace(composition.generatorID) && look.complexity > 100) ||
            composition.objects?.contains(where: { $0.planetModel != nil || $0.surfaceRotation != nil }) == true { return 17 }
        if composition.magneticStyle != .filaments || composition.objects?.contains(where: { $0.kind == .paperLayer }) == true { return 16 }
        if composition.generatorID == WallpaperGeneration.causticsID && composition.waveStyle != .flowing { return 15 }
        if composition.objects != nil { return 14 }
        if look.tone == .dark || look.tone == .light || !composition.brushStrokes.isEmpty { return 13 }
        if composition.contourStyle == .layered { return 12 }
        if composition.contourStyle == .legacyLayered { return 11 }
        if composition.waveStyle != .flowing { return 10 }
        let generatorVersion = WallpaperGeneration.definition(for: composition.generatorID)?.minimumArchiveVersion ??
            (composition.generatorID == GradientGenerator.id ? 1 : 2)
        if generatorVersion >= 6 { return generatorVersion }
        if !composition.extraWarps.isEmpty { return 5 }
        if composition.warp != ArtworkWarp() { return 4 }
        if generatorVersion >= 3 || look.tone != nil || look.blur != 0 ||
            look.complexity != 0 || look.symmetry != 0 || look.locks.contains(.blur) ||
            look.locks.contains(.complexity) || look.locks.contains(.symmetry) { return 3 }
        return composition.generatorID != GradientGenerator.id || composition.exportFormat == .heif ? 2 : 1
    }
}
