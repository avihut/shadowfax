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
            background {
                // The anchor is made inert in UIKit. A SwiftUI modifier around it would be part of the
                // environment it reads, and that environment is handed to the menu.
                if TemporaryWay.wrapsAnchor {
                    MenuAnchor(menu: menu)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                } else {
                    MenuAnchor(menu: menu)
                }
            }
        #else
            self
        #endif
    }
}
