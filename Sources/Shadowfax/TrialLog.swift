// A TRIAL THAT IS NEVER MERGED: what the menu did as it closed, in order, for a tap test to read.
import Foundation

/// What happened, each line with the seconds since the first.
@MainActor
public enum TrialLog {
    private static var lines: [String] = []
    private static var began: Date?
    private static var written: [String] = []

    /// Writes a line down.
    public static func add(_ line: String) {
        let start = began ?? Date()
        began = start
        let said = String(format: "%.3f ", Date().timeIntervalSince(start)) + line
        lines.append(said)
        // In a file too, where a tap test names one: it can be read when no tap lands any more.
        written.append(said)
        if let file = ProcessInfo.processInfo.environment["TRIAL_LOG_FILE"] {
            try? written.joined(separator: "\n").write(toFile: file, atomically: true, encoding: .utf8)
        }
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
