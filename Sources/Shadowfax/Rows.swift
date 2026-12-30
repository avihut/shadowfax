import SwiftUI

/// The app's own rows: any SwiftUI views, with sections of its own where it wants them. Rows given no section
/// are shown under the app's name.
///
/// ```swift
/// Rows {
///     Button("Load sample data") { Samples.load() }
/// }
/// ```
///
/// The rows are made when the menu opens. A row that is a view of the app's own reads the environment as it
/// does anywhere else: `@Environment`, `@Query` and the model context included.
public struct Rows<Content: View>: DebugExtension {
    private let content: () -> Content

    /// Takes the rows. The closure runs when the menu is shown, not now.
    public init(@ViewBuilder _ content: @escaping () -> Content) {
        self.content = content
    }

    /// The rows, made anew from what is true now.
    public var rows: Content {
        content()
    }
}
