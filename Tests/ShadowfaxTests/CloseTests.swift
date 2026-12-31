@testable import Shadowfax
import Testing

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
}
