import SwiftUI

/// Whether enough of a row can be seen for it to have been read: at least half of it inside `space`, and of a row
/// taller than that, enough to fill half of it. `space` is what of the list lies between the title bar and its foot,
/// in the row's coordinates. Nil where the row is in no list: having appeared is then enough.
func canBeRead(_ row: CGRect, within space: CGRect?) -> Bool {
    guard let space else { return true }
    let needed = min(row.height, space.height) / 2
    return needed > 0 && min(row.maxY, space.maxY) - max(row.minY, space.minY) >= needed
}

/// Calls `read` while its view is on the screen with enough of it in sight: when it appears, when it is scrolled
/// into sight and when `endings` changes. No body reads what it keeps, so scrolling draws no row again.
struct WhenRead: ViewModifier {
    let endings: Int
    let read: @MainActor () -> Void
    @State private var isOnScreen = false
    @State private var isInSight = false

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: Bool.self) { proxy in
                canBeRead(CGRect(origin: .zero, size: proxy.size), within: proxy.bounds(of: .scrollView))
            } action: {
                isInSight = $0
                readIfInSight()
            }
            .onAppear {
                isOnScreen = true
                readIfInSight()
            }
            .onDisappear { isOnScreen = false }
            // An ending of a run that was over at once leaves what the row shows as it was: no view appears for it.
            .onChange(of: endings) { readIfInSight() }
    }

    private func readIfInSight() {
        if isOnScreen, isInSight {
            read()
        }
    }
}
