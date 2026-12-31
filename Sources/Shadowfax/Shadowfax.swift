import SwiftUI

/// An app's debug menu: what opens it, and what it shows.
///
/// The app makes one value, lists its extensions in the order the menu shows them, and attaches it to its root
/// view with ``SwiftUICore/View/debugMenu(_:)``. Keep the value, as a `static let` or in `@State`:
///
/// ```swift
/// static let menu = Shadowfax {
///     Shake()                                      // how it opens
///     Rows {                                       // what it shows: any SwiftUI rows
///         Button("Load sample data") { Samples.load() }
///     }
/// }
/// ```
///
/// With no trigger listed, only ``open()`` opens it. Where the app has a type of its own called `Shake` or
/// `Rows`, it names the package's one `Shadowfax::Shake` (Swift 6.3 and later). On an older Xcode the app
/// renames its own type.
@MainActor
public final class Shadowfax {
    let title: LocalizedStringResource
    let extensions: [any DebugExtension]
    /// Set by ``sheet(heights:liveBehindLowest:)``.
    var heights: [SheetHeight] = []
    var isLiveBehind = false
    /// The runs of the actions in this menu's rows: they outlive the menu's closing.
    let runs = ActionRuns()
    /// Set by the view the menu is attached to: puts the menu on the screen and returns what holds it there.
    var present: ((Shadowfax) -> AnyObject?)?
    /// What holds the menu on the screen. It is nil while the menu is closed.
    private(set) var presented: AnyObject?
    private var isAttached = false

    /// Makes a menu. Nothing runs until it is attached to a view.
    ///
    /// - Parameters:
    ///   - title: The menu's title. "Debug" when the app gives none.
    ///   - extensions: What opens the menu and what it shows, in the order it shows them.
    public init(
        title: LocalizedStringResource? = nil,
        @DebugExtensionBuilder _ extensions: () -> [any DebugExtension],
    ) {
        self.title = title ?? Words.title
        self.extensions = extensions()
    }

    /// Opens the menu over whatever is up: a screen, a sheet, a cover or an alert.
    ///
    /// Does nothing while a menu is already up, and before the view the menu is attached to is on screen.
    public func open() {
        guard presented == nil else { return }
        presented = present?(self)
    }

    /// Lets each extension start watching, the first time the menu is attached.
    func attach() {
        guard !isAttached else { return }
        isAttached = true
        for one in extensions {
            one.attach(to: self)
        }
    }

    /// The menu has left the screen.
    func closed() {
        presented = nil
        runs.menuClosed()
    }
}
