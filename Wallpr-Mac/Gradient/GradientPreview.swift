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
        let refine: Bool
        let generatorID: String
        let warp: ArtworkWarp
        let extraWarps: [ArtworkWarp]
        let waveStyle: WaveStyle
        let contourStyle: ContourStyle
        let brushStrokes: [BrushStroke]
        let objects: [WallpaperObject]?
        let prismStyle: PrismStyle
        let magneticStyle: MagneticStyle
    }

    // Reuse recently viewed thumbnails when switching tabs or scrolling back.
    // The full render request is the key, so edits and crop changes invalidate it.
    @MainActor private static var thumbnailCache: [(request: Request, image: CGImage)] = []
    private static let thumbnailCacheLimit = 64

    private var request: Request {
        var adjustments = composition.adjustments
        adjustments.locks = []
        let limit = isThumbnail ? 160 : (isEditing ? 640 : 1024)
        let divisor = (max(viewport.width, viewport.height) - 1) / limit + 1
        return Request(gradient: composition.gradient, framing: composition.framing,
                       adjustments: adjustments, viewport: viewport,
                       sampleSize: viewport.downsampled(by: divisor), refine: !isThumbnail && !isEditing, generatorID: composition.generatorID,
                       warp: composition.warp, extraWarps: composition.extraWarps, waveStyle: composition.waveStyle, contourStyle: composition.contourStyle, brushStrokes: composition.brushStrokes, objects: composition.objects, prismStyle: composition.prismStyle, magneticStyle: composition.magneticStyle)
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
                        .accessibilityValue(WallpaperGeneration.name(for: composition.generatorID))
                } else if !isThumbnail {
                    ProgressView()
                        .accessibilityLabel("Rendering wallpaper")
                }
            }
            .task(id: request) { await updateImage(request) }
    }

    private func updateImage(_ request: Request) async {
        if isThumbnail, let index = Self.thumbnailCache.firstIndex(where: { $0.request == request }) {
            let cached = Self.thumbnailCache.remove(at: index)
            Self.thumbnailCache.append(cached)
            image = cached.image
            failed = false
            return
        }

        let render = Task.detached(priority: isThumbnail ? .utility : .userInitiated) {
            try GradientRenderer.image(for: request.gradient,
                                       width: request.sampleSize.width, height: request.sampleSize.height,
                                       framing: request.framing, adjustments: request.adjustments,
                                       viewport: request.viewport, generatorID: request.generatorID, warp: request.warp,
                                       extraWarps: request.extraWarps, waveStyle: request.waveStyle, contourStyle: request.contourStyle, brushStrokes: request.brushStrokes, objects: request.objects, prismStyle: request.prismStyle, magneticStyle: request.magneticStyle)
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
            if request.refine && request.sampleSize != request.viewport {
                // Show the responsive draft first, then refine at native resolution on Metal.
                try await Task.sleep(nanoseconds: 350_000_000)
                let full = Task.detached(priority: .utility) { () throws -> CGImage? in
                    guard GradientGPU.isAvailable else { return nil }
                    return try GradientRenderer.image(for: request.gradient,
                        width: request.viewport.width, height: request.viewport.height,
                        framing: request.framing, adjustments: request.adjustments, viewport: request.viewport,
                        generatorID: request.generatorID, warp: request.warp, extraWarps: request.extraWarps,
                        waveStyle: request.waveStyle, contourStyle: request.contourStyle,
                        brushStrokes: request.brushStrokes, objects: request.objects,
                        prismStyle: request.prismStyle, magneticStyle: request.magneticStyle, backend: .gpu)
                }
                let refined: CGImage? = try await withTaskCancellationHandler {
                    try await full.value
                } onCancel: { full.cancel() }
                try Task.checkCancellation()
                if let refined { image = refined }
            }
            if isThumbnail {
                Self.thumbnailCache.removeAll { $0.request == request }
                Self.thumbnailCache.append((request, result))
                if Self.thumbnailCache.count > Self.thumbnailCacheLimit {
                    Self.thumbnailCache.removeFirst()
                }
            }
        } catch is CancellationError {
            return
        } catch {
            if !Task.isCancelled && image == nil { failed = true }
        }
    }
}
