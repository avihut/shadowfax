// TEMPORARY, for one diagnostic run: where does a change in the app stop on its way to an open menu? This file, and
// every line that names `TemporaryTrace`, goes before the merge.
import Foundation

public enum TemporaryTrace {
    /// Appends a line to the file the tap test named at launch. Does nothing without one. A line must not read a
    /// key of an environment: a view is run again for the keys it has read, so the line would change what it watches.
    public static func note(_ line: String) {
        guard let path = UserDefaults.standard.string(forKey: "ShadowfaxTemporaryTrace"),
              let file = FileHandle(forWritingAtPath: path)
        else { return }
        defer { try? file.close() }
        _ = try? file.seekToEnd()
        try? file.write(contentsOf: Data((line + "\n").utf8))
    }
}
