import AppKit
import SwiftUI

@main
struct WallprApp: App {
    @NSApplicationDelegateAdaptor(WallprAppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup("Wallpr") {
            ContentView()
        }
        .defaultSize(width: 1120, height: 720)

        Window("History", id: "history") {
            WallpaperHistoryView { WallpaperWindowCoordinator.shared.open($0) }
        }
        .defaultSize(width: 780, height: 500)

        Window("Library", id: "library") {
            WallpaperLibraryView { WallpaperWindowCoordinator.shared.open($0) }
        }
        .defaultSize(width: 780, height: 500)
    }
}

@MainActor
final class WallpaperWindowCoordinator {
    static let shared = WallpaperWindowCoordinator()
    private weak var editor: WallpaperEditor?
    private weak var undo: UndoManager?

    func target(_ editor: WallpaperEditor, undo: UndoManager?) {
        self.editor = editor
        self.undo = undo
    }

    func open(_ composition: WallpaperComposition) {
        editor?.change("Open Wallpaper", undo: undo) { $0 = composition }
    }
}

@MainActor
final class WallprAppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let drafts = WallpaperDrafts.shared
        guard drafts.isSaving else { return .terminateNow }
        Task {
            await drafts.flush()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}
