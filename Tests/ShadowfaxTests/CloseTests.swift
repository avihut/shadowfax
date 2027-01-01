@testable import Shadowfax
import Testing

/// Stands in for the menu's window while a question is still closing. UIKit's transition answers `isQueued`, and
/// what it was handed to run at the end is kept until the test ends the transition, or never does.
@MainActor
private final class Closing: MenuOnScreen {
    let departure = Departure()
    let isLeaving = false
    /// How often the menu was taken off the screen.
    private(set) var left = 0
    private let isQueued: Bool
    private var isInTransition = true
    private var completions: [@Sendable () -> Void] = []

    init(_ menu: Shadowfax, isQueued: Bool) {
        self.isQueued = isQueued
        departure.steps = { [weak self, weak menu] in
            self?.left += 1
            menu?.closed()
        }
        menu.present = { [unowned self] _ in self }
        menu.attach()
        menu.open()
    }

    func close() {
        guard isInTransition else { return departure.leave() }
        departure.wait { done in
            completions.append(done)
            return isQueued
        } then: { [weak self] in
            self?.close()
        }
    }

    /// The transition ends, and UIKit runs what it was handed.
    func endTransition() async {
        isInTransition = false
        for completion in completions {
            completion()
        }
        completions = []
        await settle()
    }
}

@MainActor
struct CloseTests {
    private let stage = Stage()

    @Test func `with no menu up, what was given runs before close returns`() {
        let menu = Shadowfax(startsForCustomers: true) {}
        stage.attach(menu)
        var ran = 0

        menu.close { ran += 1 }

        #expect(ran == 1)
        #expect(stage.asked == 0)
    }

    @Test func `with the menu up, it runs once the menu has left the screen, and not before`() {
        let menu = Shadowfax(startsForCustomers: true) {}
        stage.attach(menu)
        menu.open()
        var ran: [Int] = []

        menu.close { ran.append(1) }
        menu.close { ran.append(2) }

        #expect(ran.isEmpty)
        #expect(stage.asked == 2)
        stage.gone()
        #expect(ran == [1, 2])
        stage.gone() // and never again
        #expect(ran == [1, 2])
    }

    @Test func `what runs after the close may open the menu again`() {
        let menu = Shadowfax(startsForCustomers: true) {}
        stage.attach(menu)
        menu.open()

        menu.close { menu.open() }
        stage.gone()

        #expect(stage.shown == 2)
        #expect(menu.presented != nil)
    }

    @Test func `close alone asks the menu to leave`() {
        let menu = Shadowfax(startsForCustomers: true) {}
        stage.attach(menu)
        menu.open()

        menu.close()

        #expect(stage.asked == 1)
    }

    /// A NO was never seen from UIKit. By its header the completion may then run or not, and a YES runs it.
    @Test(arguments: [(isQueued: true, completes: true), (false, true), (false, false)])
    func `whatever UIKit answers, the menu goes and what was given runs once`(isQueued: Bool, completes: Bool) async {
        let menu = Shadowfax(startsForCustomers: true) {}
        let window = Closing(menu, isQueued: isQueued)
        var ran: [Int] = []

        menu.close { ran.append(1) }
        menu.close { ran.append(2) }

        // At YES the menu waits, and at NO it is gone at once.
        #expect(window.left == (isQueued ? 0 : 1))
        if completes {
            await window.endTransition()
        }
        #expect(window.left == 1)
        #expect(ran == [1, 2])
        #expect(menu.presented == nil)
    }

    @Test func `a completion that comes after the person has closed the menu does nothing`() async {
        let menu = Shadowfax(startsForCustomers: true) {}
        let window = Closing(menu, isQueued: true)
        var ran = 0

        menu.close { ran += 1 }
        window.departure.leave() // the sheet's own dismissal
        await window.endTransition()

        #expect(window.left == 1)
        #expect(ran == 1)
    }
}
