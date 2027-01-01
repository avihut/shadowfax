import Foundation
@testable import Shadowfax
import SwiftUI
import Testing

struct Refusal: Error {}

/// Waits, a moment at a time, for what another task is about to do.
@MainActor
func soon(_ isTrue: () -> Bool) async -> Bool {
    for _ in 1 ... 500 {
        if isTrue() {
            return true
        }
        try? await Task.sleep(for: .milliseconds(10))
    }
    return false
}

/// Holds an action until the test lets it go on.
@MainActor
final class Gate {
    var isOpen = false

    /// Ends at cancellation, as an action that looks for it does.
    func pass() async throws {
        while !isOpen {
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    /// Goes on to its end whatever is cancelled.
    func passAnyway() async {
        while !isOpen {
            await Task.yield()
        }
    }
}

extension ActionRun.Phase {
    var name: String {
        switch self {
        case .idle: "idle"
        case .running: "running"
        case .done: "done"
        case let .failed(error, _): "failed \(error)"
        case .interrupted: "interrupted"
        }
    }

    var ending: ActionEnding? {
        if case let .done(ending, _) = self {
            ending
        } else {
            nil
        }
    }
}

@MainActor
func aRun(_ kept: Kept = emptyKept()) -> ActionRun {
    ActionRun(id: "menu.export", note: RunningNote(kept: kept), phase: .idle)
}

/// A file made for one test, in a folder of its own.
func aFile() throws -> URL {
    let folder = FileManager.default.temporaryDirectory.appending(path: "action-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let file = folder.appending(path: "export.csv")
    try Data("name\n".utf8).write(to: file)
    return file
}

func isThere(_ file: URL) -> Bool {
    FileManager.default.fileExists(atPath: file.path(percentEncoded: false))
}

@MainActor
struct ActionRunTests {
    private let gate = Gate()

    @Test func `an action is running with the progress it says, then done`() async {
        let run = aRun()
        run.start { progress in
            progress.update(1912, of: 4130, "1,912 of 4,130 trips")
            try await gate.pass()
            return .done
        }

        #expect(run.phase.name == "running")
        #expect(await soon { run.progress.fraction != nil })
        #expect(run.progress.fraction == 1912.0 / 4130)
        #expect(run.progress.detail.map { String(localized: $0) } == "1,912 of 4,130 trips")
        gate.isOpen = true

        #expect(await soon { run.phase.name == "done" })
    }

    @Test func `an action that throws has failed, with the words the app chose for it`() async {
        let run = aRun()
        var said: [String] = []

        run.start { _ in throw Refusal() } onError: { _ in ActionFailure("Not today.", closesMenu: true) } ended: {
            said.append("\($0.name), closes \($1?.closesMenu == true)")
        }

        #expect(await soon { !said.isEmpty })
        #expect(said == ["failed Refusal(), closes true"])
        guard case let .failed(_, words) = run.phase else {
            Issue.record("the run has not failed")
            return
        }
        #expect(words.map { String(localized: $0) } == "Not today.")
    }

    @Test func `a second start while a run is going does nothing`() async {
        let run = aRun()
        var starts = 0
        let work: ActionWork = { _ in
            starts += 1
            try await gate.pass()
            return .done
        }

        run.start(work)
        run.start(work)
        gate.isOpen = true

        #expect(await soon { run.phase.name == "done" })
        #expect(starts == 1)
        run.start(work) // and once it has ended, it goes again
        #expect(await soon { starts == 2 })
    }

    @Test func `pressing Stop cancels the task, and nothing is asked or said of an error after it`() async {
        let run = aRun()
        var asked = 0, said = 0
        run.start { _ in
            try await gate.pass()
            return .done
        } onError: { _ in
            asked += 1
            return nil
        } ended: { _, _ in said += 1 }

        run.stop()

        #expect(run.isStopping)
        #expect(run.phase.name == "running")
        #expect(await soon { run.phase.name == "idle" })
        #expect(asked == 0 && said == 0 && run.task == nil)
    }

    @Test(arguments: [false, true])
    func `a file finished after Stop is removed only when the app says so`(removing: Bool) async throws {
        let run = aRun()
        let file = try aFile()
        run.start { _ in
            await gate.passAnyway()
            return .done(file: file, removingAfterwards: removing)
        }

        run.stop()
        gate.isOpen = true

        #expect(await soon { run.phase.name == "idle" })
        #expect(isThere(file) != removing)
    }

    @Test(arguments: [false, true])
    func `a shared file is removed only when the app says so`(removing: Bool) async throws {
        let run = aRun()
        let file = try aFile()
        run.start { _ in .done(file: file, removingAfterwards: removing, missing: ["Marmalade Pass"]) }
        #expect(await soon { run.phase.name == "done" })
        guard case let .done(_, size) = run.phase else { return }
        #expect(size == 5)

        run.shared(file)

        #expect(isThere(file) != removing)
        #expect(run.phase.ending?.file == (removing ? nil : file))
        #expect(run.phase.ending?.missing == ["Marmalade Pass"])
    }

    @Test func `a folder is never removed`() throws {
        let folder = try aFile().deletingLastPathComponent()

        remove(handedOver: folder)

        #expect(isThere(folder))
    }

    @Test func `when an action has ended, nothing of it is held`() async {
        final class Held {}
        let run = aRun()
        var held: Held? = Held()
        weak let watched = held
        run.start { [held] _ in
            _ = held
            return .done
        }
        held = nil

        #expect(await soon { run.task == nil })
        #expect(await soon { watched == nil })
    }

    @Test func `the bar stays between nothing and all, and there is none without a total`() {
        let progress = ActionProgress()

        progress.update(7, of: 5)
        #expect(progress.fraction == 1)
        progress.update(-1, of: 5)
        #expect(progress.fraction == 0)
        progress.update(3, of: 0)
        #expect(progress.fraction == nil)
    }
}

@MainActor
struct RunningNoteTests {
    private let kept = emptyKept()
    private let gate = Gate()

    private var written: [String]? {
        kept.value(for: "running") as? [String]
    }

    @Test func `an action is noted while it runs, and not once it has ended`() async {
        let run = aRun(kept)
        run.start { _ in
            try await gate.pass()
            return .done
        }

        #expect(written == ["menu.export"])
        gate.isOpen = true
        #expect(await soon { run.task == nil })
        #expect(written == nil)
    }

    @Test func `two runs of one id, in two menus, are two in the note`() async {
        let note = RunningNote(kept: kept)
        let one = ActionRuns(note: note)["menu.export"], other = ActionRuns(note: note)["menu.export"]
        let work: ActionWork = { _ in
            try await gate.pass()
            return .done
        }
        one.start(work)
        other.start(work)

        one.stop()

        #expect(await soon { one.task == nil })
        #expect(written == ["menu.export"])
        gate.isOpen = true
    }

    @Test func `a run the app was ended in the middle of says so, once`() {
        kept.set(["menu.export"], for: "running")

        let runs = ActionRuns(note: RunningNote(kept: kept))

        #expect(runs["menu.export"].phase.name == "interrupted")
        #expect(runs["menu.reset"].phase.name == "idle")
        runs.showed(runs["menu.export"])
        runs.showed(runs["menu.export"])
        #expect(written == nil)
        #expect(ActionRuns(note: RunningNote(kept: kept))["menu.export"].phase.name == "idle")
    }

    @Test func `what no row has shown is said again at the next launch`() {
        kept.set(["menu.export"], for: "running")
        let runs = ActionRuns(note: RunningNote(kept: kept))

        // Another row asks first, and the one that was cut off is asked for and never on the screen.
        _ = runs["menu.reset"]
        _ = runs["menu.export"]

        #expect(written == ["menu.export"])
        #expect(ActionRuns(note: RunningNote(kept: kept))["menu.export"].phase.name == "interrupted")
    }

    @Test func `what was left is read before another run is written`() async {
        kept.set(["menu.export"], for: "running")
        let runs = ActionRuns(note: RunningNote(kept: kept))

        runs["menu.reset"].start { _ in .done }

        #expect(runs["menu.export"].phase.name == "interrupted")
        #expect(await soon { runs["menu.reset"].task == nil })
    }
}
