import Foundation

@main
enum HistoryParity {
    static func main() throws {
        let fixtures = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        let baseline = try JSONObject(at: fixtures.appendingPathComponent("expected.json"))
        let supportsWebP = baseline["hasWebP"] as? Bool ?? false

        for (name, expectedSkipped) in [("history", 0), ("mixed", 6), ("empty", 0)] {
            let url = fixtures.appendingPathComponent("\(name).json")
            let original = try Data(contentsOf: url)
            let history = try LegacyHistory.read(from: url, supportsWebP: supportsWebP)
            let encoded = try JSONSerialization.jsonObject(with: JSONEncoder().encode(history))
            var actual = try require(encoded as? [String: Any])
            actual.removeValue(forKey: "skipped")
            actual["active"] = history.active as Any? ?? NSNull()
            let expected = try require(baseline[name] as? [String: Any])
            try check(NSDictionary(dictionary: actual).isEqual(to: expected), "\(name) differs from Python")
            try check(history.skipped == expectedSkipped, "\(name) skipped count")
            let repeated = try LegacyHistory.read(from: url, supportsWebP: supportsWebP)
            try check(repeated.entries.map(\.key) == history.entries.map(\.key), "repeat import")
            try check(Data(contentsOf: url) == original, "source file changed")
            print("Passed Python comparison: \(name)")
        }

        for (name, expected) in [("malformed", LegacyHistory.ImportError.malformed),
                                 ("invalid-shape", .malformed), ("unsupported", .unsupportedVersion)] {
            do {
                _ = try LegacyHistory.read(from: fixtures.appendingPathComponent("\(name).json"))
                throw Failure(message: "Unexpected success for \(name)")
            } catch let error as LegacyHistory.ImportError {
                try check(error == expected, "\(name) returned a different error")
            }
            print("Passed native error check: \(name)")
        }

        let working = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: working, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: working) }
        let oversized = working.appendingPathComponent("oversized.json")
        try Data(count: 8 * 1024 * 1024 + 1).write(to: oversized)
        do {
            _ = try LegacyHistory.read(from: oversized)
            throw Failure(message: "Unexpected success for oversized input")
        } catch LegacyHistory.ImportError.tooLarge {}

        do {
            _ = try LegacyHistory.read(from: working.appendingPathComponent("missing.json"))
            throw Failure(message: "Unexpected success for missing input")
        } catch is CocoaError {}

        let fixture = try JSONObject(at: fixtures.appendingPathComponent("history.json"))
        let source = try require(fixture["entries"] as? [[String: Any]])
        let entries = (0...100).map { index -> [String: Any] in
            var entry = source[0]
            entry["key"] = String(format: "%032d", index)
            return entry
        }
        let data = try JSONSerialization.data(withJSONObject: ["version": 1, "entries": entries])
        let recent = try LegacyHistory.decode(data, supportsWebP: true)
        try check(recent.entries.count == 100 && recent.entries.first?.key == entries[1]["key"] as? String,
                  "100-entry retention")
        let fallback = try LegacyHistory.read(from: fixtures.appendingPathComponent("history.json"),
                                              supportsWebP: false)
        try check(fallback.entries[2].snapshot.codec == "PNG", "WebP fallback")
        print("Passed file size, missing file, retention, and codec checks")
    }

    private static func JSONObject(at url: URL) throws -> [String: Any] {
        try require(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    }

    private static func require<T>(_ value: T?) throws -> T {
        guard let value else { throw Failure(message: "Unexpected fixture shape") }
        return value
    }

    private static func check(_ condition: @autoclosure () throws -> Bool, _ message: String) throws {
        guard try condition() else { throw Failure(message: message) }
    }

    private struct Failure: Error, CustomStringConvertible {
        let message: String
        var description: String { message }
    }
}
