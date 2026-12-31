import SwiftUI

/// The app's own rows: any SwiftUI views, with sections of its own where it wants them.
///
/// ```swift
/// Rows {
///     Button("Load sample data") { Samples.load() }
/// }
/// ```
///
/// The app's name is the heading over them, unless they begin with a section that has a heading of its own.
///
/// A second, smaller line under a row's title is SwiftUI's own in a `Toggle` and a `LabeledContent`. In the label
/// of a `NavigationLink` or a `Button` two texts stand side by side. A link takes them in a `LabeledContent`:
///
/// ```swift
/// NavigationLink {
///     TripTotals()
/// } label: {
///     LabeledContent {} label: {
///         Text("Trip totals")
///         Text("\(count) trips")
///     }
/// }
/// ```
///
/// A button would lose its tint, and its pale look when off, in a `LabeledContent`. It takes them one over the
/// other, the second in `Color.secondary` (a plain `.secondary` there is a paler tint):
///
/// ```swift
/// Button {
///     bringBack()
/// } label: {
///     VStack(alignment: .leading) {
///         Text("Bring back removed trips")
///         Text("Puts the samples back")
///             .font(.subheadline)
///             .foregroundStyle(Color.secondary)
///     }
/// }
/// ```
///
/// The rows are made when the menu opens. A row that is a view of the app's own reads the environment as it
/// does anywhere else: `@Environment`, `@Query` and the model context included.
///
/// With no heights of the app's (`sheet(heights:)`), the menu has to know how tall the rows are before the sheet is
/// up, so it also makes them once out of sight. What a row does as it appears, in `onAppear` or `task`, then happens
/// twice. That is at each opening while the rows fit the screen. Rows that didn't fit are not made twice at the
/// openings after, until the app is started again. With heights, the rows are made for the sheet alone.
public struct Rows<Content: View>: DebugExtension {
    private let content: () -> Content

    /// Takes the rows. The closure runs when the menu is shown, not now.
    public init(@ViewBuilder _ content: @escaping () -> Content) {
        self.content = content
    }

    /// The rows, made anew from what is true now, under the app's name.
    public var rows: some View {
        UnderAppName(rows: content())
    }
}

/// A section that holds only a heading, ahead of rows that have none. The rows themselves are only looked at, never
/// taken out and put into a new list, which would centre their wrapped titles.
///
/// shortcut: each `Rows` in a menu's list puts the name over its own loose rows, so two show it twice. The real
/// thing is one heading, over the first.
private struct UnderAppName<Content: View>: View {
    let rows: Content

    var body: some View {
        Group(sections: rows) { sections in
            if sections.first?.header.isEmpty == true {
                Section {} header: {
                    Text(verbatim: appName)
                }
                #if os(iOS)
                .listSectionSpacing(0) // close over the rows it heads
                #endif
            }
        }
        rows
    }

    private var appName: String {
        // The localized value, where the app has one.
        let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName")
            ?? Bundle.main.object(forInfoDictionaryKey: "CFBundleName")
        return name as? String ?? ""
    }
}
