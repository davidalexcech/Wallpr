import CoreFoundation
import Foundation

struct LegacyHistory: Encodable, Sendable {
    struct Transform: Encodable, Equatable, Sendable {
        var x = 0.0
        var y = 0.0
        var scale = 1.0
        var angle = 0.0
    }

    struct ObjectEdit: Encodable, Sendable {
        let key: String
        let transform: Transform
    }

    struct Settings: Encodable, Sendable {
        let seed: UInt32
        let motif: Int
        let palette: Int
        let light: Int
        let mono: Int
        let detail: Int
        let symmetry: Int
        let grain: Int
        let blur: Int
        let planet_detail: Int
        let frame: Transform
        let objects: [ObjectEdit]
    }

    struct Snapshot: Encodable, Sendable {
        let settings: Settings
        let size: Int
        let codec: String
        let auto_style: Bool
        let auto_palette: Bool
    }

    struct Entry: Encodable, Identifiable, Sendable {
        var id: String { key }
        let key: String
        let created: String
        let action: String
        let snapshot: Snapshot
    }

    enum ImportError: LocalizedError {
        case malformed, unsupportedVersion, tooLarge

        var errorDescription: String? {
            switch self {
            case .malformed: "Choose a valid Gradient Studio history.json file."
            case .unsupportedVersion: "Wallpr supports Gradient Studio history version 1."
            case .tooLarge: "This history file exceeds the 8 MB import limit."
            }
        }
    }

    let entries: [Entry]
    let active: String?
    let locks: [String]
    let skipped: Int

    private static let sliderKeys = ["blur", "detail", "grain", "light", "mono", "symmetry"]
    private static let byteLimit = 8 * 1024 * 1024

    static func read(from url: URL, supportsWebP: Bool = true) throws -> Self {
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        let data = try file.read(upToCount: byteLimit + 1) ?? Data()
        guard data.count <= byteLimit else { throw ImportError.tooLarge }
        return try decode(data, supportsWebP: supportsWebP)
    }

    static func decode(_ data: Data, supportsWebP: Bool) throws -> Self {
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let records = (root["entries"] ?? []) as? [Any],
              let rawLocks = (root["locks"] ?? []) as? [Any] else {
            throw ImportError.malformed
        }
        if let version = root["version"] {
            guard let number = version as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(),
                  number.doubleValue == 1 else { throw ImportError.unsupportedVersion }
        }

        var entries: [Entry] = []
        var seen = Set<String>()
        let recent = records.suffix(100)
        for record in recent {
            guard let item = record as? [String: Any],
                  let key = item["key"] as? String,
                  matches(key, "[a-f0-9]{32}"), !seen.contains(key),
                  let created = item["created"] as? String, validDate(created),
                  let snapshot = try? snapshot(item["snapshot"], supportsWebP: supportsWebP) else { continue }
            let action = item["action"].map(pythonString) ?? "New Pattern"
            entries.append(Entry(key: key, created: created, action: action, snapshot: snapshot))
            seen.insert(key)
        }
        let locks = sliderKeys.filter { key in rawLocks.contains { ($0 as? String) == key } }
        return Self(entries: entries, active: root["active"] as? String,
                    locks: locks, skipped: recent.count - entries.count)
    }

    private static func snapshot(_ value: Any?, supportsWebP: Bool) throws -> Snapshot {
        guard let data = value as? [String: Any], let raw = data["settings"] as? [String: Any] else {
            throw ImportError.malformed
        }
        let edits = try objectEdits(raw["objects"])
        let settings = try Settings(
            seed: seed(raw["seed"]),
            motif: clamped(raw, "motif", 0, LegacyCatalog.styles.count - 1),
            palette: clamped(raw, "palette", 0, LegacyCatalog.palettes.count - 1),
            light: clamped(raw, "light", 16, 100),
            mono: clamped(raw, "mono", 0, 100),
            detail: clamped(raw, "detail", 38, 100),
            symmetry: clamped(raw, "symmetry", 0, 100),
            grain: clamped(raw, "grain", 20, 100),
            blur: clamped(raw, "blur", 0, 100),
            planet_detail: clamped(raw, "planet_detail", 38, 100),
            frame: transform(raw["frame"]),
            objects: edits
        )
        let codec = data["codec"] as? String ?? "PNG"
        let supported = supportsWebP ? ["PNG", "JPEG", "WebP"] : ["PNG", "JPEG"]
        return try Snapshot(settings: settings, size: clamped(data, "size", 0, LegacyCatalog.sizes.count - 1),
                            codec: supported.contains(codec) ? codec : "PNG",
                            auto_style: truth(data["auto_style"]), auto_palette: truth(data["auto_palette"]))
    }

    private static func clamped(_ values: [String: Any], _ key: String, _ fallback: Int, _ maximum: Int) throws -> Int {
        guard let value = values[key] else { return fallback }
        return try Int(min(Double(maximum), max(0, integer(value))))
    }

