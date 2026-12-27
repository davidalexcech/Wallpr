import Accessibility
import AppKit
import Combine
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class WallpaperExportSession: ObservableObject {
    @Published private(set) var isBusy = false
    @Published private(set) var isExporting = false
    @Published private(set) var isCancelling = false
    @Published private(set) var exportedURL: URL?
    @Published private(set) var batchCanceled = false
    @Published var errorMessage: String?

    private var worker: Task<Void, Error>?

    func chooseFile(for composition: WallpaperComposition, from window: NSWindow?,
                    fixedSize: WallpaperSize? = nil, shapeViewport: WallpaperSize? = nil,
                    name: String = "Wallpr Wallpaper",
                    remember: @escaping (WallpaperSize, WallpaperFormat) -> Void) {
        guard !isBusy else { return }
        isBusy = true
        dismissResult()
        let panel = NSSavePanel()
        let options = ExportPanelOptions(size: fixedSize ?? composition.exportSize, format: composition.exportFormat, fixed: fixedSize != nil)
        panel.title = "Export Wallpaper"
        panel.prompt = "Export"
        panel.nameFieldStringValue = name
        panel.canCreateDirectories = true
        panel.allowsOtherFileTypes = false
        panel.isExtensionHidden = false
        panel.delegate = options
        panel.accessoryView = NSHostingView(rootView: ExportPanelAccessory(options: options))
        options.attach(to: panel)

        // Keep the delegate and panel alive until the selected file is delivered.
        let completion: (NSApplication.ModalResponse) -> Void = { [self, panel, options] response in
            guard response == .OK, let url = panel.url else {
                isBusy = false
                return
            }
            guard let size = options.size, options.format.accepts(url) else {
                url.stopAccessingSecurityScopedResource()
                isBusy = false
                errorMessage = "Wallpr couldn’t confirm the destination. Try choosing the file again."
                return
            }
            let request = WallpaperExportRequest(composition: composition, size: size, format: options.format,
                                                 shapeViewport: shapeViewport)
            do {
                // Capture the approved destination before handing work to the background task.
                let destination = try WallpaperExportDestination(url: url)
                remember(size, options.format)
                start(at: url, batch: false) {
                    try WallpaperExporter.write(request, to: destination)
                }
            } catch {
                url.stopAccessingSecurityScopedResource()
                isBusy = false
                errorMessage = error.localizedDescription
            }
        }

        if let window {
            panel.beginSheetModal(for: window, completionHandler: completion)
        } else {
            panel.begin(completionHandler: completion)
        }
    }

    func chooseDeviceFolder(for composition: WallpaperComposition, from window: NSWindow?) {
        guard !isBusy else { return }
        isBusy = true
        dismissResult()
        let panel = NSOpenPanel()
        panel.title = "Export All Device Wallpapers"
        panel.prompt = "Export Here"
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        let completion: (NSApplication.ModalResponse) -> Void = { [self, panel] response in
            guard response == .OK, let folder = panel.url else { isBusy = false; return }
            start(at: folder, batch: true) {
                try WallpaperExporter.writeDevices(for: composition, in: folder)
            }
        }
        if let window { panel.beginSheetModal(for: window, completionHandler: completion) }
        else { panel.begin(completionHandler: completion) }
    }

    func cancel() {
        guard let worker else { return }
        isCancelling = true
        worker.cancel()
    }

    func dismissResult() {
        exportedURL = nil
        batchCanceled = false
    }

    private func start(at url: URL, batch: Bool, write: @escaping @Sendable () throws -> Void) {
        isExporting = true
        AccessibilityNotification.Announcement(batch ? "Exporting device wallpapers." : "Exporting wallpaper.").post()
        let worker = Task.detached(priority: .userInitiated) {
            defer { url.stopAccessingSecurityScopedResource() }
            try write()
        }
        self.worker = worker
        Task {
            defer {
                self.worker = nil
                isBusy = false
                isExporting = false
                isCancelling = false
            }
            do {
                try await worker.value
                exportedURL = url
                AccessibilityNotification.Announcement(batch ? "Device wallpapers exported." : "Wallpaper exported.").post()
            } catch is CancellationError {
                if batch {
                    batchCanceled = true
                    exportedURL = url
                }
                AccessibilityNotification.Announcement(batch
                    ? "Export canceled. Completed files remain in the chosen folder." : "Export canceled.").post()
            } catch {
                errorMessage = batch ? "Some files may already be in the chosen folder. \(error.localizedDescription)"
                                     : error.localizedDescription
            }
        }
    }
}

