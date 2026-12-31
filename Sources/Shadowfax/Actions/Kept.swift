import Foundation

/// What the package keeps on the phone: one JSON object in one file, one key for each thing kept, in a folder that
/// stays out of backups.
///
/// A file that can't be read counts as empty, and nothing here ever stops the app. Nothing is read or written until
/// it is asked for. Whoever asks holds to the second lock: nothing here before it is open.
///
/// It is on the main actor because a write reads the file, changes it and writes it whole: two at once could lose
/// each other's key.
@MainActor
struct Kept {
    static let standard = Kept(folder: URL.applicationSupportDirectory.appending(path: "Shadowfax"))

    let folder: URL

    var file: URL {
        folder.appending(path: "kept.json")
    }

    /// What is kept under `key`, as plain JSON: a string, a number, a boolean, an array or a dictionary of them.
    func value(for key: String) -> Any? {
        all()[key]
    }

    /// Keeps a value of plain JSON under `key`, or forgets the key with nil. A value that JSON can't hold is not
    /// kept.
    ///
    /// shortcut: a write that fails is passed over, so what was to be kept is only lost. The real thing would say so
    /// in the menu.
    func set(_ value: Any?, for key: String) {
        var all = all()
        all[key] = value
        // Asked first: for what JSON can't hold, the system's writer stops the app rather than throwing.
        guard JSONSerialization.isValidJSONObject(all),
              let data = try? JSONSerialization.data(withJSONObject: all, options: .sortedKeys)
        else { return }
        var folder = folder
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? folder.setResourceValues(values)
        try? data.write(to: file, options: .atomic)
    }

    private func all() -> [String: Any] {
        guard let data = try? Data(contentsOf: file) else { return [:] }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
    }
}
