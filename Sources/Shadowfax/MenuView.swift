import SwiftUI

/// What the sheet holds: the title, the close button and every extension's rows, or the empty menu.
struct MenuView: View {
    let menu: Shadowfax
    let close: () -> Void

    var body: some View {
        NavigationStack {
            // `Group(sections:)` only tells whether there is any row. The list gets the rows as the extensions wrote
            // them: a row taken out here and put into a new list wraps its title centred.
            // shortcut: no app name over the loose rows, which the boards draw. The real thing is a heading that
            // needs no row taken out.
            Group(sections: rows) { sections in
                if sections.isEmpty {
                    // Over an empty list, so it sits on the same background as a menu with rows.
                    List {}
                        .overlay {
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
                } else {
                    List { rows }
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

    private var rows: some View {
        ForEach(menu.extensions.indices, id: \.self) { index in
            rows(of: menu.extensions[index])
        }
    }

    private func rows(of one: some DebugExtension) -> AnyView {
        AnyView(one.rows)
    }
}
