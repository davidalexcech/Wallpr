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
                do { try await Task.sleep(for: .milliseconds(150)) }
                catch is CancellationError {
                    // A canceled delay must still flush the last pending edit.
                } catch { errorMessage = error.localizedDescription }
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
                // Drain in batches so removing each entry does not shift the remaining queue.
                let batch = pendingHistory
                pendingHistory.removeAll(keepingCapacity: true)
                do {
                    try await library.recordGenerations(batch)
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
