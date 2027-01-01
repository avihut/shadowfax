import Foundation
@testable import Shadowfax
import SwiftUI
import Testing

/// What is said over the app of an ending the menu was up for, and what an action that closes the menu leaves.
@MainActor
struct EndingSeenTests {
    private let runs = ActionRuns(note: RunningNote(kept: emptyKept()))
    private let done = ActionRun.Phase.done(.done, size: nil)
    private let failed = ActionRun.Phase.failed(Refusal(), words: nil)

    @Test(arguments: [false, true])
    func `an ending no row had on the screen is said when the menu closes, and once`(sayingAll: Bool) async {
        runs.close = {}
        var said: [String] = []

        await runs.ended(runs["menu.export"], failed, nil, sayingAll: sayingAll) { said.append("failed") }
        await runs.ended(runs["menu.count"], done, nil, sayingAll: sayingAll) { said.append("done") }
        #expect(said.isEmpty)
        runs.menuClosed()
        runs.menuClosed()

        // A plain action says only its failure, as with the menu gone.
        #expect(said.sorted() == (sayingAll ? ["done", "failed"] : ["failed"]))
    }

    @Test func `a run started again takes back the ending that was not said`() async {
        let run = runs["menu.export"]
        runs.close = {}
        var said = 0
        await runs.ended(run, failed, nil, sayingAll: true) { said += 1 }
        let gate = Gate()

        run.start { _ in
            try await gate.pass()
            return .done
        }
        runs.menuClosed()

        #expect(said == 0)
        gate.isOpen = true
        #expect(await soon { run.task == nil })
    }

    /// As a row does it: the run's ending is handed to the menu's runs.
    private func start(_ run: ActionRun, _ work: @escaping ActionWork) {
        run.start(work, ended: { phase, failure in
            await runs.ended(run, phase, failure, sayingAll: false) {}
        })
    }

    /// `close` on a menu leaves at once, or only once its sheet has gone: both ways round.
    @Test(arguments: [false, true])
    func `an action that ends by closing the menu leaves nothing on its row`(atOnce: Bool) async {
        let stage = Stage()
        let menu = Shadowfax(startsForCustomers: true) {}
        stage.attach(menu)
        menu.open()
        let run = runs["menu.startOver"]
        runs.close = {}

        start(run) { _ in
            menu.close()
            if atOnce {
                runs.menuClosed()
            }
            return .done
        }
        #expect(await soon { run.task == nil })
        if !atOnce {
            runs.menuClosed()
        }

        #expect(run.phase.name == "idle")
    }

    @Test func `an action that closes the menu and ends in a file keeps it on its row`() async throws {
        let stage = Stage()
        let menu = Shadowfax(startsForCustomers: true) {}
        stage.attach(menu)
        menu.open()
        let run = runs["menu.export"]
        runs.close = {}
        let file = try aFile()

        start(run) { _ in
            menu.close()
            return .done(file: file)
        }
        #expect(await soon { run.task == nil })
        runs.menuClosed()

        #expect(run.phase.ending?.file == file)
    }

    @Test func `an action that asks for a close after the person closed the menu leaves nothing on its row`() async {
        let menu = Shadowfax(startsForCustomers: true) {}
        let run = runs["menu.startOver"]

        start(run) { _ in
            menu.close()
            return .done
        }
        #expect(await soon { run.task == nil })

        #expect(run.phase.name == "idle")
    }

    @Test func `an action the menu was closed under by somebody else keeps its ending`() async {
        let stage = Stage()
        let menu = Shadowfax(startsForCustomers: true) {}
        stage.attach(menu)
        menu.open()
        let run = runs["menu.export"]
        runs.close = {}
        let gate = Gate()

        start(run) { _ in
            try await gate.pass()
            return .done
        }
        menu.close() // not from within the action
        runs.menuClosed()
        gate.isOpen = true
        #expect(await soon { run.task == nil })

        #expect(run.phase.name == "done")
    }

    @Test func `share on a file that is gone says so, and one that only can't be shown changes nothing`() async throws {
        let file = try aFile()
        let run = aRun()
        run.start { _ in .done(file: file) }
        #expect(await soon { run.task == nil })
        let cannot: @MainActor (URL, @escaping @MainActor () -> Void) -> Bool = { _, _ in false }

        #expect(!run.share(file, show: cannot))
        #expect(run.phase.name == "done")
        try FileManager.default.removeItem(at: file)
        #expect(run.share(file, show: cannot))

        guard case let .failed(_, words) = run.phase else {
            Issue.record("the row does not say that the file is gone")
            return
        }
        #expect(words.map { String(localized: $0) } == "The file is gone.")
    }
}

