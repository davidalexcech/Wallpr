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
        var selected = composition
        if selected.adjustments.tone == nil {
            selected.adjustments.tone = selected.adjustments.brightness < 0 ? .default : .light
        }
        editor?.change("Open Wallpaper", undo: undo) { $0 = selected }
    }
}

@MainActor
final class WallprAppDelegate: NSObject, NSApplicationDelegate {
    private var appearanceObservation: NSKeyValueObservation?

    func applicationDidFinishLaunching(_ notification: Notification) {
        updateDockIcon()
        appearanceObservation = NSApp.observe(\.effectiveAppearance, options: [.new]) { [weak self] _, _ in
            Task { @MainActor in self?.updateDockIcon() }
        }
    }

    private func updateDockIcon() {
        let isDark = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let name = NSImage.Name(isDark ? "DockIconDark" : "DockIconLight")
        if let icon = NSImage(named: name) { NSApp.applicationIconImage = icon }
    }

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
