import Foundation

/// Every word the ready-made diagnostics show, and nowhere else. They are looked up as the core's are, in the **app's**
/// String Catalog named `Shadowfax`, and have their lines in the one an app copies, `Shadowfax.xcstrings` beside the
/// core's sources.
enum DiagnosticsWords {
    static var slowAnimations: LocalizedStringResource {
        LocalizedStringResource("Slow animations", table: table)
    }

    static var slowAnimationsDetail: LocalizedStringResource {
        LocalizedStringResource("Sheets and pushes, at a fifth of their speed", table: table)
    }

    static var buildAndDevice: LocalizedStringResource {
        LocalizedStringResource("Build and device", table: table)
    }

    static var version: LocalizedStringResource {
        LocalizedStringResource("Version", table: table)
    }

    static var number: LocalizedStringResource {
        LocalizedStringResource("Build", table: table)
    }

    static var model: LocalizedStringResource {
        LocalizedStringResource("Model", table: table)
    }

    static var system: LocalizedStringResource {
        LocalizedStringResource("iOS", table: table)
    }

    static var copyBuild: LocalizedStringResource {
        LocalizedStringResource("Copy build and device", table: table)
    }

    static var copied: LocalizedStringResource {
        LocalizedStringResource("Copied", table: table)
    }

    static var logs: LocalizedStringResource {
        LocalizedStringResource("Logs", table: table)
    }

    static var logPart: LocalizedStringResource {
        LocalizedStringResource("Log", table: table)
    }

    static var search: LocalizedStringResource {
        LocalizedStringResource("Search", table: table)
    }

    static var clearSearch: LocalizedStringResource {
        LocalizedStringResource("Clear search", table: table)
    }

    static var allLines: LocalizedStringResource {
        LocalizedStringResource("All", table: table)
    }

    static var errors: LocalizedStringResource {
        LocalizedStringResource("Errors", table: table)
    }

    /// A key of its own: "Debug" is the menu's title, which an app may name otherwise.
    static var debug: LocalizedStringResource {
        LocalizedStringResource("Debug (log level)", defaultValue: "Debug", table: table)
    }

    static var info: LocalizedStringResource {
        LocalizedStringResource("Info", table: table)
    }

    static var notice: LocalizedStringResource {
        LocalizedStringResource("Notice", table: table)
    }

    static var error: LocalizedStringResource {
        LocalizedStringResource("Error", table: table)
    }

    static var fault: LocalizedStringResource {
        LocalizedStringResource("Fault", table: table)
    }

    static var reading: LocalizedStringResource {
        LocalizedStringResource("Reading the log", table: table)
    }

    static var unreadable: LocalizedStringResource {
        LocalizedStringResource("The log couldn’t be read", table: table)
    }

    static var shareLog: LocalizedStringResource {
        LocalizedStringResource("Share the log", table: table)
    }

    static var noLines: LocalizedStringResource {
        LocalizedStringResource("No lines yet", table: table)
    }

    static var allLeftOut: LocalizedStringResource {
        LocalizedStringResource("The app’s own rules left out every line.", table: table)
    }

    static var noLinesDetail: LocalizedStringResource {
        LocalizedStringResource("The app has written nothing to its log since this launch.", table: table)
    }

    static var noneOfKind: LocalizedStringResource {
        LocalizedStringResource("No lines here", table: table)
    }

    static var installedFrom: LocalizedStringResource {
        LocalizedStringResource("Installed from", table: table)
    }

    static var installSimulator: LocalizedStringResource {
        LocalizedStringResource("Simulator", table: table)
    }

    static var installProvisioned: LocalizedStringResource {
        LocalizedStringResource("Xcode, ad hoc or enterprise", table: table)
    }

    static var installTestFlight: LocalizedStringResource {
        LocalizedStringResource("TestFlight", table: table)
    }

    static var installAppStore: LocalizedStringResource {
        LocalizedStringResource("App Store", table: table)
    }

    static var installMarketplace: LocalizedStringResource {
        LocalizedStringResource("Another marketplace", table: table)
    }

    static var installWeb: LocalizedStringResource {
        LocalizedStringResource("The web", table: table)
    }

    static var installOther: LocalizedStringResource {
        LocalizedStringResource("An organisation’s program", table: table)
    }

    static var installUnknown: LocalizedStringResource {
        LocalizedStringResource("Unknown", table: table)
    }

    static var language: LocalizedStringResource {
        LocalizedStringResource("Language", table: table)
    }

    static var textSize: LocalizedStringResource {
        LocalizedStringResource("Text size", table: table)
    }

    static var leftToRight: LocalizedStringResource {
        LocalizedStringResource("left to right", table: table)
    }

    static var rightToLeft: LocalizedStringResource {
        LocalizedStringResource("right to left", table: table)
    }

    static var on: LocalizedStringResource {
        LocalizedStringResource("On", table: table)
    }

    static var off: LocalizedStringResource {
        LocalizedStringResource("Off", table: table)
    }

    static func nothingMatches(_ query: String) -> LocalizedStringResource {
        LocalizedStringResource("Nothing matches “\(query)”", table: table)
    }

    static func noMatchDetail(_ lines: Int, since: String) -> LocalizedStringResource {
        lines == 1
            ? LocalizedStringResource("1 line since \(since), and not with this word.", table: table)
            : LocalizedStringResource("\(lines) lines since \(since), none with this word.", table: table)
    }

    static func noneOfKindDetail(_ lines: Int, since: String) -> LocalizedStringResource {
        lines == 1
            ? LocalizedStringResource("1 line since \(since), and not of this kind.", table: table)
            : LocalizedStringResource("\(lines) lines since \(since), none of this kind.", table: table)
    }

    static func lastLines(_ lines: Int, since: String) -> LocalizedStringResource {
        lines == 1
            ? LocalizedStringResource("The last line, since \(since)", table: table)
            : LocalizedStringResource("The last \(lines) lines, since \(since)", table: table)
    }

    private static let table = "Shadowfax"
}
