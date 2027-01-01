// A TRIAL THAT IS NEVER MERGED: what the menu did as it closed, in order, for a tap test to read.
import Foundation

/// What happened, each line with the seconds since the first.
@MainActor
public enum TrialLog {
    private static var lines: [String] = []
    private static var began: Date?

    /// Writes a line down.
    public static func add(_ line: String) {
        let start = began ?? Date()
        began = start
        lines.append(String(format: "%.3f ", Date().timeIntervalSince(start)) + line)
    }

    /// What was written since the last time, and forgets it.
    public static func take() -> String {
        defer {
            lines = []
            began = nil
        }
        return lines.joined(separator: "\n")
    }
}
