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
