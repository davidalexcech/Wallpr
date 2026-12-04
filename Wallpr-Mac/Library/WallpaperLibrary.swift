import Foundation

struct SavedWallpaper: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let name: String
    let savedAt: Date
    let composition: WallpaperComposition
}

actor WallpaperLibrary {
    static let shared = WallpaperLibrary(directory: URL.applicationSupportDirectory.appending(path: "Wallpr"))

    enum LibraryError: LocalizedError {
        case unsupportedVersion(Int)
        case invalidComposition

        var errorDescription: String? {
            switch self {
            case let .unsupportedVersion(version): "Wallpr can’t open library version \(version)."
            case .invalidComposition: "The library contains invalid wallpaper settings."
            }
        }
    }

    private struct Version: Decodable { let version: Int }

    private struct Archive: Codable {
        var version = 1
        var entries: [SavedWallpaper] = []
    }

    private struct Draft: Codable {
        var version = 1
        let composition: WallpaperComposition
    }

    private let directory: URL
    private var file: URL { directory.appending(path: "wallpaper-library.json") }
    private var draftFile: URL { directory.appending(path: "active-wallpaper.json") }

    init(directory: URL) {
        self.directory = directory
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
        var entries = try entries()
        entries.insert(SavedWallpaper(id: UUID(), name: name, savedAt: .now, composition: composition), at: 0)
        try write(Archive(entries: entries), to: file)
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
        guard version == 1 else { throw LibraryError.unsupportedVersion(version) }
        return try decoder.decode(type, from: data)
    }

    private func write(_ value: some Encodable, to file: URL) throws {
        let data = try JSONEncoder().encode(value)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
    }
}
