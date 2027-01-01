import SwiftUI

/// Anything a menu is made of. The package's own triggers and rows are built on this and nothing else, so an
/// app's extension can do all that they do.
///
/// Both parts are optional: an extension that only opens the menu writes ``attach(to:)``, and one that only
/// shows rows writes ``rows``.
@MainActor
public protocol DebugExtension {
    /// The type of ``rows``. Swift works it out from them.
    associatedtype RowsContent: View = EmptyView

    /// What the extension shows in the menu: any SwiftUI rows and sections. They are asked for only while the
    /// menu is open.
    @ViewBuilder var rows: RowsContent { get }

    /// Called once, when the app has attached the menu to a view and the second lock lets the package start, which
    /// can be a moment later. In a customer's install it is never called, unless the app passed
    /// `startsForCustomers: true`. An extension that opens the menu when something happens starts watching here, and
    /// calls ``Shadowfax/open()`` then. It holds the menu weakly.
    ///
    /// Nothing that runs while the menu is closed may start here, unless the extension is the trigger itself.
    func attach(to menu: Shadowfax)
}

public extension DebugExtension {
    /// Watches for nothing.
    func attach(to _: Shadowfax) {}
}

public extension DebugExtension where RowsContent == EmptyView {
    /// Shows nothing.
    var rows: EmptyView {
        EmptyView()
    }
}

extension DebugExtension {
    /// ``rows`` with their type rubbed out. It is a member so that an `any DebugExtension` is opened by the call on
    /// it: the compiler of Xcode 26.3 doesn't open one that is handed to a `some DebugExtension` argument.
    var erasedRows: AnyView {
        AnyView(rows)
    }
}

/// Collects the extensions written in `Shadowfax { … }`, in order.
@resultBuilder
@MainActor
public enum DebugExtensionBuilder {
    /// One extension.
    public static func buildExpression(_ one: some DebugExtension) -> [any DebugExtension] {
        [one]
    }

    /// The lines of the list, one after another.
    public static func buildBlock(_ parts: [any DebugExtension]...) -> [any DebugExtension] {
        parts.flatMap(\.self)
    }

    /// An `if` without an `else`.
    public static func buildOptional(_ part: [any DebugExtension]?) -> [any DebugExtension] {
        part ?? []
    }

    /// The first branch of an `if` or a `switch`.
    public static func buildEither(first part: [any DebugExtension]) -> [any DebugExtension] {
        part
    }

    /// The other branch.
    public static func buildEither(second part: [any DebugExtension]) -> [any DebugExtension] {
        part
    }

    /// A `for` loop.
    public static func buildArray(_ parts: [[any DebugExtension]]) -> [any DebugExtension] {
        parts.flatMap(\.self)
    }

    /// An `if #available`.
    public static func buildLimitedAvailability(_ part: [any DebugExtension]) -> [any DebugExtension] {
        part
    }
}