@MainActor
private final class ExportPanelOptions: NSObject, ObservableObject, NSOpenSavePanelDelegate {
    private weak var panel: NSSavePanel?
    let fixed: Bool
    @Published var width: String
    @Published var height: String
    @Published var format: WallpaperFormat {
        didSet {
            guard format != oldValue, let panel else { return }
            let name = panel.nameFieldStringValue as NSString
            let suffix = name.pathExtension.lowercased()
            panel.allowedContentTypes = [format.contentType]
            // Keep the base filename when changing a displayed image extension.
            if ["png", "jpg", "jpeg", "heic", "heif"].contains(suffix) {
                panel.nameFieldStringValue = name.deletingPathExtension
            }
        }
    }

    init(size: WallpaperSize, format: WallpaperFormat, fixed: Bool = false) {
        self.fixed = fixed
        width = String(size.width)
        height = String(size.height)
        self.format = format
    }

    var size: WallpaperSize? {
        guard let width = Int(width.trimmingCharacters(in: .whitespacesAndNewlines)),
              let height = Int(height.trimmingCharacters(in: .whitespacesAndNewlines)) else { return nil }
        let size = WallpaperSize(width: width, height: height)
        return size.isExportable ? size : nil
    }

    func attach(to panel: NSSavePanel) {
        self.panel = panel
        panel.allowedContentTypes = [format.contentType]
    }

    func use(_ size: WallpaperSize) {
        width = String(size.width)
        height = String(size.height)
    }

    func swapDimensions() {
        (width, height) = (height, width)
    }

    func panel(_ sender: Any, validate url: URL) throws {
        guard size != nil else { throw WallpaperExportError.invalidSize }
        guard format.accepts(url) else { throw WallpaperExportError.wrongExtension(format) }
    }
}

private struct ExportPanelAccessory: View {
    @ObservedObject var options: ExportPanelOptions

    private struct Preset: Identifiable {
        let name: String
        let size: WallpaperSize
        var id: String { name }
    }

    private let presets = WallpaperDevice.allCases.map { Preset(name: $0.name, size: $0.size) } + [
        Preset(name: "6K Square", size: WallpaperSize(width: 6144, height: 6144)),
        Preset(name: "Square", size: WallpaperSize(width: 2732, height: 2732)),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("Format", selection: $options.format) {
                ForEach(WallpaperFormat.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            if options.fixed {
                LabeledContent("Size", value: options.size?.pixelLabel ?? "")
            } else {
            LabeledContent("Size") {
                Menu(presets.first { $0.size == options.size }?.name ?? "Custom") {
                    ForEach(presets) { preset in
                        Button("\(preset.name)  •  \(preset.size.pixelLabel)") { options.use(preset.size) }
                    }
                }
            }
            HStack(spacing: 8) {
                TextField("Width", text: $options.width)
                    .monospacedDigit()
                    .accessibilityLabel("Width in pixels")
                Text("×").accessibilityHidden(true)
                TextField("Height", text: $options.height)
                    .monospacedDigit()
                    .accessibilityLabel("Height in pixels")
                Text("px").foregroundStyle(.secondary)
                Button("Swap Width and Height", systemImage: "arrow.left.arrow.right") {
                    options.swapDimensions()
                }
                .labelStyle(.iconOnly)
                .help("Swap width and height")
            }
            .textFieldStyle(.roundedBorder)
            if options.size == nil {
                Text("Use 1–8192 pixels for each side.")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            }
        }
        .padding(12)
        .frame(width: 340)
    }
}

struct WallpaperExportStatus: View {
    @ObservedObject var session: WallpaperExportSession

    var body: some View {
        if session.isExporting {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small).accessibilityHidden(true)
                Text(session.isCancelling ? "Cancelling export…" : "Exporting wallpaper…")
                Spacer()
                Button("Cancel", action: session.cancel)
                    .keyboardShortcut(".", modifiers: .command)
                    .disabled(session.isCancelling)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(.bar)
        } else if let url = session.exportedURL {
            HStack(spacing: 8) {
                if session.batchCanceled {
                    Label("Export canceled. Completed files were kept.", systemImage: "stop.circle")
                } else {
                    Label("Export complete", systemImage: "checkmark.circle")
                }
                Spacer()
                Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                Button("Dismiss", systemImage: "xmark", action: session.dismissResult)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(.bar)
        }
    }
}
