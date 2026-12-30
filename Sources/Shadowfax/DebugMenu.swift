import SwiftUI

public extension View {
    /// Attaches the debug menu to the app: the one line an app adds, on its root view.
    ///
    /// The menu's rows see the environment set **outside** this modifier, so write it first, and then what the
    /// rows are to see:
    ///
    /// ```swift
    /// RootView()
    ///     .debugMenu(TestTools.menu)   // first
    ///     .environment(store)          // then what the rows read
    ///     .modelContainer(container)
    /// ```
    ///
    /// A later change there, to the dark, the text size or a value of the app's, reaches an open menu.
    ///
    /// On macOS, where the package builds for its logic tests, this does nothing.
    func debugMenu(_ menu: Shadowfax) -> some View {
        #if canImport(UIKit)
            modifier(DebugMenuModifier(menu: menu))
        #else
            self
        #endif
    }
}

extension View {
    /// Hands `take` the whole environment at this point, and again after every change of it.
    ///
    /// SwiftUI runs a view again only for the keys it has read, so a copy kept from `@Environment(\.self)` or from a
    /// representable's context is never brought up to date. A transform of the whole environment is run again.
    func handingOverEnvironment(to take: @escaping (EnvironmentValues) -> Void) -> some View {
        transformEnvironment(\.self) { take($0) }
    }
}

#if canImport(UIKit)
    private struct DebugMenuModifier: ViewModifier {
        let menu: Shadowfax
        @State private var kept = KeptEnvironment()

        func body(content: Content) -> some View {
            let _: Void = TemporaryTrace.note("DebugMenuModifier.body")
            content.background {
                MenuAnchor(menu: menu, kept: kept)
                    .handingOverEnvironment { kept.take($0, for: menu) }
            }
        }
    }
#endif
