import SwiftUI
#if canImport(UIKit)
    import UIKit
#endif

public extension View {
    /// A long press on the row offers to copy `text`. The button is `menu.copy` for UI tests.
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
