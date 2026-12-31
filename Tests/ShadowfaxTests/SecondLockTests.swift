import Foundation
@testable import Shadowfax
import SwiftUI
import Testing

/// Counts who is listening, so that a test can say the lock's listener is gone and not only silent.
private final class CountingCenter: NotificationCenter, @unchecked Sendable {
    nonisolated(unsafe) var listeners = 0 // every test is on the main actor

    override func addObserver(
        forName name: NSNotification.Name?, object: Any?, queue: OperationQueue?,
        using block: @escaping @Sendable (Notification) -> Void,
    ) -> any NSObjectProtocol {
        listeners += 1
        return super.addObserver(forName: name, object: object, queue: queue, using: block)
    }

    override func removeObserver(_ observer: Any) {
        listeners -= 1
        super.removeObserver(observer)
    }
}

/// Stands in for the phone and for the view the menu is attached to. It answers the lock's questions when the test
/// says so, and not before.
@MainActor
private final class Phone {
    private static let cameToFront = Notification.Name("test.cameToFront")

    var atOnce: InstallKind?
    private(set) var questions: [CheckedContinuation<InstallKind?, Never>?] = []
    private(set) var lines: [String] = []
    private(set) var shown = 0
    let center = CountingCenter()
    let bell = Doorbell()
    private(set) lazy var log = ShutLog { [unowned self] in lines.append($0) }

    func menu(startsForCustomers: Bool = false) -> Shadowfax {
        let source = SecondLock.Source(
            atOnce: { [unowned self] in atOnce },
            asked: { await self.question() },
            center: center,
            cameToFront: Self.cameToFront,
            log: log,
        )
        let lock = SecondLock(startsForCustomers: startsForCustomers, source: source)
        let menu = Shadowfax(title: nil, lock: lock) { bell }
        menu.present = { [unowned self] _ in
            shown += 1
            return NSObject()
        }
        return menu
    }

    private func question() async -> InstallKind? {
        await withCheckedContinuation { questions.append($0) }
    }

    func comeToFront() {
        center.post(name: Self.cameToFront, object: nil)
    }

    /// Waits until the lock has asked this many times.
    func asked(_ count: Int) async {
        await settle()
        #expect(questions.count == count)
    }

    func answer(_ kind: InstallKind?, to question: Int = 0) async {
        await settle()
        guard questions.indices.contains(question) else {
            Issue.record("the lock never asked question \(question)")
            return
        }
        questions[question]?.resume(returning: kind)
        questions[question] = nil
        await settle()
    }

    /// Lets what was set going on the main actor run.
    private func settle() async {
        for _ in 1 ... 100 {
            await Task.yield()
        }
    }

    /// Answers what is still open, as a test ends.
    func end() {
        for question in questions.indices {
            questions[question]?.resume(returning: nil)
            questions[question] = nil
        }
    }
}

private let notYet = "Shut: the system hasn't answered yet."
private let couldNotSay = "Shut: the system didn't say how this app was installed."
private let openAfterAll = "Open: the system has answered."

@MainActor
struct SecondLockTests {
    private let phone = Phone()

    @Test(arguments: [InstallKind.simulator, .provisioned])
    func `an install the app itself tells starts at once, asking nothing`(kind: InstallKind) async {
        phone.atOnce = kind
        let menu = phone.menu()

        menu.attach()

        #expect(phone.bell.attachments == 1)
        #expect(phone.center.listeners == 0)
        menu.open()
        #expect(phone.shown == 1)
        await phone.asked(0)
    }

    @Test func `starting for customers asks nothing and reads nothing`() async {
        phone.atOnce = .appStore // what it would have been told
        let menu = phone.menu(startsForCustomers: true)

        menu.attach()

        #expect(phone.bell.attachments == 1)
        #expect(phone.center.listeners == 0)
        #expect(phone.lines.isEmpty)
        await phone.asked(0)
    }

    @Test func `before the menu is attached, open asks nothing and keeps nothing`() async {
        let menu = phone.menu()

        menu.open()
        await phone.asked(0)
        menu.attach()
        await phone.answer(.testFlight)

        #expect(phone.shown == 0)
    }

