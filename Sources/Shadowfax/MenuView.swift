import SwiftUI
#if canImport(UIKit)
    import UIKit
#endif

/// What the sheet holds: the title, the close button and every extension's rows, or the empty menu.
struct MenuView: View {
    private let menu: Shadowfax
    /// Whether the sheet's heights go by the rows, as they do where the app names none.
    private let goesByRows: Bool
    private let close: () -> Void
    @Environment(\.dynamicTypeSize) private var textSize
    @State private var rowsHeights = RowsHeights()
    @State private var place = MenuPlace()

    init(menu: Shadowfax, goesByRows: Bool = true, close: @escaping () -> Void) {
        self.menu = menu
        self.goesByRows = goesByRows
        self.close = close
    }

    var body: some View {
        // `Group(sections:)` only tells how many rows there are. The list gets the rows as the extensions wrote them:
        // a row taken out here and put into a new list wraps its title centred. It stands outside the stack, so that
        // the heights are said on the sheet's own content.
        Group(sections: rows) { sections in
            if goesByRows {
                stack(isEmpty: sections.isEmpty)
                    .presentationDetents(rowsHeights.detents(
                        rows: sections.reduce(0) { $0 + $1.content.count },
                        isTextVeryLarge: textSize.isAccessibilitySize,
                    ))
            } else {
                stack(isEmpty: sections.isEmpty)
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

    private func stack(isEmpty: Bool) -> some View {
        NavigationStack {
            Group {
                if isEmpty {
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
                        // The background of a list, so the empty menu looks like one with rows at the full height.
                        // At half, a list is see-through and this is not.
                        .background(Color(uiColor: .systemGroupedBackground))
                    #endif
                } else {
                    List { rows }
                        .onGeometryChange(for: CGRect.self) {
                            $0.frame(in: .global)
                        } action: {
                            place.list = $0
                        }
                        .onGeometryChange(for: CGFloat.self) {
                            $0.safeAreaInsets.top
                        } action: {
                            place.bar = $0
                        }
                }
            }
            .navigationTitle(menu.title)
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        CloseButton(action: close)
                            .accessibilityIdentifier("menu.close")
                    }
                }
        }
        .onGeometryChange(for: CGRect.self) {
            $0.frame(in: .global)
        } action: {
            place.sheet = $0
        }
        // On the stack, so that the rows of a pushed screen have it too.
        .environment(\.menuPlace, place)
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

/// The button in a bar that puts a sheet of the package's away: the system's own, and before iOS 26, which has none,
/// a plain one that says "Close".
package struct CloseButton: View {
    private let action: () -> Void

    package init(action: @escaping () -> Void) {
        self.action = action
    }

    package var body: some View {
        if #available(iOS 26, *) {
            Button(role: .close, action: action)
        } else {
            Button(action: action) {
                Text(Words.close)
            }
        }
    }
}
