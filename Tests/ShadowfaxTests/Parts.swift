import Foundation
@testable import Shadowfax

/// Switches kept in a folder of the test's own, and what an earlier launch left there.
@MainActor
func emptySwitches(left: [String: Bool]? = nil) -> (switches: Switches, kept: Kept) {
    let kept = emptyKept()
    if let left {
        kept.set(left, for: "switches")
    }
    return (Switches(kept: kept), kept)
}

/// A lock that is told at once what kind of install this is.
@MainActor
func lock(_ kind: InstallKind) -> SecondLock {
    SecondLock(startsForCustomers: false, source: SecondLock.Source(
        atOnce: { kind },
        asked: { nil },
        center: NotificationCenter(),
        cameToFront: Notification.Name("test.cameToFront"),
        log: ShutLog { _ in },
    ))
}

/// Stands in for the view the menu is attached to and for the menu's window: it goes when the test says so.
@MainActor
final class Stage {
    private final class Sheet: MenuOnScreen {
        var onClose: () -> Void = {}
        let isLeaving = false

        func close() {
            onClose()
        }
    }

    private(set) var shown = 0
    private(set) var asked = 0
    private var menu: Shadowfax?

    func attach(_ menu: Shadowfax) {
        self.menu = menu
        menu.present = { [unowned self] _ in
            shown += 1
            let sheet = Sheet()
            sheet.onClose = { [unowned self] in asked += 1 }
            return sheet
        }
        menu.attach()
    }

    /// The sheet has left the screen.
    func gone() {
        menu?.closed()
    }
}

/// Lets what was set going on the main actor run.
@MainActor
func settle() async {
    for _ in 1 ... 100 {
        await Task.yield()
    }
}
