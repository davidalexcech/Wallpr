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
    private static let currentVersion = 23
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
        var version = WallpaperLibrary.currentVersion
        var entries: [SavedWallpaper] = []

        init(entries: [SavedWallpaper]) {
            self.entries = entries
            version = WallpaperLibrary.currentVersion
        }
    }

    private struct HistoryArchive: Codable {
        let version: Int
        let entries: [HistoryWallpaper]

        init(entries: [HistoryWallpaper]) {
            self.entries = entries
            version = WallpaperLibrary.currentVersion
        }
    }

    private struct Draft: Codable {
        var version = WallpaperLibrary.currentVersion
        let composition: WallpaperComposition

        init(composition: WallpaperComposition) {
            self.composition = composition
            version = WallpaperLibrary.currentVersion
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

    /// Find older or unreadable stores without touching data from a newer app.
    func outdatedStores() throws -> [String] {
        try [file, historyFile, draftFile].compactMap { url in
            guard FileManager.default.fileExists(atPath: url.path) else { return nil }
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            guard let version = try? decoder.decode(Version.self, from: data).version else { return url.lastPathComponent }
            if version < Self.currentVersion { return url.lastPathComponent }
            if version > Self.currentVersion { return nil }
            if url == file {
                guard let archive = try? decoder.decode(Archive.self, from: data),
                      archive.entries.allSatisfy({ Self.supports($0.composition) }),
                      Set(archive.entries.map(\.id)).count == archive.entries.count else { return url.lastPathComponent }
            } else if url == historyFile {
                guard let archive = try? decoder.decode(HistoryArchive.self, from: data),
                      archive.entries.allSatisfy({ Self.supports($0.composition) }),
                      Set(archive.entries.map(\.id)).count == archive.entries.count else { return url.lastPathComponent }
            } else {
                guard let draft = try? decoder.decode(Draft.self, from: data), Self.supports(draft.composition) else { return url.lastPathComponent }
            }
            return nil
        }
    }

    func resetOutdatedStores(_ names: [String]) throws {
        let allowed = [file, historyFile, draftFile]
        let outdated = try Set(outdatedStores())
        // Recheck immediately before the move, so a newer file is never replaced.
        guard Set(names).isSubset(of: outdated) else { throw LibraryError.invalidComposition }
        for url in allowed where names.contains(url.lastPathComponent) {
            let backup = directory.appending(path: "\(url.lastPathComponent).backup-\(UUID().uuidString)")
            try FileManager.default.moveItem(at: url, to: backup)
            if url == file { try write(Archive(entries: []), to: url) }
            if url == historyFile { try write(HistoryArchive(entries: []), to: url) }
        }
    }

    func backup(to destination: URL) throws {
        let data = try Data(contentsOf: file)
        try data.write(to: destination, options: .atomic)
    }

    func restoreBackup(from source: URL) throws {
        guard let archive = try read(Archive.self, from: source),
              archive.entries.allSatisfy({ Self.supports($0.composition) }),
              Set(archive.entries.map(\.id)).count == archive.entries.count else {
            throw LibraryError.invalidComposition
        }
        // Validate before touching the current library; preserve the archive version.
        try write(archive, to: file)
    }

    func entries() throws -> [SavedWallpaper] {
        guard let archive = try read(Archive.self, from: file) else { return [] }
        guard archive.entries.allSatisfy({ Self.supports($0.composition) }),
              Set(archive.entries.map(\.id)).count == archive.entries.count else {
            throw LibraryError.invalidComposition
        }
        return archive.entries
    }

    func save(_ composition: WallpaperComposition, named name: String) throws {
        guard Self.supports(composition) else { throw LibraryError.invalidComposition }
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
        guard archive.entries.allSatisfy({ Self.supports($0.composition) }),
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
        guard generations.allSatisfy({ Self.supports($0.0) }) else { throw LibraryError.invalidComposition }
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
        guard Self.supports(draft.composition) else { throw LibraryError.invalidComposition }
        return draft.composition
    }

    func saveActive(_ composition: WallpaperComposition) throws {
        guard Self.supports(composition) else { throw LibraryError.invalidComposition }
        // Leave an unsupported or damaged draft intact.
        _ = try active()
        try write(Draft(composition: composition), to: draftFile)
    }

    private static func supports(_ composition: WallpaperComposition) -> Bool {
        composition.isValid && WallpaperGeneration.definition(for: composition.generatorID) != nil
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
        guard version == Self.currentVersion else { throw LibraryError.unsupportedVersion(version) }
        return try decoder.decode(type, from: data)
    }

    private func write(_ value: some Encodable, to file: URL) throws {
        let data = try JSONEncoder().encode(value)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
    }

}