    private static func seed(_ value: Any?) throws -> UInt32 {
        guard let value else { return 72416 }
        let string = (value as? String) ?? (value as? NSNumber)?.stringValue
        if let string {
            let text = string.trimmingCharacters(in: .whitespacesAndNewlines)
            if matches(text, "[+-]?[0-9]+(?:_[0-9]+)*") {
                var result: UInt32 = 0
                for byte in text.utf8 where (48...57).contains(byte) {
                    result = result &* 10 &+ UInt32(byte - 48)
                }
                return text.hasPrefix("-") ? 0 &- result : result
            }
        }
        let remainder = try integer(value).truncatingRemainder(dividingBy: 4_294_967_296)
        return UInt32(remainder < 0 ? remainder + 4_294_967_296 : remainder)
    }

    private static func integer(_ value: Any) throws -> Double {
        if let number = value as? NSNumber, number.doubleValue.isFinite {
            return number.doubleValue.rounded(.towardZero)
        }
        if let string = value as? String {
            let text = string.trimmingCharacters(in: .whitespacesAndNewlines)
            if matches(text, "[+-]?[0-9]+(?:_[0-9]+)*"),
               let number = Double(text.replacingOccurrences(of: "_", with: "")) { return number }
        }
        throw ImportError.malformed
    }

    private static func objectEdits(_ value: Any?) throws -> [ObjectEdit] {
        guard let value else { return [] }
        guard let list = value as? [Any] else { throw ImportError.malformed }
        var result: [ObjectEdit] = []
        for element in list.prefix(11) {
            guard let item = element as? [String: Any], let key = item["key"] as? String else {
                throw ImportError.malformed
            }
            guard matches(key, "(?:arc|paper)-[0-7]|pole-[0-3]|planet-[0-2]") else { continue }
            let edit = try transform(item["transform"])
            guard edit != Transform() else { continue }
            let object = ObjectEdit(key: key, transform: edit)
            if let index = result.firstIndex(where: { $0.key == key }) {
                result[index] = object
            } else {
                result.append(object)
            }
        }
        return result
    }

    private static func transform(_ value: Any?) throws -> Transform {
        guard let data = value as? [String: Any] else { return Transform() }
        func number(_ key: String, _ fallback: Double) throws -> Double {
            guard let value = data[key] else { return fallback }
            if let number = value as? NSNumber { return number.doubleValue }
            if let text = value as? String {
                let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
                if ["inf", "+inf", "-inf", "infinity", "+infinity", "-infinity", "nan", "+nan", "-nan"]
                    .contains(text.lowercased()) { return .nan }
                if let number = Double(text) { return number }
            }
            throw ImportError.malformed
        }
        let (x, y, scale, angle) = try (number("x", 0), number("y", 0), number("scale", 1), number("angle", 0))
        guard [x, y, scale, angle].allSatisfy(\.isFinite) else { return Transform() }
        return Transform(x: min(3, max(-3, x)), y: min(3, max(-3, y)),
                         scale: min(4, max(0.25, scale)), angle: min(180, max(-180, angle)))
    }

    private static func truth(_ value: Any?) -> Bool {
        guard let value else { return true }
        switch value {
        case is NSNull: return false
        case let number as NSNumber: return number.doubleValue != 0
        case let text as String: return !text.isEmpty
        case let list as [Any]: return !list.isEmpty
        case let object as [String: Any]: return !object.isEmpty
        default: return true
        }
    }

    private static func pythonString(_ value: Any) -> String {
        if value is NSNull { return "None" }
        if let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() {
            return number.boolValue ? "True" : "False"
        }
        return String(describing: value)
    }

    private static func matches(_ text: String, _ pattern: String) -> Bool {
        text.range(of: "\\A(?:\(pattern))\\z", options: .regularExpression) != nil
    }

    private static func validDate(_ text: String) -> Bool {
        let pattern = "[0-9]{4}-[0-9]{2}-[0-9]{2}(?:[T ][0-9]{2}:[0-9]{2}(?::[0-9]{2}(?:[.,][0-9]+)?)?(?:Z|[+-][0-9]{2}(?::?[0-9]{2})?)?)?"
        guard matches(text, pattern) else { return false }
        let day = text.prefix(10).split(separator: "-").compactMap { Int($0) }
        guard day[0] > 0, (1...12).contains(day[1]) else { return false }
        let leap = day[0] % 4 == 0 && (day[0] % 100 != 0 || day[0] % 400 == 0)
        let days = [31, leap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
        guard (1...days[day[1] - 1]).contains(day[2]) else { return false }
        let time = text.dropFirst(11).prefix { !"+-Z.,".contains($0) }.split(separator: ":")
        return zip(time, [24, 60, 60]).allSatisfy { field, limit in
            Int(field).map { $0 < limit } ?? false
        }
    }
}
