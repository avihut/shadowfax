import Foundation

/// Every word the package shows, and nowhere else.
///
/// The package carries no resource bundle: an app that builds it without linking it in the usual way gets no bundle
/// copied, and code that looks for a missing one stops the app (docs/keeping-it-out.md). So each word is looked up in
/// the **app's** String Catalog named `Shadowfax`, and is the English written here where the app has none. An app
/// replaces or translates them by copying `Shadowfax.xcstrings`, beside this file, into its test builds. The title
/// it can also give as `Shadowfax(title:)`.
enum Words {
    static var title: LocalizedStringResource {
        LocalizedStringResource("Debug", table: table)
    }

    /// The menu's close button, on an iOS before 26.
    static var close: LocalizedStringResource {
        LocalizedStringResource("Close", table: table)
    }

    static var noRows: LocalizedStringResource {
        LocalizedStringResource("No rows yet", table: table)
    }

    static var noRowsDetail: LocalizedStringResource {
        LocalizedStringResource("This build opens the menu, and the app hasn’t put anything in it.", table: table)
    }

    static var tryAgain: LocalizedStringResource {
        LocalizedStringResource("Try again", table: table)
    }

    static var done: LocalizedStringResource {
        LocalizedStringResource("Done", table: table)
    }

    static var stop: LocalizedStringResource {
        LocalizedStringResource("Stop", table: table)
    }

    static var share: LocalizedStringResource {
        LocalizedStringResource("Share", table: table)
    }

    static var ok: LocalizedStringResource {
        LocalizedStringResource("OK", table: table)
    }

    static var missing: LocalizedStringResource {
        LocalizedStringResource("Missing", table: table)
    }

    static var interrupted: LocalizedStringResource {
        LocalizedStringResource("The app closed while this was running.", table: table)
    }

    static var fileGone: LocalizedStringResource {
        LocalizedStringResource("The file is gone.", table: table)
    }

    static var copy: LocalizedStringResource {
        LocalizedStringResource("Copy", table: table)
    }

    static var resetEverything: LocalizedStringResource {
        LocalizedStringResource("Reset everything", table: table)
    }

    static var resetQuestion: LocalizedStringResource {
        LocalizedStringResource("Reset everything?", table: table)
    }

    static var resetDetail: LocalizedStringResource {
        LocalizedStringResource("The menu’s switches go off, and the app resets what is its own.", table: table)
    }

    static var reset: LocalizedStringResource {
        LocalizedStringResource("Reset", table: table)
    }

    private static let table = "Shadowfax"
}
