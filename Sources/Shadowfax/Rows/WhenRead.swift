import SwiftUI

/// Whether enough of a row can be seen for it to have been read: at least half of it inside `space`, and of a row
/// taller than that, enough to fill half of it. Both are in the window's coordinates.
func canBeRead(_ row: CGRect, within space: CGRect) -> Bool {
    let needed = min(row.height, space.height) / 2
    return needed > 0 && min(row.maxY, space.maxY) - max(row.minY, space.minY) >= needed
}

/// Where the menu's list lies, as each part of the menu last said. A row reads it when it has something to ask, and
/// no body does, so nothing is drawn again when it moves.
@MainActor
final class MenuPlace {
    /// The list's own frame in the window, which is what of it lies below the title bar.
    var list = CGRect.zero
    /// How far the title bar's lower edge is below the sheet's upper edge.
    var bar: CGFloat = 0
    /// The sheet's content. It is still there when a pushed screen covers the list, and says where the sheet is now.
    var sheet: CGRect?

    /// Where a row of the menu can be seen. A row on a pushed screen is asked by the list below it, so a list frame
    /// from before the sheet was pulled up or down is held to the sheet's edge: a mistake then says an ending once
    /// too often.
    ///
    /// shortcut: on a pushed screen whose bar is taller than the menu's, with a large title or a search field, a row
    /// under the extra height counts as read. The real thing is told that screen's own bar.
    var space: CGRect {
        guard let sheet else { return list }
        let top = max(list.minY, sheet.minY + bar)
        return CGRect(x: list.minX, y: top, width: list.width, height: max(0, min(list.maxY, sheet.maxY) - top))
    }
}

extension EnvironmentValues {
    /// Where the menu's list lies: the menu's view sets it.
    @Entry var menuPlace: MenuPlace?
}

/// Calls `read` while its view is on the screen with enough of it in sight: when it appears, when it is scrolled
/// into sight and when `endings` changes. The row's and the list's latest frames are compared at that moment: the
/// list moves without the row, so a yes worked out earlier can be old.
struct WhenRead: ViewModifier {
    let endings: Int
    let read: @MainActor () -> Void
    @Environment(\.menuPlace) private var menu
    @State private var row = Row()

    /// What the view knows of itself. No body reads any of it, so scrolling draws no row again.
    private final class Row {
        var frame: CGRect?
        /// Counted, since a view may be said to appear before it is said to have gone.
        var onScreen = 0
        var wasInSight = false
    }

    func body(content: Content) -> some View {
        content
            // A row in no menu is read once it has appeared, so nothing of it is measured.
            .onGeometryChange(for: CGRect?.self) { [isInMenu = menu != nil] proxy in
                isInMenu ? proxy.frame(in: .global) : nil
            } action: {
                row.frame = $0
                readIfInSight(isMove: true)
            }
            .onAppear {
                row.onScreen += 1
                readIfInSight()
            }
            .onDisappear { row.onScreen -= 1 }
            // An ending of a run that was over at once leaves what the row shows as it was: no view appears for it.
            .onChange(of: endings) { readIfInSight() }
    }

    /// - Parameter isMove: A move reads only as it brings the row into sight, not at every point of a scroll.
    private func readIfInSight(isMove: Bool = false) {
        guard row.onScreen > 0 else { return }
        let wasInSight = row.wasInSight
        if let menu { // TRIAL: never merged
            trialWrite("list \(menu.list) bar \(menu.bar) sheet \(String(describing: menu.sheet)) "
                + "row \(String(describing: row.frame)) space \(menu.space)\n")
        }
        row.wasInSight = menu.map { menu in
            row.frame.map { canBeRead($0, within: menu.space) } ?? false
        } ?? true
        if row.wasInSight, !(isMove && wasInSight) {
            read()
        }
    }
}

/// TRIAL: the simulator's apps write to the Mac's own /tmp, where the job picks it up.
private func trialWrite(_ line: String) {
    let path = "/tmp/trial-places.txt"
    if !FileManager.default.fileExists(atPath: path) {
        FileManager.default.createFile(atPath: path, contents: nil)
    }
    guard let file = FileHandle(forWritingAtPath: path) else { return }
    defer { try? file.close() }
    _ = try? file.seekToEnd()
    try? file.write(contentsOf: Data(line.utf8))
}
