import Foundation
@testable import Shadowfax
import Testing

/// What a view would be told: that something it read has changed.
@MainActor
private final class Told {
    var isTold = false
}

@MainActor
struct KeptSwitchTests {
    @Test func `before the lock opens it is off, and nothing is written`() {
        let (switches, kept) = emptySwitches(left: ["grid": true])
        let grid = KeptSwitch("grid", in: switches)

        #expect(!grid.isOn)
        grid.isOn = false
        grid.isOn = true

        #expect(!grid.isOn)
        #expect(kept.value(for: "switches") as? [String: Bool] == ["grid": true])
    }

    @Test func `what an earlier launch left on is on again, and stays as it is set`() {
        let (switches, kept) = emptySwitches(left: ["grid": true])
        let grid = KeptSwitch("grid", in: switches), other = KeptSwitch("other", in: switches)
        switches.open()

        #expect(grid.isOn)
        #expect(!other.isOn)
        other.isOn = true
        grid.isOn = false

        // The next launch.
        let next = Switches(kept: kept)
        next.open()
        #expect(!KeptSwitch("grid", in: next).isOn)
        #expect(KeptSwitch("other", in: next).isOn)
    }

    @Test func `two switches of one name are one switch`() {
        let (switches, _) = emptySwitches()
        switches.open()
        let one = KeptSwitch("grid", in: switches), two = KeptSwitch("grid", in: switches)
        let told = Told()
        _ = withObservationTracking { two.isOn } onChange: {
            MainActor.assumeIsolated { told.isTold = true }
        }

        one.isOn = true

        #expect(two.isOn)
        #expect(told.isTold, "a screen that reads one is drawn again when the other is set")
    }

    @Test func `a screen that read it before the lock opened is told when it turns out on`() {
        let (switches, _) = emptySwitches(left: ["grid": true])
        let grid = KeptSwitch("grid", in: switches)
        let told = Told()
        _ = withObservationTracking { grid.isOn } onChange: {
            MainActor.assumeIsolated { told.isTold = true }
        }

        switches.open()

        #expect(told.isTold)
        #expect(grid.isOn)
    }

    @Test func `a reset turns every switch off, and leaves what else is kept`() {
        let (switches, kept) = emptySwitches(left: ["grid": true, "markers": true])
        kept.set(["menu.export"], for: "running")
        switches.open()

        switches.reset()

        #expect(!KeptSwitch("grid", in: switches).isOn)
        #expect(!KeptSwitch("markers", in: switches).isOn)
        #expect(kept.value(for: "switches") == nil)
        #expect(kept.value(for: "running") as? [String] == ["menu.export"])
    }

    @Test func `in a customer's install nothing is read and nothing written`() throws {
        let (switches, kept) = emptySwitches(left: ["grid": true])
        let before = try Data(contentsOf: kept.file)
        let menu = Shadowfax(title: nil, lock: lock(.appStore), switches: switches) {}
        let stage = Stage()
        stage.attach(menu)

        KeptSwitch("grid", in: switches).isOn = true
        switches.reset()

        #expect(!KeptSwitch("grid", in: switches).isOn)
        #expect(try Data(contentsOf: kept.file) == before)
    }

    @Test func `the menu's lock opening is what lets the switches be read`() {
        let (switches, _) = emptySwitches(left: ["grid": true])
        let menu = Shadowfax(title: nil, lock: lock(.testFlight), switches: switches) {}
        #expect(!KeptSwitch("grid", in: switches).isOn)

        Stage().attach(menu)

        #expect(KeptSwitch("grid", in: switches).isOn)
    }

    @Test(arguments: [false, true])
    func `the package's part of a reset is done before the app's steps, which may throw`(throwing: Bool) async {
        let (switches, _) = emptySwitches(left: ["grid": true])
        switches.open()
        var seen: [Bool] = []
        let reset = ResetEverything(switches: switches) {
            seen.append(KeptSwitch("grid", in: switches).isOn)
            if throwing {
                throw Refusal()
            }
        }

        do {
            try await reset.run()
            #expect(!throwing)
        } catch {
            #expect(throwing && error is Refusal)
        }

        #expect(seen == [false])
        #expect(!KeptSwitch("grid", in: switches).isOn)
    }
}
