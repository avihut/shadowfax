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
///
/// **A second lock.** The app keeps the package out of its store build. Should it get there all the same, the menu
/// stays shut in a customer's install: the App Store, another marketplace or the web. Nothing of the menu starts
/// until the package knows that the install is a tester's: at once in the simulator and in a build installed from
/// Xcode, ad hoc or enterprise, and in a TestFlight build when the system has answered.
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
    private let lock: SecondLock
    /// Whether the second lock lets what an app calls from its own code do anything. Not while it has no answer.
    var mayStart: Bool {
        lock.isOpen == true
    }

    /// ``open()`` was called while the lock had no answer yet.
    private var wantsOpen = false

    /// Makes a menu. Nothing runs until it is attached to a view.
    ///
    /// - Parameters:
    ///   - title: The menu's title. "Debug" when the app gives none.
    ///   - startsForCustomers: With `true` the second lock is off, and you take it on that anyone who has the app,
    ///     from the App Store, another marketplace or the web, can open this menu and use what is in it.
    ///   - extensions: What opens the menu and what it shows, in the order it shows them.
    public convenience init(
        title: LocalizedStringResource? = nil,
        startsForCustomers: Bool = false,
        @DebugExtensionBuilder _ extensions: () -> [any DebugExtension],
    ) {
        self.init(title: title, lock: SecondLock(startsForCustomers: startsForCustomers), extensions)
    }

    init(
        title: LocalizedStringResource?,
        lock: SecondLock,
        @DebugExtensionBuilder _ extensions: () -> [any DebugExtension],
    ) {
        self.title = title ?? Words.title
        self.lock = lock
        self.extensions = extensions()
    }

    /// Opens the menu over whatever is up: a screen, a sheet, a cover or an alert.
    ///
    /// Does nothing while a menu is already up, before the view the menu is attached to is on screen, and in a
    /// customer's install, unless the menu was made with `startsForCustomers: true`. Called while the package doesn't
    /// know yet which install this is, the menu opens when the answer is that it may.
    public func open() {
        switch lock.isOpen {
        case true?:
            guard presented == nil else { return }
            presented = present?(self)
        case false?:
            return
        case nil:
            // Before the menu is attached nothing has started, and there is nothing to keep.
            guard isAttached else { return }
            wantsOpen = true
            lock.ask()
        }
    }

    /// Starts, the first time the menu is attached: once the second lock is open, each extension starts watching.
    func attach() {
        guard !isAttached else { return }
        isAttached = true
        lock.start { [weak self] in
            guard let self else { return }
            for one in extensions {
                one.attach(to: self)
            }
            if wantsOpen {
                wantsOpen = false
                open()
            }
        }
    }

    /// The menu has left the screen.
    func closed() {
        presented = nil
        runs.menuClosed()
    }
}
