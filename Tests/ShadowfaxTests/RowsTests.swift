@testable import Shadowfax
import SwiftUI
import Testing

private struct Refusal: Error {}

/// Waits, a moment at a time, for what another task is about to do.
@MainActor
private func soon(_ isTrue: () -> Bool) async -> Bool {
    for _ in 1 ... 500 {
        if isTrue() {
            return true
        }
        try? await Task.sleep(for: .milliseconds(10))
    }
    return false
}

@MainActor
private final class Ending {
    var isCancelled = false
}

@MainActor
struct ActionRunTests {
    @Test func `an action is running, then done`() async {
        let run = ActionRun()
        #expect(run.phase.name == "idle")

        run.start {}

        #expect(run.phase.name == "running")
        #expect(await soon { run.phase.name == "done" })
    }

    @Test func `an action that throws has failed, with its error`() async {
        let run = ActionRun()

        run.start { throw Refusal() }

        #expect(await soon { run.phase.name == "failed Refusal()" })
    }

    @Test func `when the row is let go, the task of its action is cancelled`() async {
        var run: ActionRun? = ActionRun()
        let ending = Ending()
        run?.start {
            do {
                try await Task.sleep(for: .seconds(60))
            } catch {
                ending.isCancelled = true
                throw error
            }
        }

        run = nil

        #expect(await soon { ending.isCancelled })
    }
}

private extension ActionRun.Phase {
    var name: String {
        switch self {
        case .idle: "idle"
        case .running: "running"
        case .done: "done"
        case let .failed(error): "failed \(error)"
        }
    }
}

/// What binary arithmetic gives, and how the app would write the same number. The types are said outright: left to
/// work them out, the compiler gives up.
private let slid: [(Double, String)] = [
    (Double(3) * 0.1, "0.3"),
    (Double(15) * 0.1, "1.5"),
    (Double(4) * 0.25 + 0.5, "1.5"),
    (Double(16) * 0.05, "0.8"),
    (Double(12), "12.0"),
    (Double(3) * -0.1, "-0.3"),
]

@MainActor
struct SliderRowTests {
    @Test(arguments: [
        (12.4, 1.0, 0.0 ... 45.0, 12.0),
        (12.5, 1.0, 0.0 ... 45.0, 13.0),
        (1.4, 0.25, 0.5 ... 3.0, 1.5),
        (44.9, 2.0, 1.0 ... 44.0, 44.0), // the top end is not on a step
        (5.0, 1.0, 5.0 ... 5.0, 5.0),
    ])
    func `the row holds to the step, counted from the lower end`(
        value: Double, step: Double, range: ClosedRange<Double>, written: Double,
    ) {
        #expect(SliderRow.stepped(value, by: step, in: range) == written)
    }

    @Test func `with no step the value is the slider's own`() {
        #expect(SliderRow.stepped(12.34, by: nil, in: 0 ... 45) == 12.34)
    }

    @Test(arguments: slid)
    func `what a slider writes is the number as the app would write it`(value: Double, written: String) {
        #expect(String(SliderRow.rounded(value)) == written)
    }
}

@MainActor
struct SheetTests {
    @Test func `with no heights the sheet is large alone, and the app behind is not live`() {
        let menu = Shadowfax {}

        #expect(menu.detents == [.large])
        #expect(!menu.isLiveBehind)
        #expect(!Shadowfax {}.sheet(heights: [], liveBehindLowest: true).isLiveBehind)
    }

    @Test func `the heights an app gives are the sheet's, and the first is the one it is live behind`() {
        let menu = Shadowfax {}.sheet(heights: [.points(320), .medium, .large], liveBehindLowest: true)

        #expect(menu.detents == [.height(320), .medium, .large])
        #expect(menu.isLiveBehind)
        #expect(menu.heights.first == .points(320))
    }

    @Test func `the lowest is the lowest, in whatever order the app gave them`() {
        let menu = Shadowfax {}

        #expect(menu.sheet(heights: [.large, .points(320)]).lowestHeight(on: 800) == .points(320))
        #expect(menu.sheet(heights: [.large, .medium]).lowestHeight(on: 800) == .medium)
        #expect(menu.sheet(heights: [.medium, .points(600)]).lowestHeight(on: 800) == .medium)
        #expect(menu.sheet(heights: []).lowestHeight(on: 800) == nil)
    }

    @Test func `heights alone leave the app behind dimmed`() {
        #expect(!Shadowfax {}.sheet(heights: [.medium]).isLiveBehind)
    }
}
