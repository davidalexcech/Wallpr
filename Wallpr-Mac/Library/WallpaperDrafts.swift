import Combine
import Foundation

@MainActor
final class WallpaperDrafts: ObservableObject {
    static let shared = WallpaperDrafts(library: .shared)

    @Published var errorMessage: String?

    private let library: WallpaperLibrary
    private var pending: WallpaperComposition?
    private var writer: Task<Void, Never>?
    private var historyWriter: Task<Void, Never>?
    private var pendingHistory: [(WallpaperComposition, String)] = []

    var isSaving: Bool { writer != nil || historyWriter != nil }

    init(library: WallpaperLibrary) {
        self.library = library
    }

    func restore() async throws -> WallpaperComposition? {
        await flush()
        return try await library.active()
    }

    func save(_ composition: WallpaperComposition) {
        pending = composition
        guard writer == nil else { return }
        writer = Task {
            // Coalesce rapid edits while keeping writes to the draft in order.
            while pending != nil {
                try? await Task.sleep(for: .milliseconds(150))
                guard let draft = pending else { break }
                pending = nil
                do {
                    try await library.saveActive(draft)
                } catch {
                    errorMessage = "Wallpr couldn’t save your active wallpaper. \(error.localizedDescription)"
                }
            }
            writer = nil
        }
    }

    func recordGeneration(_ composition: WallpaperComposition, action: String) {
        pendingHistory.append((composition, action))
        guard historyWriter == nil else { return }
        historyWriter = Task {
            while !pendingHistory.isEmpty {
                let (snapshot, action) = pendingHistory.removeFirst()
                do {
                    try await library.recordGeneration(snapshot, action: action)
                    NotificationCenter.default.post(name: .wallpaperHistoryChanged, object: nil)
                } catch {
                    errorMessage = "Wallpr couldn’t save generation history. \(error.localizedDescription)"
                }
            }
            historyWriter = nil
        }
    }

    func flush() async {
        await writer?.value
        await historyWriter?.value
    }
}
