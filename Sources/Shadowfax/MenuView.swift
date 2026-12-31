import SwiftUI
#if canImport(UIKit)
    import UIKit
#endif

/// What the sheet holds: the title, the close button and every extension's rows, or the empty menu.
struct MenuView: View {
    let menu: Shadowfax
    let close: () -> Void
    /// Set on the copy that is only laid out, to find how tall the rows need the sheet to be: it is told the height.
    var measured: ((CGFloat) -> Void)?

    var body: some View {
        NavigationStack {
            // `Group(sections:)` only tells whether there is any row. The list gets the rows as the extensions wrote
            // them: a row taken out here and put into a new list wraps its title centred.
            Group(sections: rows) { sections in
                if sections.isEmpty {
                    if measured == nil {
                        noRows.frame(maxWidth: .infinity, maxHeight: .infinity)
                        #if canImport(UIKit)
                            // The background of a list, so the empty menu looks like one with rows.
                            .background(Color(uiColor: .systemGroupedBackground))
                        #endif
                    } else {
                        ScrollView { noRows }.onContentHeight(measured)
                    }
                } else {
                    List { rows }.onContentHeight(measured)
                }
            }
            .navigationTitle(menu.title)
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button(role: .close, action: close)
                            .accessibilityIdentifier("menu.close")
                    }
                }
        }
    }

    private var noRows: some View {
        ContentUnavailableView {
            Label {
                Text(Words.noRows)
            } icon: {
                Image(systemName: "text.alignleft")
            }
        } description: {
            Text(Words.noRowsDetail)
        }
    }

    private var rows: some View {
        ForEach(menu.extensions.indices, id: \.self) { index in
            rows(of: menu.extensions[index])
        }
    }

    private func rows(of one: some DebugExtension) -> AnyView {
        AnyView(one.rows)
    }
}

private extension View {
    /// Tells `take`, where there is one, how tall a sheet would show all of this scrolling view: its content and the
    /// bar
    /// above it.
    func onContentHeight(_ take: ((CGFloat) -> Void)?) -> some View {
        onScrollGeometryChange(for: CGFloat.self) { geometry in
            geometry.contentSize.height > 0 ? geometry.contentSize.height + geometry.contentInsets.top : 0
        } action: { _, height in
            if height > 0 {
                take?(height)
            }
        }
    }
}
