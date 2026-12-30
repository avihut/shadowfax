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

#if canImport(UIKit)
    /// Reads the environment where `.debugMenu` is written. Because it reads all of it, SwiftUI runs it again on
    /// every change there, and so an open menu hears of each.
    private struct DebugMenuModifier: ViewModifier {
        let menu: Shadowfax
        @Environment(\.self) private var environment

        func body(content: Content) -> some View {
            content.background {
                MenuAnchor(menu: menu, environment: environment)
            }
        }
    }
#endif
