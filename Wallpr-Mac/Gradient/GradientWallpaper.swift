import CoreGraphics

enum GradientShape: String, CaseIterable, Codable, Sendable {
    case linear
    case radial
    case angular
}

enum GradientShapeSelection: String, CaseIterable, Codable, Sendable {
    case random
    case linear
    case radial
    case angular

    var shape: GradientShape? { GradientShape(rawValue: rawValue) }
}

struct GradientWallpaper: Codable, Equatable, Sendable {
    let seed: UInt64
    var stops: [GradientStop]
    var geometry: GradientGeometry

    mutating func addStop() -> GradientStop.ID {
        let boundaries = [0] + stops.map(\.position) + [1]
        let gap = zip(boundaries, boundaries.dropFirst()).max { $0.1 - $0.0 < $1.1 - $1.0 }
        let position = gap.map { ($0.0 + $0.1) / 2 } ?? 0.5
        let ids = Set(stops.map(\.id))
        var id = stops.count
        while ids.contains(id) { id += 1 }
        let color = GradientRamp(stops: stops).color(at: position)
        stops.append(GradientStop(id: id, color: color, position: position))
        sortStops()
        return id
    }

    mutating func moveStop(_ id: GradientStop.ID, to position: Double) {
        guard let index = stops.firstIndex(where: { $0.id == id }) else { return }
        stops[index].position = (0...1).clamping(position)
        sortStops()
    }

    mutating func recolorStop(_ id: GradientStop.ID, with color: GradientColor) {
        guard let index = stops.firstIndex(where: { $0.id == id }) else { return }
        stops[index].color = color
    }

    mutating func flipColors() {
        let reversed = stops.reversed().map(\.color)
        for index in stops.indices {
            stops[index].color = reversed[index]
        }
    }

    mutating func distributeStops() {
        guard stops.count > 1 else { return }
        let intervals = Double(stops.count - 1)
        for index in stops.indices {
            stops[index].position = Double(index) / intervals
        }
    }

    mutating func removeStop(_ id: GradientStop.ID) {
        guard stops.count > 2 else { return }
        stops.removeAll { $0.id == id }
    }

    var isValid: Bool {
        stops.count >= 2 && Set(stops.map(\.id)).count == stops.count &&
        stops.allSatisfy { (0...1).contains($0.position) && $0.color.isValid } &&
        zip(stops, stops.dropFirst()).allSatisfy { $0.position <= $1.position } && geometry.isValid
    }

    private mutating func sortStops() {
        // Swift's stable sort retains the order of coincident stops.
        stops.sort { $0.position < $1.position }
    }
}

struct GradientStop: Identifiable, Codable, Equatable, Sendable {
    let id: Int
    var color: GradientColor
    var position: Double
}

struct GradientColor: Codable, Equatable, Sendable {
    var red: Double
    var green: Double
    var blue: Double

    init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    // Stored components, ramp interpolation and exported profiles are all sRGB.
    // Convert wide-gamut input before clipping, never reinterpret P3 components.
    init?(converting color: CGColor) {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let rgb = color.converted(to: space, intent: .relativeColorimetric, options: nil),
              let channels = rgb.components, channels.count >= 3 else { return nil }
        self.init(red: (0...1).clamping(channels[0]), green: (0...1).clamping(channels[1]),
                  blue: (0...1).clamping(channels[2]))
        guard isValid else { return nil }
    }

    init(hex: UInt32) {
        red = Double((hex >> 16) & 0xFF) / 255
        green = Double((hex >> 8) & 0xFF) / 255
        blue = Double(hex & 0xFF) / 255
    }

    var hexString: String {
        let digits = Array("0123456789ABCDEF")
        var result = "#"
        for channel in [red, green, blue] {
            let byte = Int(((0...1).clamping(channel) * 255).rounded())
            result.append(digits[byte >> 4])
            result.append(digits[byte & 15])
        }
        return result
    }

    var isValid: Bool { [red, green, blue].allSatisfy { (0...1).contains($0) } }
}

// Canvas coordinates run from the top left to the bottom right.
struct GradientPoint: Codable, Equatable, Sendable {
    static let coordinateRange = -2.0...3.0
    var x: Double
    var y: Double

    func bounded() -> Self {
        Self(x: Self.coordinateRange.clamping(x), y: Self.coordinateRange.clamping(y))
    }

    var isValid: Bool { Self.coordinateRange.contains(x) && Self.coordinateRange.contains(y) }
}

enum GradientGeometry: Codable, Equatable, Sendable {
    static let radiusRange = 0.01...3.0
    // Both sides of the turn need room to cover the full palette smoothly.
    static let editableSweepRange = 0.23...0.77

    case linear(start: GradientPoint, end: GradientPoint)
    case radial(center: GradientPoint, radius: Double) // Fraction of the canvas diagonal
    case angular(center: GradientPoint, startAngle: Double, sweep: Double) // Turns, clockwise

    var shape: GradientShape {
        switch self {
        case .linear: .linear
        case .radial: .radial
        case .angular: .angular
        }
    }

    var isValid: Bool {
        switch self {
        case let .linear(start, end):
            start.isValid && end.isValid && start != end
        case let .radial(center, radius):
            center.isValid && Self.radiusRange.contains(radius)
        case let .angular(center, angle, sweep):
            center.isValid && (0...1).contains(angle) && Self.editableSweepRange.contains(sweep)
        }
    }
}