/// How much of a row has to be in sight for it to have been read.
struct CanBeReadTests {
    /// The row is 100 tall at 0, and `space` is what of the list is under the title bar, from `top` to `foot`.
    @Test(arguments: [
        (top: -200.0, foot: 500.0, isRead: true), // wholly in sight
        (top: 50.0, foot: 750.0, isRead: true), // half of it under the bar
        (top: 51.0, foot: 750.0, isRead: false), // more than half under the bar
        (top: 120.0, foot: 820.0, isRead: false), // wholly under the bar
        (top: -650.0, foot: 50.0, isRead: true), // half of it past the foot of the list
        (top: -651.0, foot: 49.0, isRead: false),
        (top: 20.0, foot: 60.0, isRead: true), // taller than the space, and fills it
        (top: 80.0, foot: 120.0, isRead: true), // taller than the space, and fills half of it
        (top: 81.0, foot: 121.0, isRead: false),
        (top: 10.0, foot: 10.0, isRead: false), // no space at all: said rather than lost
    ])
    func `a row is read while half of it, or of the space, is in sight`(top: Double, foot: Double, isRead: Bool) {
        let row = CGRect(x: 0, y: 0, width: 300, height: 100)
        let space = CGRect(x: 0, y: top, width: 300, height: foot - top)

        #expect(canBeRead(row, within: space) == isRead)
    }

    @Test func `a row in no list is read once it has appeared`() {
        #expect(canBeRead(CGRect(x: 0, y: 0, width: 300, height: 44), within: nil))
    }
}

#if canImport(AppKit)
    import AppKit

    /// A row on the screen, and what it counts as seen. The list and the screens of an iPhone are the taps'.
    @MainActor
    struct RowSeenTests {
        private let runs = ActionRuns(note: RunningNote(kept: emptyKept()))
        private let shown = Shown()
        private let host: NSHostingView<Root>
        private let window: NSWindow

        init() {
            _ = NSApplication.shared
            host = NSHostingView(rootView: Root(runs: runs, shown: shown))
            window = NSWindow(contentRect: .zero, styleMask: [], backing: .buffered, defer: false)
            window.contentView = host
        }

        private func settle() {
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        }

        @Test func `an ending that comes to a row on the screen is seen, at once from its done row too`() async {
            let run = runs["menu.export"]
            settle()
            // Twice: the second time the row goes from done to done, and no view of it appears.
            for _ in 1 ... 2 {
                run.start { _ in .done }
                #expect(!run.isSeen)
                #expect(await soon { run.task == nil })
                settle()

                #expect(run.isSeen)
            }
        }

        @Test func `an ending that comes while the row is gone is not seen until it is back`() async {
            let run = runs["menu.export"]
            settle()
            shown.isShown = false
            settle()

            run.start { _ in .done }
            #expect(await soon { run.task == nil })
            settle()
            #expect(!run.isSeen)

            shown.isShown = true
            settle()
            #expect(run.isSeen)
        }

        /// Below the foot of a scroll view the row has appeared, as every row of a stack has, and is not in sight.
        @Test func `an ending that comes to a row out of sight is seen only when it is scrolled into sight`() async {
            let scroller = Scroller()
            let host = NSHostingView(rootView: Scrolled(runs: runs, scroller: scroller))
            host.frame = CGRect(x: 0, y: 0, width: 300, height: 200)
            let window = NSWindow(contentRect: host.frame, styleMask: [], backing: .buffered, defer: false)
            window.contentView = host
            func settle() {
                host.layoutSubtreeIfNeeded()
                RunLoop.main.run(until: Date().addingTimeInterval(0.2))
            }
            let run = runs["menu.export"]
            settle()

            run.start { _ in .done }
            #expect(await soon { run.task == nil })
            settle()
            #expect(!run.isSeen)

            scroller.isAtTheRow = true
            settle()
            #expect(run.isSeen)
        }
    }

    @Observable
    @MainActor
    private final class Scroller {
        var isAtTheRow = false
    }

    private struct Scrolled: View {
        let runs: ActionRuns
        let scroller: Scroller

        var body: some View {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 0) {
                        Color.clear.frame(height: 600)
                        ActionRow("Export", id: "menu.export") {}
                            .id("row")
                    }
                }
                .onChange(of: scroller.isAtTheRow) { proxy.scrollTo("row", anchor: .center) }
            }
            .environment(\.actionRuns, runs)
        }
    }

    @Observable
    @MainActor
    private final class Shown {
        var isShown = true
    }

    private struct Root: View {
        let runs: ActionRuns
        let shown: Shown

        var body: some View {
            VStack {
                if shown.isShown {
                    ActionRow("Export", id: "menu.export") {}
                }
            }
            .environment(\.actionRuns, runs)
        }
    }
#endif
