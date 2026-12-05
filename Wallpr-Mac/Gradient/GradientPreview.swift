import CoreGraphics
import SwiftUI

struct GradientPreview: View {
    let composition: WallpaperComposition
    let isEditing: Bool
    var viewport = WallpaperCanvas.size
    var isThumbnail = false

    @State private var image: CGImage?
    @State private var failed = false

    private struct Request: Equatable, Sendable {
        let gradient: GradientWallpaper
        let framing: ArtworkTransform
        let adjustments: WallpaperAdjustments
        let viewport: WallpaperSize
        let sampleSize: WallpaperSize
        let generatorID: String
        let warp: ArtworkWarp
        let extraWarps: [ArtworkWarp]
    }

    private var request: Request {
        var adjustments = composition.adjustments
        adjustments.locks = []
        let divisor = isThumbnail ? (max(viewport.width, viewport.height) - 1) / 160 + 1 : (isEditing ? 4 : 2)
        return Request(gradient: composition.gradient, framing: composition.framing,
                       adjustments: adjustments, viewport: viewport,
                       sampleSize: viewport.downsampled(by: divisor), generatorID: composition.generatorID,
                       warp: composition.warp, extraWarps: composition.extraWarps)
    }

    var body: some View {
        let request = request
        Rectangle()
            .fill(.quaternary)
            .overlay {
                if failed && !isThumbnail {
                    ContentUnavailableView("Couldn’t Render Wallpaper", systemImage: "exclamationmark.triangle")
                } else if let image {
                    Image(image, scale: 1, label: Text("Wallpaper preview"))
                        .resizable()
                        .accessibilityValue(composition.gradient.geometry.shape.rawValue.capitalized)
                } else if !isThumbnail {
                    ProgressView()
                        .accessibilityLabel("Rendering wallpaper")
                }
            }
            .task(id: request) { await updateImage(request) }
    }

    private func updateImage(_ request: Request) async {
        let render = Task.detached(priority: .userInitiated) {
            try GradientRenderer.image(for: request.gradient,
                                       width: request.sampleSize.width, height: request.sampleSize.height,
                                       framing: request.framing, adjustments: request.adjustments,
                                       viewport: request.viewport, generatorID: request.generatorID, warp: request.warp,
                                       extraWarps: request.extraWarps)
        }
        do {
            let result = try await withTaskCancellationHandler {
                try await render.value
            } onCancel: {
                render.cancel()
            }
            try Task.checkCancellation()
            image = result
            failed = false
        } catch is CancellationError {
            return
        } catch {
            if !Task.isCancelled { failed = true }
        }
    }
}
