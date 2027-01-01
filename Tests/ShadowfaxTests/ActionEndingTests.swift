import Foundation
@testable import Shadowfax
import SwiftUI
import Testing

@MainActor
struct ActionEndingSaidTests {
    private let runs = ActionRuns(note: RunningNote(kept: emptyKept()))
    private let done = ActionRun.Phase.done(.done, size: nil)
    private let failed = ActionRun.Phase.failed(Refusal(), words: nil)

    private func isSaid(_ phase: ActionRun.Phase, sayingAll: Bool, by runs: ActionRuns) async -> Bool {
        var isSaid = false
        await runs.ended(runs["menu.said"], phase, nil, sayingAll: sayingAll) { isSaid = true }
        return isSaid
    }

    @Test func `with the menu gone, a long action says every ending and a plain one only a failure`() async {
        #expect(await isSaid(done, sayingAll: true, by: runs))
        #expect(await isSaid(failed, sayingAll: true, by: runs))
        #expect(await !isSaid(done, sayingAll: false, by: runs))
        #expect(await isSaid(failed, sayingAll: false, by: runs))
    }

    @Test func `with the menu up, the row says it and nothing is put over the app`() async {
        runs.close = {}
        var said = 0

        await runs.ended(runs["menu.export"], failed, nil, sayingAll: true) { said += 1 }
        runs.showed(runs["menu.export"])
        runs.menuClosed()

        #expect(said == 0)
        #expect(await isSaid(failed, sayingAll: true, by: runs))
    }

    @Test func `an ending that comes while the menu is leaving is said once it has gone, and not counted as seen`(
    ) async {
        let run = runs["menu.export"]
        run.start { _ in throw Refusal() }
        #expect(await soon { run.task == nil })
        runs.close = {}
        runs.isLeaving = { true }
        var said = 0

        await runs.ended(run, run.phase, nil, sayingAll: false) { said += 1 }
        runs.showed(run)
        #expect(said == 0)
        runs.menuClosed()

        #expect(said == 1)
        #expect(run.phase.name == "failed Refusal()")
    }

    @Test func `a row in no menu says nothing over the app`() async {
        #expect(await !isSaid(failed, sayingAll: true, by: ActionRuns(note: nil)))
    }

    @Test func `an error that closes the menu waits for it, is said, and then what follows runs`() async {
        var steps: [String] = []
        runs.close = { steps.append("closing") }
        let failure = ActionFailure(closesMenu: true) { steps.append("then") }

        let ending = Task {
            await runs.ended(runs["menu.export"], failed, failure, sayingAll: false) { steps.append("said") }
        }
        #expect(await soon { steps == ["closing"] })
        runs.menuClosed()
        await ending.value

        #expect(steps == ["closing", "said", "then"])
    }

    @Test func `an ending that closes the menu is not seen by the row drawn on the way out`() async {
        let run = runs["menu.export"]
        run.start { _ in throw Refusal() }
        #expect(await soon { run.task == nil })
        runs.close = {}
        let ending = Task {
            await runs.ended(run, run.phase, ActionFailure(closesMenu: true), sayingAll: true) {}
        }
        #expect(await soon { runs.isAskedToClose })

        runs.showed(run)
        runs.menuClosed()
        await ending.value

        #expect(run.phase.name == "failed Refusal()")
        runs.showed(run) // and at the next opening it is read
        runs.menuClosed()
        #expect(run.phase.name == "idle")
    }

    @Test func `an ending the row showed is gone at the next opening, and one it didn't stays`() async {
        let menu = Shadowfax {}
        let seen = menu.runs["menu.seen"], unseen = menu.runs["menu.unseen"]
        seen.start { _ in .done }
        unseen.start { _ in .done }
        #expect(await soon { seen.task == nil && unseen.task == nil })
        menu.runs.showed(seen)

        menu.closed()

        #expect(seen.phase.name == "idle")
        #expect(unseen.phase.name == "done")
    }

    @Test func `one menu holds one run for an id, and another menu its own`() {
        let menu = Shadowfax {}

        #expect(menu.runs["menu.export"] === menu.runs["menu.export"])
        #expect(menu.runs["menu.export"] !== Shadowfax {}.runs["menu.export"])
    }

