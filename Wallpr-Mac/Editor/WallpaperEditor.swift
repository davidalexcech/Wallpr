import Combine
import Foundation

@MainActor
final class WallpaperEditor: ObservableObject {
    @Published private(set) var composition: WallpaperComposition
    @Published private(set) var isEditing = false

    private struct Interaction {
        let action: String
        let start: WallpaperComposition
    }

    private var interaction: Interaction?
    private let drafts: WallpaperDrafts?
    private var restoredDraft = false
    private var hasEdited = false

    init(composition: WallpaperComposition = .fresh(), drafts: WallpaperDrafts? = nil) {
        self.composition = composition
        self.drafts = drafts
    }

    func restoreDraft() async {
        guard !restoredDraft, let drafts else { return }
        restoredDraft = true
        do {
            let saved = try await drafts.restore()
            if Task.isCancelled {
                restoredDraft = false
                return
            }
            guard !hasEdited else { return }
            if let saved { composition = saved }
            else {
                drafts.save(composition)
                drafts.recordGeneration(composition, action: "New Wallpaper")
            }
        } catch {
            if Task.isCancelled {
                restoredDraft = false
                return
            }
            drafts.errorMessage = "Wallpr couldn’t reopen your last wallpaper. \(error.localizedDescription)"
        }
    }

    func generate(_ action: WallpaperGenerationAction, undo: UndoManager?,
                  seed: UInt64 = UInt64.random(in: .min ... .max)) {
        guard let next = WallpaperGeneration.result(of: action, from: composition, seed: seed) else { return }
        endInteraction(undo: undo)
        guard next != composition else { return }
        change(action.title, undo: undo) { $0 = next }
        drafts?.recordGeneration(next, action: action.title)
    }

    func switchGenerator(to id: String, undo: UndoManager?, seed: UInt64 = UInt64.random(in: .min ... .max)) {
        guard let next = WallpaperGeneration.switching(composition, to: id, seed: seed), next != composition else { return }
        change("Change Generator", undo: undo) { $0 = next }
        drafts?.recordGeneration(next, action: "Change Generator")
    }

    func change(_ action: String, undo: UndoManager?, _ edit: (inout WallpaperComposition) -> Void) {
        var next = composition
        edit(&next)
        guard next != composition, next.isValid else { return }
        hasEdited = true
        if !isEditing { registerUndo(to: composition, action: action, undo: undo) }
        composition = next
        if !isEditing { drafts?.save(composition) }
    }

    /// Groups live updates until `endInteraction` records the undo snapshot and schedules autosave.
    func beginInteraction(_ action: String) {
        guard interaction == nil else { return }
        interaction = Interaction(action: action, start: composition)
        isEditing = true
    }

    func endInteraction(undo: UndoManager?) {
        guard let interaction else { return }
        self.interaction = nil
        isEditing = false
        if interaction.start != composition {
            registerUndo(to: interaction.start, action: interaction.action, undo: undo)
            drafts?.save(composition)
        }
    }

    private func registerUndo(to previous: WallpaperComposition, action: String, undo: UndoManager?) {
        guard let undo else { return }
        undo.registerUndo(withTarget: self) { [weak undo] editor in
            editor.registerUndo(to: editor.composition, action: action, undo: undo)
            editor.composition = previous
            editor.drafts?.save(previous)
        }
        undo.setActionName(action)
    }
}