    @Test(arguments: [InstallKind.testFlight, .other])
    func `a late yes starts the extensions, and runs the open that came before it, once`(kind: InstallKind) async {
        defer { phone.end() }
        let menu = phone.menu()
        menu.attach()
        #expect(phone.bell.attachments == 0)
        #expect(phone.center.listeners == 1)

        menu.open()
        menu.open()
        #expect(phone.shown == 0)
        await phone.answer(kind)

        #expect(phone.bell.attachments == 1)
        #expect(phone.shown == 1)
        #expect(phone.center.listeners == 0)
        #expect(phone.lines == [notYet, openAfterAll])
    }

    @Test func `a yes with no open before it shows nothing by itself`() async {
        let menu = phone.menu()
        menu.attach()

        await phone.answer(.testFlight)

        #expect(phone.lines.isEmpty)
        #expect(phone.shown == 0)
        phone.bell.ring()
        #expect(phone.shown == 1)
    }

    @Test(arguments: [InstallKind.appStore, .marketplace, .web, .newer])
    func `refused, nothing starts, nothing is left listening, and nothing asks again`(kind: InstallKind) async {
        defer { phone.end() }
        let menu = phone.menu()
        menu.attach()
        menu.open()
        await phone.asked(2) // one as it started, one for the open

        await phone.answer(kind, to: 0)

        #expect(phone.center.listeners == 0)
        menu.open()
        phone.comeToFront()
        await phone.answer(.testFlight, to: 1) // a later word doesn't undo the first
        await phone.asked(2)
        #expect(phone.bell.attachments == 0)
        #expect(phone.shown == 0)
        #expect(phone.lines == [notYet, "Shut: a customer's install (\(kind))."])
    }

    @Test func `with no answer it stays shut, and asks again at open and at the app coming to the front`() async {
        defer { phone.end() }
        let menu = phone.menu()
        menu.attach()
        await phone.asked(1)

        await phone.answer(nil, to: 0)
        #expect(phone.bell.attachments == 0)
        #expect(phone.center.listeners == 1)

        menu.open()
        await phone.asked(2)
        await phone.answer(nil, to: 1)
        phone.comeToFront()
        await phone.asked(3)
        #expect(phone.shown == 0)
        #expect(phone.lines == [couldNotSay]) // once in a launch

        await phone.answer(.testFlight, to: 2)

        #expect(phone.bell.attachments == 1)
        #expect(phone.shown == 1)
        #expect(phone.center.listeners == 0)
        #expect(phone.lines == [couldNotSay, openAfterAll])
        phone.comeToFront()
        await phone.asked(3)
    }

    @Test func `a question that never comes back holds up no later one`() async {
        defer { phone.end() }
        let menu = phone.menu()
        menu.attach()
        await phone.asked(1)

        phone.comeToFront()
        await phone.asked(2)
        menu.open()
        await phone.asked(3)
        await phone.answer(.testFlight, to: 2)

        #expect(phone.bell.attachments == 1)
        #expect(phone.shown == 1)
        #expect(phone.center.listeners == 0)
        // The first comes back long after, and changes nothing.
        await phone.answer(.appStore, to: 0)
        #expect(phone.lines == [notYet, openAfterAll])
        menu.closed()
        phone.bell.ring()
        #expect(phone.shown == 2)
    }

    @Test func `each reason it is shut gets a line of its own, once`() async {
        defer { phone.end() }
        let menu = phone.menu()
        menu.attach()
        await phone.asked(1)
        #expect(phone.lines.isEmpty) // the first ask alone has nothing to say yet

        // The first call never comes back: asked again twice.
        menu.open()
        phone.comeToFront()
        await phone.asked(3)
        #expect(phone.lines == [notYet])

        await phone.answer(nil, to: 1)
        #expect(phone.lines == [notYet, couldNotSay])
        await phone.answer(.appStore, to: 2)
        #expect(phone.lines == [notYet, couldNotSay, "Shut: a customer's install (appStore)."])
    }

    @Test func `attaching again asks nothing again`() async {
        defer { phone.end() }
        let menu = phone.menu()

        menu.attach()
        menu.attach()

        await phone.asked(1)
        #expect(phone.center.listeners == 1)
    }

    @Test func `a menu that goes away with no answer takes its listener with it`() async {
        defer { phone.end() }
        var menu: Shadowfax? = phone.menu()
        menu?.attach()
        await phone.asked(1)

        menu = nil
        await phone.asked(1)

        #expect(menu == nil && phone.center.listeners == 0)
    }

    @Test func `the log says each line once in a launch, and no line swallows another`() {
        phone.log.say("first")
        phone.log.say("second")
        phone.log.say("first")

        #expect(phone.lines == ["first", "second"])
    }
}
