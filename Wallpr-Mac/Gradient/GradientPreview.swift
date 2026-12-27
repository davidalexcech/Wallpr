import CoreGraphics
import SwiftUI
import os

// Thumbnails share a small render budget so opening a gallery cannot flood Metal
// or compete with the full-size canvas and export work.
private actor ThumbnailRenderLimiter {
    private var running = 0
    private var waiting: [(id: UUID, continuation: CheckedContinuation<Bool, Never>)] = []
    private let limit = 2

    func acquire() async throws {
        try Task.checkCancellation()
        if running < limit {
            running += 1
            return
        }
        let id = UUID()
        let acquired = await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                waiting.append((id, continuation))
            }
        } onCancel: {
            Task { await self.cancel(id) }
        }
        guard acquired else { throw CancellationError() }
        if Task.isCancelled {
            release()
            throw CancellationError()
        }
    }

    private func cancel(_ id: UUID) {
        guard let index = waiting.firstIndex(where: { $0.id == id }) else { return }
        waiting.remove(at: index).continuation.resume(returning: false)
    }

    func release() {
        if waiting.isEmpty { running -= 1 } else { waiting.removeFirst().continuation.resume(returning: true) }
    }
}

struct GradientPreview: View {
    let composition: WallpaperComposition
    let isEditing: Bool
    var viewport = WallpaperCanvas.size
    var isThumbnail = false

    @Environment(\.displayScale) private var displayScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var targetSize: WallpaperSize?
    @State private var image: CGImage?
    private static let logger = Logger(subsystem: "com.davidalexcech.wallpr", category: "Preview")
    @State private var failure: String?
    @State private var retry = false
    @State private var displayedRequest: Request?

    private struct Request: Equatable, Sendable {
        let gradient: GradientWallpaper
        let framing: ArtworkTransform
        let adjustments: WallpaperAdjustments
        let viewport: WallpaperSize
        let sampleSize: WallpaperSize
        let refine: Bool
        let generatorID: String
        let waveStyle: WaveStyle
        let contourStyle: ContourStyle
        let brushStrokes: [BrushStroke]
        let objects: [WallpaperObject]?
        let prismStyle: PrismStyle
        let magneticStyle: MagneticStyle
        let natureOptions: NatureOptions
        let starfieldStyle: StarfieldStyle
        let radiantCenter: GradientPoint?

        func render(at size: WallpaperSize, backend: GradientRenderer.Backend = .automatic) throws -> CGImage {
            try GradientRenderer.image(
                for: gradient, width: size.width, height: size.height,
                framing: framing, adjustments: adjustments, viewport: viewport, generatorID: generatorID,
                waveStyle: waveStyle, contourStyle: contourStyle, brushStrokes: brushStrokes,
                objects: objects, prismStyle: prismStyle, magneticStyle: magneticStyle,
                natureOptions: natureOptions, starfieldStyle: starfieldStyle, radiantCenter: radiantCenter,
                backend: backend)
        }
    }

    private struct Refinement: Equatable {
        let request: Request
        let size: WallpaperSize
    }

    // Reuse recently viewed thumbnails when switching tabs or scrolling back.
    // The full render request is the key, so edits and crop changes invalidate it.
    @MainActor private static var thumbnailCache: [(request: Request, image: CGImage)] = []
    private static let thumbnailCacheLimit = 64
    private static let thumbnailLimiter = ThumbnailRenderLimiter()

    private var request: Request {
        var adjustments = composition.adjustments
        adjustments.locks = []
        adjustments.tone = .default
        let limit = isThumbnail ? 160 : (isEditing ? 640 : 1024)
        let divisor = (max(viewport.width, viewport.height) - 1) / limit + 1
        return Request(
            gradient: composition.gradient, framing: composition.framing,
            adjustments: adjustments, viewport: viewport,
            sampleSize: viewport.downsampled(by: divisor), refine: !isThumbnail && !isEditing,
            generatorID: composition.generatorID,
            waveStyle: composition.waveStyle, contourStyle: composition.contourStyle,
            brushStrokes: composition.brushStrokes, objects: composition.objects, prismStyle: composition.prismStyle,
            magneticStyle: composition.magneticStyle, natureOptions: composition.natureOptions ?? NatureOptions(),
            starfieldStyle: composition.starfieldStyle ?? .starfield, radiantCenter: composition.radiantCenter)
    }

