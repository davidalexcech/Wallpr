import CoreGraphics
import Darwin
import Foundation
import ImageIO
import os
import UniformTypeIdentifiers

enum WallpaperFormat: String, Codable, CaseIterable, Sendable {
    case png
    case jpeg
    case heif

    var title: String { rawValue.uppercased() }
    var contentType: UTType {
        switch self {
        case .png: .png
        case .jpeg: .jpeg
        case .heif: .heic
        }
    }

    func accepts(_ url: URL) -> Bool {
        let suffix = url.pathExtension.lowercased()
        switch self {
        case .png: return suffix == "png"
        case .jpeg: return ["jpg", "jpeg"].contains(suffix)
        case .heif: return ["heic", "heif"].contains(suffix)
        }
    }
}

struct WallpaperExportRequest: Sendable {
    let composition: WallpaperComposition
    let size: WallpaperSize
    let format: WallpaperFormat
    // Device exports can be square while their visible screen has another aspect.
    var shapeViewport: WallpaperSize? = nil
}

struct DeviceExportPlan: Sendable {
    let device: WallpaperDevice
    let request: WallpaperExportRequest

    static func all(for composition: WallpaperComposition) -> [DeviceExportPlan] {
        [WallpaperDevice.mac, .iPadPortrait, .iPadLandscape, .iPhone].map { device in
            DeviceExportPlan(device: device, request: WallpaperExportRequest(
                composition: composition.fitted(for: device), size: device.exportSize,
                format: composition.exportFormat, shapeViewport: device.size))
        }
    }
}

enum WallpaperExportError: LocalizedError {
    case invalidSize
    case wrongExtension(WallpaperFormat)
    case encodingFailed(WallpaperFormat)
    case destinationChanged

    var errorDescription: String? {
        switch self {
        case .invalidSize:
            "Enter a width and height from 1 to 8192 pixels."
        case let .wrongExtension(format):
            "Use the .\(format.contentType.preferredFilenameExtension ?? format.rawValue) extension for \(format.title)."
        case let .encodingFailed(format):
            "Wallpr couldn’t write a \(format.title) image."
        case .destinationChanged:
            "The destination changed during export. Choose a filename again."
        }
    }
}

struct WallpaperExportDestination: Sendable {
    let url: URL
    private let original: FileIdentity?

    init(url: URL) throws {
        self.url = url
        original = try Self.identity(at: url)
    }

    init(newURL url: URL) throws {
        self.url = url
        original = nil
        guard try Self.identity(at: url) == nil else { throw WallpaperExportError.destinationChanged }
    }

    // Check the recorded identity before the atomic rename. Use exclusive creation for a new path.
    func install(_ staged: URL) throws {
        guard try Self.identity(at: url) == original else { throw WallpaperExportError.destinationChanged }
        let status = staged.withUnsafeFileSystemRepresentation { source in
            url.withUnsafeFileSystemRepresentation { target in
                renamex_np(source, target, original == nil ? UInt32(RENAME_EXCL) : 0)
            }
        }
        guard status == 0 else {
            if errno == EEXIST { throw WallpaperExportError.destinationChanged }
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
    }

    private struct FileIdentity: Equatable, Sendable {
        let volume: Int32
        let inode: UInt64
        let bytes: Int64
        let modificationSeconds: Int
        let modificationNanos: Int
    }

    private static func identity(at url: URL) throws -> FileIdentity? {
        var info = stat()
        let status = url.withUnsafeFileSystemRepresentation { lstat($0, &info) }
        guard status == 0 else {
            if errno == ENOENT { return nil }
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        guard info.st_mode & S_IFMT == S_IFREG else { throw WallpaperExportError.destinationChanged }
        return FileIdentity(volume: info.st_dev, inode: info.st_ino, bytes: info.st_size,
                            modificationSeconds: info.st_mtimespec.tv_sec, modificationNanos: info.st_mtimespec.tv_nsec)
    }
}

enum WallpaperExporter {
    private static let logger = Logger(subsystem: "com.davidalexcech.wallpr", category: "Export")

    static func writeDevices(for composition: WallpaperComposition, in folder: URL) throws {
        let plans = DeviceExportPlan.all(for: composition)
        let format = composition.exportFormat
        let suffix = format.contentType.preferredFilenameExtension ?? format.rawValue
        var number = 1
        var destinations: [URL]
        repeat {
            try Task.checkCancellation()
            let extra = number == 1 ? "" : " \(number)"
            destinations = plans.map { folder.appendingPathComponent("Wallpr - \($0.device.exportName)\(extra).\(suffix)") }
            number += 1
        } while destinations.contains { FileManager.default.fileExists(atPath: $0.path) }
        for (plan, url) in zip(plans, destinations) {
            try Task.checkCancellation()
            try write(plan.request, to: WallpaperExportDestination(newURL: url))
        }
    }

    static func write(_ request: WallpaperExportRequest, to destination: WallpaperExportDestination) throws {
        guard request.size.isExportable else { throw WallpaperExportError.invalidSize }
        guard request.format.accepts(destination.url) else { throw WallpaperExportError.wrongExtension(request.format) }
        try Task.checkCancellation()

        // Drain ImageIO and Core Image temporaries before the next device render.
        try autoreleasepool {
            try encode(request, to: destination)
        }
    }

    private static func encode(_ request: WallpaperExportRequest, to destination: WallpaperExportDestination) throws {
        let composition = request.composition
        let image = try GradientRenderer.image(for: composition.gradient,
                                               width: request.size.width, height: request.size.height,
                                               framing: composition.framing, adjustments: composition.adjustments,
                                               viewport: request.size, shapeViewport: request.shapeViewport,
                                               generatorID: composition.generatorID,
                                               waveStyle: composition.waveStyle, contourStyle: composition.contourStyle, brushStrokes: composition.brushStrokes, objects: composition.objects, prismStyle: composition.prismStyle, magneticStyle: composition.magneticStyle, natureOptions: composition.natureOptions ?? NatureOptions(), starfieldStyle: composition.starfieldStyle ?? .starfield, radiantCenter: composition.radiantCenter)
        try Task.checkCancellation()

        let manager = FileManager.default
        let folder = try manager.url(for: .itemReplacementDirectory, in: .userDomainMask,
                                     appropriateFor: destination.url.deletingLastPathComponent(), create: true)
        defer {
            do { try manager.removeItem(at: folder) }
            catch { logger.error("Couldn’t remove export staging folder: \(error.localizedDescription)") }
        }
        let staged = folder.appending(path: destination.url.lastPathComponent)
        guard let imageDestination = CGImageDestinationCreateWithURL(staged as CFURL, request.format.contentType.identifier as CFString, 1, nil) else {
            throw WallpaperExportError.encodingFailed(request.format)
        }

        let properties: CFDictionary? = request.format != .png
            ? [kCGImageDestinationLossyCompressionQuality: 0.95] as CFDictionary : nil
        try Task.checkCancellation()
        CGImageDestinationAddImage(imageDestination, image, properties)
        try Task.checkCancellation()
        guard CGImageDestinationFinalize(imageDestination) else { throw WallpaperExportError.encodingFailed(request.format) }
        try Task.checkCancellation()
        try destination.install(staged)
    }
}
