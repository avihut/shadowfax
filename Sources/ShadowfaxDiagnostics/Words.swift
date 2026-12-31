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

    private static let table = "Shadowfax"
}
