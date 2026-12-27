import CoreGraphics

struct WallpaperSize: Codable, Equatable, Sendable {
    let width: Int
    let height: Int

    var isValid: Bool { width > 0 && height > 0 }
    var isExportable: Bool { (1...8192).contains(width) && (1...8192).contains(height) }
    var aspect: Double { Double(width) / Double(height) }
    var pixelLabel: String { "\(width) × \(height)" }

    func downsampled(by divisor: Int) -> Self {
        Self(width: max(1, width / divisor), height: max(1, height / divisor))
    }

    // Round up in steps to avoid re-rendering for each pixel of a resize.
    func previewSize(displayPixels: Double) -> Self {
        let longest = max(width, height)
        guard displayPixels.isFinite, displayPixels < Double(longest) else { return self }
        let limit = max(1024, Int((max(0, displayPixels) / 256).rounded(.up)) * 256)
        guard limit < longest else { return self }
        let scale = Double(limit) / Double(longest)
        return Self(width: max(1, Int((Double(width) * scale).rounded())),
                    height: max(1, Int((Double(height) * scale).rounded())))
    }

    // The device or export sees a centered crop of the same artwork.
    var canvasCrop: CGRect {
        let width = min(1, aspect / WallpaperCanvas.aspect)
        let height = min(1, WallpaperCanvas.aspect / aspect)
        return CGRect(x: (1 - width) / 2, y: (1 - height) / 2, width: width, height: height)
    }

    var cropsCanvas: Bool { canvasCrop.width < 1 || canvasCrop.height < 1 }
}

/// Viewports use the native resolutions of the [14-inch MacBook Pro (M4)](https://support.apple.com/en-asia/121552),
/// [iPhone 16 Pro](https://support.apple.com/en-us/121031), and [11-inch iPad Air (M4)](https://support.apple.com/en-us/126471).
enum WallpaperDevice: String, CaseIterable, Identifiable, Sendable {
    case mac
    case iPhone
    case iPadPortrait
    case iPadLandscape

    var id: Self { self }

    var name: String {
        switch self {
        case .mac: "MacBook Pro"
        case .iPhone: "iPhone"
        case .iPadPortrait: "iPad Portrait"
        case .iPadLandscape: "iPad Landscape"
        }
    }

    var exportSize: WallpaperSize {
        switch self {
        case .mac: WallpaperCanvas.size
        case .iPhone: size
        case .iPadPortrait, .iPadLandscape: WallpaperSize(width: 2360, height: 2360)
        }
    }

    var exportName: String {
        switch self {
        case .mac: "Mac"
        case .iPhone: "iPhone"
        case .iPadPortrait: "iPad Portrait"
        case .iPadLandscape: "iPad Landscape"
        }
    }

    var symbol: String {
        switch self {
        case .mac: "laptopcomputer"
        case .iPhone: "iphone"
        case .iPadPortrait: "ipad"
        case .iPadLandscape: "ipad.landscape"
        }
    }

    var size: WallpaperSize {
        switch self {
        case .mac: WallpaperSize(width: 3024, height: 1964)
        case .iPhone: WallpaperSize(width: 1206, height: 2622)
        case .iPadPortrait: WallpaperSize(width: 1640, height: 2360)
        case .iPadLandscape: WallpaperSize(width: 2360, height: 1640)
        }
    }
}

enum WallpaperCanvas {
    static let size = WallpaperSize(width: 6144, height: 6144)
    static let aspect = size.aspect
}
