import SwiftUI
#if canImport(UIKit)
    import UIKit
#endif

public extension View {
    /// A long press on the row offers to copy `text`. The button is `menu.copy` for UI tests. It is a context menu:
    /// on a row with a context menu of the app's own it is untried.
    ///
    /// ```swift
    /// LabeledContent("Build", value: build)
    ///     .copies(build)
    /// ```
    func copies(_ text: String) -> some View {
        contextMenu {
            Button {
                #if canImport(UIKit)
                    UIPasteboard.general.string = text
                #endif
            } label: {
                Label {
                    Text(Words.copy)
                } icon: {
                    Image(systemName: "doc.on.doc")
                }
            }
            .accessibilityIdentifier("menu.copy")
        }
    }
}