    private var requestIdentity: String? {
        displayedRequest.map { "\($0.generatorID)-\($0.gradient.seed)" }
    }

    var body: some View {
        let request = request
        let scale = displayScale
        let refinement =
            request.refine && displayedRequest == request
                && (targetSize?.width != image?.width || targetSize?.height != image?.height)
            ? targetSize.map { Refinement(request: request, size: $0) } : nil
        Rectangle()
            .fill(.quaternary)
            .overlay {
                if let failure, !isThumbnail {
                    ContentUnavailableView {
                        Label("Couldn’t Render Wallpaper", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text(failure)
                    } actions: {
                        Button("Try Again", systemImage: "arrow.clockwise") { retry.toggle() }
                    }
                } else if failure != nil {
                    Text("Preview unavailable").font(.caption2).foregroundStyle(.secondary)
                } else if let image, !isThumbnail || displayedRequest == request {
                    Image(image, scale: 1, label: Text("Wallpaper preview"))
                        .resizable()
                        .id(isThumbnail ? nil : requestIdentity)
                        .transition(.opacity)
                        .accessibilityValue(WallpaperGeneration.name(for: composition.generatorID))
                } else if !isThumbnail {
                    ProgressView()
                        .accessibilityLabel("Rendering wallpaper")
                }
            }
            .onGeometryChange(for: WallpaperSize.self) { proxy in
                isThumbnail
                    ? request.sampleSize
                    : viewport.previewSize(displayPixels: max(proxy.size.width, proxy.size.height) * scale)
            } action: { size in
                if !isThumbnail { targetSize = size }
            }
            .task(id: refinement) {
                if let refinement { await refine(refinement) }
            }
            .task(id: request) { await updateImage(request) }
            .id(retry)
    }

    private func updateImage(_ request: Request) async {
        guard !Task.isCancelled else { return }
        failure = nil
        if isThumbnail, let index = Self.thumbnailCache.firstIndex(where: { $0.request == request }) {
            let cached = Self.thumbnailCache.remove(at: index)
            Self.thumbnailCache.append(cached)
            image = cached.image
            displayedRequest = request
            return
        }

        // A stale image must never suggest a different result than the card opens.
        if isThumbnail {
            image = nil
        }
        let thumbnail = isThumbnail
        let limiter = Self.thumbnailLimiter
        let render = Task.detached(priority: thumbnail ? .utility : .userInitiated) {
            if thumbnail { try await limiter.acquire() }
            do {
                try Task.checkCancellation()
                let result = try request.render(at: request.sampleSize)
                if thumbnail { await limiter.release() }
                return result
            } catch {
                if thumbnail { await limiter.release() }
                throw error
            }
        }
        do {
            let result = try await withTaskCancellationHandler {
                try await render.value
            } onCancel: {
                render.cancel()
            }
            try Task.checkCancellation()
            let changesDesign =
                displayedRequest?.gradient.seed != request.gradient.seed
                || displayedRequest?.generatorID != request.generatorID
            let animate = changesDesign && request.refine && image != nil && !reduceMotion
            withAnimation(animate ? .easeOut(duration: 0.22) : nil) {
                image = result
                displayedRequest = request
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
            guard !Task.isCancelled else { return }
            Self.logger.error("Preview failed: \(error.localizedDescription)")
            image = nil
            displayedRequest = nil
            failure = error.localizedDescription
        }
    }

    // Resizing cancels only the refinement. Keep the existing image on screen.
    private func refine(_ refinement: Refinement) async {
        let request = refinement.request
        do {
            try await Task.sleep(for: .milliseconds(300))
            let full = Task.detached(priority: .utility) { () throws -> CGImage? in
                guard GradientGPU.supports(request.generatorID) else { return nil }
                return try request.render(at: refinement.size, backend: .gpu)
            }
            let refined = try await withTaskCancellationHandler {
                try await full.value
            } onCancel: {
                full.cancel()
            }
            try Task.checkCancellation()
            if let refined, displayedRequest == request { image = refined }
        } catch is CancellationError {
            return
        } catch {
            // The completed draft is still useful if refinement fails.
            Self.logger.warning("Preview refinement failed: \(error.localizedDescription)")
        }
    }
}