    @Test func `what is said is the ending's title, its file and what is missing`() throws {
        let file = try aFile()
        let phase = ActionRun.Phase.done(.done(file: file, missing: ["Marmalade Pass"]), size: 5)

        let said = try #require(Ending(phase, done: "Export ready", failed: "Couldn’t export", id: "menu.export"))

        #expect(String(localized: said.title) == "Export ready")
        #expect(said.message == "export.csv · 5 bytes\nMissing\nMarmalade Pass")
        #expect(said.file == file)
        #expect(Ending(.interrupted, done: "a", failed: "b", id: "menu.export") == nil)
    }
}

/// Sharing from outside the menu: what the second lock and the app say.
@MainActor
struct ShareFromOutsideTests {
    /// Attached, and let through or shut by the second lock.
    private func menu(isLetIn: Bool) -> Shadowfax {
        let source = SecondLock.Source(
            atOnce: { isLetIn ? .simulator : .appStore },
            asked: { nil },
            center: NotificationCenter(),
            cameToFront: Notification.Name("test.cameToFront"),
            log: ShutLog { _ in },
        )
        let menu = Shadowfax(title: nil, lock: SecondLock(startsForCustomers: false, source: source)) {}
        menu.attach()
        return menu
    }

    @Test(arguments: [false, true])
    func `once the sheet closes, the file is removed only when the app says so`(removing: Bool) throws {
        let file = try aFile()
        var shown: [URL] = []

        let isShown = menu(isLetIn: true).share(file, removingAfterwards: removing) { url, closed in
            shown.append(url)
            closed()
            return true
        }

        #expect(isShown)
        #expect(shown == [file])
        #expect(isThere(file) != removing)
    }

    @Test func `where the second lock is shut, nothing is shown and nothing removed`() throws {
        let file = try aFile()
        var asked = false

        let isShown = menu(isLetIn: false).share(file, removingAfterwards: true) { _, closed in
            asked = true
            closed()
            return true
        }

        #expect(!isShown && !asked)
        #expect(isThere(file))
    }

    @Test func `with nothing to show it from, it says so and removes nothing`() throws {
        let file = try aFile()

        // On macOS there is never anything to show a share sheet from.
        #expect(!menu(isLetIn: true).share(file, removingAfterwards: true))
        #expect(isThere(file))
    }
}

@MainActor
private final class Setting {
    var isOn: Bool
    lazy var awake = Awake(isOn: { [unowned self] in isOn }, turn: { [unowned self] in isOn = $0 })

    init(_ isOn: Bool) {
        self.isOn = isOn
    }
}

/// The screen is held on while a long action runs, and afterwards is as it was, whatever way it ended.
@MainActor
struct AwakeTests {
    private let gate = Gate()

    @Test(arguments: [false, true], ["done", "failed", "stopped", "finished after Stop"])
    func `the screen is held on from start to ending, and is then as before`(before: Bool, way: String) async {
        let setting = Setting(before)
        let run = aRun()
        run.start(awake: setting.awake) { _ in
            if way == "finished after Stop" {
                await gate.passAnyway()
            } else {
                try await gate.pass()
            }
            if way == "failed" {
                throw Refusal()
            }
            return .done
        }
        #expect(setting.isOn)

        if way == "stopped" || way == "finished after Stop" {
            run.stop()
        }
        if way != "stopped" {
            gate.isOpen = true
        }

        #expect(await soon { run.task == nil })
        #expect(setting.isOn == before)
    }

    @Test func `a setting the app turns off during a run stays off`() async {
        let setting = Setting(true)
        let run = aRun()
        run.start(awake: setting.awake) { _ in
            try await gate.pass()
            return .done
        }

        setting.isOn = false
        gate.isOpen = true

        #expect(await soon { run.task == nil })
        #expect(!setting.isOn)
    }

    @Test func `with two at once, it is held until the last one ends`() async {
        let setting = Setting(false)
        let first = aRun(), second = aRun()
        let secondGate = Gate()
        first.start(awake: setting.awake) { _ in
            try await gate.pass()
            return .done
        }
        second.start(awake: setting.awake) { _ in
            try await secondGate.pass()
            return .done
        }

        gate.isOpen = true
        #expect(await soon { first.task == nil })
        #expect(setting.isOn)
        secondGate.isOpen = true

        #expect(await soon { second.task == nil })
        #expect(!setting.isOn)
    }

    @Test func `a plain action leaves the setting alone`() async {
        let setting = Setting(false)
        let run = aRun()

        run.start { _ in
            try await gate.pass()
            return .done
        }

        #expect(!setting.isOn)
        gate.isOpen = true
        #expect(await soon { run.task == nil })
    }
}
