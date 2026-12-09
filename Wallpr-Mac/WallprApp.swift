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
            LegacyHistoryView()
        }
        .defaultSize(width: 940, height: 680)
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
