import SwiftUI
#if canImport(UIKit)
    import UIKit
#endif

/// What the sheet holds: the title, the close button and every extension's rows, or the empty menu.
struct MenuView: View {
    let menu: Shadowfax
    let close: () -> Void

    var body: some View {
        NavigationStack {
            // `Group(sections:)` only tells whether there is any row. The list gets the rows as the extensions wrote
            // them: a row taken out here and put into a new list wraps its title centred.
            Group(sections: rows) { sections in
                if sections.isEmpty {
                    ContentUnavailableView {
                        Label {
                            Text(Words.noRows)
                        } icon: {
                            Image(systemName: "text.alignleft")
                        }
                    } description: {
                        Text(Words.noRowsDetail)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    #if canImport(UIKit)
                        // The background of a list, so the empty menu looks like one with rows.
                        .background(Color(uiColor: .systemGroupedBackground))
                    #endif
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
        // The rows' runs are the menu's, and an ending may ask for the menu to close.
        .environment(\.actionRuns, menu.runs)
        // Weakly: the runs are the menu's, and would else hold it.
        .onAppear { [weak menu] in
            menu?.runs.close = { menu?.close() }
            menu?.runs.isLeaving = { menu?.isLeaving == true }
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
