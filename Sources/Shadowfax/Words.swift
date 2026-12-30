import Foundation

/// Every word the package shows, read from its String Catalog here and nowhere else.
///
/// An app replaces the title with `Shadowfax(title:)`.
/// shortcut: the other words can't be replaced yet. The real thing takes the app's own strings for them.
enum Words {
    static var title: LocalizedStringResource {
        LocalizedStringResource("Debug", bundle: #bundle)
    }

    static var noRows: LocalizedStringResource {
        LocalizedStringResource("No rows yet", bundle: #bundle)
    }

    static var noRowsDetail: LocalizedStringResource {
        LocalizedStringResource(
            "This build opens the menu, and the app hasn’t put anything in it.",
            bundle: #bundle,
        )
    }
}
