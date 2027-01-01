@testable import Shadowfax
import SwiftUI
import Testing

/// Stands in for the view the menu is attached to: it counts what it is asked to put on the screen.
@MainActor
private final class Screen {
    final class Sheet {}

    private(set) var shown = 0
    private(set) weak var sheet: Sheet?
    /// The view has left its window, as the signed-in screens do at a sign out.
    var isGone = false

    func attach(_ menu: Shadowfax) {
        menu.present = { [weak self] _ in
            let sheet = Sheet()
            self?.shown += 1
            self?.sheet = sheet
            return sheet
        }
        menu.canPresent = { [weak self] in self?.isGone == false }
        menu.attach()
    }
}

@MainActor
private final class Count {
    private(set) var made = 0

    func title() -> String {
        made += 1
        return "A row"
    }
}

@MainActor
struct OpeningTests {
    private let screen = Screen()

    @Test func `a trigger an app writes itself opens the menu`() {
        let bell = Doorbell()
        let menu = Shadowfax(startsForCustomers: true) { bell }
        screen.attach(menu)

        bell.ring()

        #expect(screen.shown == 1)
    }

    @Test func `with no trigger listed, only code opens the menu`() {
        let menu = Shadowfax(startsForCustomers: true) {}
        screen.attach(menu)
        #expect(screen.shown == 0)

        menu.open()

        #expect(screen.shown == 1)
    }

    @Test func `open does nothing before the menu is attached to a view`() {
        let menu = Shadowfax(startsForCustomers: true) {}

        menu.open()

        #expect(menu.presented == nil)
    }

    @Test func `a second trigger never stacks a second menu`() {
        let bell = Doorbell()
        let menu = Shadowfax(startsForCustomers: true) { bell }
        screen.attach(menu)

        bell.ring()
        bell.ring()
        menu.open()

        #expect(screen.shown == 1)
    }

    @Test func `a shake is told that the menu would open only where it would`() {
        let menu = Shadowfax(startsForCustomers: true) {}
        #expect(!menu.wouldOpen, "never attached")

        screen.attach(menu)
        #expect(menu.wouldOpen)

        screen.isGone = true
        #expect(!menu.wouldOpen, "attached, and its view has left its window")

        screen.isGone = false
        menu.open()
        #expect(!menu.wouldOpen, "up already")
    }

    @Test func `a shake is told no while the second lock is shut`() {
        let menu = Shadowfax(title: nil, lock: lock(.appStore)) {}
        screen.attach(menu)

        #expect(!menu.wouldOpen)
    }

    @Test func `attaching again starts no extension twice`() {
        let bell = Doorbell()
        let menu = Shadowfax(startsForCustomers: true) { bell }

        screen.attach(menu)
        screen.attach(menu)

        #expect(bell.attachments == 1)
    }

    @Test func `closed, the menu holds nothing of what was on the screen, and opens again`() {
        let menu = Shadowfax(startsForCustomers: true) {}
        screen.attach(menu)
        menu.open()
        #expect(screen.sheet != nil)

        menu.closed()

        #expect(menu.presented == nil)
        #expect(screen.sheet == nil)
        menu.open()
        #expect(screen.shown == 2)
    }

    @Test func `the rows are not made when the menu is built, attached or opened`() {
        let count = Count()
        let menu = Shadowfax(startsForCustomers: true) {
            Rows { Text(verbatim: count.title()) }
        }
        screen.attach(menu)

        menu.open()

        // The screen here draws nothing, so nothing has asked for the rows.
        #expect(count.made == 0)
        _ = menu.extensions.first?.rows
        #expect(count.made == 1)
    }

    @Test(arguments: [false, true])
    func `the list keeps its order, its conditions and its loops`(extra: Bool) {
        let first = Doorbell(), second = Doorbell(), third = Doorbell()
        let menu = Shadowfax(startsForCustomers: true) {
            first
            if extra {
                second
            }
            for bell in [third] {
                bell
            }
        }

        let listed = menu.extensions.compactMap { $0 as? Doorbell }.map(ObjectIdentifier.init)

        #expect(listed == (extra ? [first, second, third] : [first, third]).map(ObjectIdentifier.init))
    }

    @Test func `the title is Debug unless the app gives one`() {
        #expect(String(localized: Shadowfax {}.title) == "Debug")
        #expect(String(localized: Shadowfax(title: "Trail tools", startsForCustomers: true) {}.title) == "Trail tools")
    }
}
